import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/sales_history_model.dart';

class SalesHistoryService {
  static const _key = 'sales_history';

  List<SalesHistoryModel> _read(SharedPreferences prefs) {
    final data = prefs.getString(_key);
    if (data == null || data.trim().isEmpty) return [];

    final List<dynamic> rows = jsonDecode(data);
    final history = rows.map((row) => SalesHistoryModel.fromJson(row)).toList();
    history.sort((a, b) => b.date.compareTo(a.date));
    return history;
  }

  Future<List<SalesHistoryModel>> getHistory() async {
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
    _validate(item);
    final prefs = await SharedPreferences.getInstance();
    final history = _read(prefs);
    final index = history.indexWhere((record) {
      return record.productId == item.productId &&
          record.tenantId == item.tenantId &&
          record.date == item.date;
    });

    // Simpan catatan baru atau perbarui catatan pada hari yang sama.
    if (index == -1) {
      history.add(item);
    } else {
      history[index] = item;
    }

    final saved = await prefs.setString(_key, jsonEncode(history));
    if (!saved) throw StateError('Riwayat penjualan gagal disimpan.');
  }
}
