import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../data/cart_session.dart';
import '../data/dummy_products.dart';
import '../models/completed_sale_model.dart';
import '../models/order_model.dart';
import 'transaction_service.dart';

class CompletedSaleService {
  static const _key = 'completed_sales';
  static Future<void>? _queue;

  final List<OrderModel> Function(String) _ordersForTenant;

  CompletedSaleService({List<OrderModel> Function(String)? ordersForTenant})
    : _ordersForTenant =
          ordersForTenant ?? TransactionService.instance.ordersForTenant;

  Future<void> syncCompletedOrders(String tenantId) {
    // Semua instance memakai antrean yang sama karena menulis ke satu key.
    final previous = _queue ?? Future<void>.value();
    final task = previous.then((_) => _sync(tenantId));
    final tail = task.then<void>((_) {}, onError: (Object _) {});
    _queue = tail;
    tail.then((_) {
      if (_queue == tail) _queue = null;
    });
    return task;
  }

  Future<void> _sync(String tenantId) async {
    if (tenantId.trim().isEmpty) {
      throw ArgumentError('ID tenant wajib diisi.');
    }

    final prefs = await SharedPreferences.getInstance();
    final sales = _read(prefs);
    final originalCount = sales.length;
    final keys = sales
        .map((sale) => (sale.tenantId, sale.orderId, sale.productId))
        .toSet();
    final productIds = dummyProducts.map(CartSession.productIdFor).toSet();

    for (final order in _ordersForTenant(tenantId)) {
      final completedAt = order.completedAt;
      if (order.status != OrderStatus.completed ||
          completedAt == null ||
          order.items.isEmpty ||
          order.orderId.trim().isEmpty ||
          order.tenantId != tenantId) {
        continue;
      }

      for (final item in order.items) {
        if (item.tenantId != tenantId ||
            !productIds.contains(item.productId) ||
            item.quantity <= 0) {
          continue;
        }
        if (!keys.add((tenantId, order.orderId, item.productId))) continue;

        sales.add(
          CompletedSaleModel(
            orderId: order.orderId,
            productId: item.productId,
            tenantId: tenantId,
            quantity: item.quantity,
            completedAt: completedAt,
          ),
        );
      }
    }

    if (sales.length == originalCount) return;
    try {
      final saved = await prefs.setString(_key, jsonEncode(sales));
      if (!saved) throw StateError('Transaksi selesai gagal disimpan.');
    } catch (_) {
      // SharedPreferences memperbarui cache sebelum penulisan selesai.
      await prefs.reload();
      rethrow;
    }
  }

  List<CompletedSaleModel> _read(SharedPreferences prefs) {
    final data = prefs.getString(_key);
    if (data == null) return [];
    final List<dynamic> rows = jsonDecode(data);
    return rows.map((row) => CompletedSaleModel.fromJson(row)).toList();
  }

  Future<List<CompletedSaleModel>> getCompletedSales() async {
    await _queue;
    return _read(await SharedPreferences.getInstance());
  }

  Future<List<CompletedSaleModel>> getSalesByProduct(
    String productId,
    String tenantId,
  ) async {
    final sales = await getCompletedSales();
    return sales.where((sale) {
      return sale.productId == productId && sale.tenantId == tenantId;
    }).toList();
  }

  Future<int> getTotalByDate(
    String productId,
    String tenantId,
    DateTime date,
  ) async {
    final day = date.toLocal();
    final sales = await getSalesByProduct(productId, tenantId);
    int total = 0;
    for (final sale in sales) {
      final time = sale.completedAt;
      if (time.year == day.year &&
          time.month == day.month &&
          time.day == day.day) {
        total += sale.quantity;
      }
    }
    return total;
  }
}
