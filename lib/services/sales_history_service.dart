import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/sales_history_model.dart';
import 'completed_sale_service.dart';

enum HistoryIssue { missingHistory, insufficientStock, reconciliation }

typedef PendingSale = ({DateTime date, int quantity, HistoryIssue reason});
typedef HistoryResult = ({
  List<SalesHistoryModel> records,
  List<PendingSale> pending,
});

class SalesHistoryService {
  static const _key = 'sales_history';
  static Future<void>? _queue;
  final CompletedSaleService _completedSales;

  SalesHistoryService({CompletedSaleService? completedSales})
    : _completedSales = completedSales ?? CompletedSaleService();

  List<SalesHistoryModel> _read(SharedPreferences prefs) {
    final data = prefs.getString(_key);
    if (data == null || data.trim().isEmpty) return [];

    final List<dynamic> rows = jsonDecode(data);
    final history = rows.map((row) => SalesHistoryModel.fromJson(row)).toList();
    history.sort((a, b) => b.date.compareTo(a.date));
    return history;
  }

  Future<List<SalesHistoryModel>> getHistory() async {
    await _queue;
    final prefs = await SharedPreferences.getInstance();
    return _read(prefs);
  }

  Future<List<SalesHistoryModel>> getHistoryByProduct(
    String productId,
    String tenantId,
  ) async {
    final history = await getHistory();
    return history.where((item) {
      return item.productId == productId && item.tenantId == tenantId;
    }).toList();
  }

  void _validate(SalesHistoryModel item) {
    if (item.productId.trim().isEmpty || item.tenantId.trim().isEmpty) {
      throw ArgumentError('ID produk dan tenant wajib diisi.');
    }
    if (item.openingStock < 0 ||
        item.producedQuantity < 0 ||
        item.manualSales < 0 ||
        item.transactionSales < 0) {
      throw ArgumentError('Stok, produksi, dan penjualan tidak boleh negatif.');
    }
    if (item.remainingStock < 0) {
      throw ArgumentError('Total penjualan melebihi stok awal dan produksi.');
    }
    if (item.date.isAfter(DateTime.now())) {
      throw ArgumentError('Tanggal tidak boleh melebihi hari ini.');
    }
  }

  Future<void> saveHistory(SalesHistoryModel item) async {
    await syncHistory(item.productId, item.tenantId, edit: item);
  }

  Future<HistoryResult> syncHistory(
    String productId,
    String tenantId, {
    SalesHistoryModel? edit,
  }) {
    // Semua produk dan tenant berbagi satu key, termasuk saat formulir disimpan.
    final previous = _queue ?? Future<void>.value();
    final task = previous.then((_) => _sync(productId, tenantId, edit));
    final tail = task.then<void>((_) {}, onError: (Object _) {});
    _queue = tail;
    tail.then((_) {
      if (_queue == tail) _queue = null;
    });
    return task;
  }

  Future<HistoryResult> _sync(
    String productId,
    String tenantId,
    SalesHistoryModel? edit,
  ) async {
    if (edit != null &&
        (edit.productId != productId || edit.tenantId != tenantId)) {
      throw ArgumentError('Produk atau tenant riwayat tidak sesuai.');
    }
    await _completedSales.syncCompletedOrders(tenantId);
    final sales = await _completedSales.getCompletedSales();
    final daily = <(String, DateTime), Map<String, int>>{};
    for (final sale in sales) {
      if (sale.tenantId != tenantId) continue;
      final time = sale.completedAt;
      final key = (sale.productId, DateTime(time.year, time.month, time.day));
      final orders = daily.putIfAbsent(key, () => {});
      orders[sale.orderId] = sale.quantity;
    }

    final prefs = await SharedPreferences.getInstance();
    final history = _read(prefs);
    final pending = <PendingSale>[];
    bool changed = edit != null;

    if (edit != null) {
      final index = history.indexWhere(
        (row) =>
            row.tenantId == tenantId &&
            row.productId == productId &&
            row.date == edit.date,
      );
      if (index >= 0) {
        final old = history[index];
        history[index] = edit.withTransactions(
          old.transactionSales,
          old.syncedOrderIds,
        );
      } else {
        history.add(
          daily.containsKey((productId, edit.date))
              ? edit.withTransactions(0, [])
              : edit,
        );
      }
    }

    for (int i = 0; i < history.length; i++) {
      final row = history[i];
      if (row.tenantId != tenantId) continue;
      final orders = daily.remove((row.productId, row.date)) ?? {};
      final total = orders.values.fold<int>(0, (sum, value) => sum + value);
      final selected = row.productId == productId;
      final editing = selected && edit?.date == row.date;

      // Jumlah yang sama belum membuktikan bahwa pesanan lama sudah cocok.
      if (!_matchesPreviousSales(row, orders)) {
        if (selected) {
          pending.add((
            date: row.date,
            quantity: total,
            reason: HistoryIssue.reconciliation,
          ));
        }
      } else if (total != row.transactionSales) {
        final updated = row.withTransactions(total, orders.keys.toList());
        if (updated.remainingStock < 0 && !editing) {
          if (selected) {
            pending.add((
              date: row.date,
              quantity: total - row.transactionSales,
              reason: HistoryIssue.insufficientStock,
            ));
          }
          continue;
        }
        _validate(updated);
        history[i] = updated;
        changed = true;
      }
      if (editing) _validate(history[i]);
    }

    for (final entry in daily.entries) {
      final (id, date) = entry.key;
      if (id != productId) continue;
      final quantity = entry.value.values.fold<int>(
        0,
        (sum, value) => sum + value,
      );
      pending.add((
        date: date,
        quantity: quantity,
        reason: HistoryIssue.missingHistory,
      ));
    }

    if (changed) {
      try {
        final saved = await prefs.setString(_key, jsonEncode(history));
        if (!saved) throw StateError('Riwayat penjualan gagal disimpan.');
      } catch (_) {
        await prefs.reload();
        rethrow;
      }
    }

    final records = _read(prefs)
        .where((row) => row.productId == productId && row.tenantId == tenantId)
        .toList();
    pending.sort((a, b) => b.date.compareTo(a.date));
    return (records: records, pending: pending);
  }

  bool _matchesPreviousSales(SalesHistoryModel row, Map<String, int> orders) {
    int matched = 0;
    for (final id in row.syncedOrderIds) {
      final quantity = orders[id];
      if (quantity == null) return false;
      matched += quantity;
    }
    return matched == row.transactionSales;
  }
}
