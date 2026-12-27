import 'package:flutter_test/flutter_test.dart';
import 'package:rebite_mobile/controllers/surplus_controller.dart';
import 'package:rebite_mobile/data/cart_session.dart';
import 'package:rebite_mobile/models/product.dart';
import 'package:rebite_mobile/models/sales_history_model.dart';
import 'package:rebite_mobile/services/sales_history_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final service = SalesHistoryService();
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final yesterday = DateTime(now.year, now.month, now.day - 1);

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  SalesHistoryModel record({
    String product = 'CAT001',
    String tenant = 'A',
    DateTime? date,
    int stock = 5,
    int produced = 2,
    int manual = 1,
    int transactions = 2,
  }) {
    return SalesHistoryModel(
      productId: product,
      tenantId: tenant,
      date: date ?? today,
      openingStock: stock,
      producedQuantity: produced,
      manualSales: manual,
      transactionSales: transactions,
    );
  }

  test('JSON menyimpan semua atribut dan stok boleh habis', () {
    final item = record(manual: 5);
    final restored = SalesHistoryModel.fromJson(item.toJson());
    expect(restored.toJson(), item.toJson());
    expect(restored.totalSales, 7);
    expect(restored.remainingStock, 0);
  });

  test(
    'Satu catatan per produk, tenant, dan hari dengan urutan terbaru',
    () async {
      expect(await service.getHistory(), isEmpty);
      await service.saveHistory(record());
      await service.saveHistory(record(tenant: 'B'));
      await service.saveHistory(record(product: 'CAT002'));
      await service.saveHistory(
        record(date: today.add(const Duration(hours: 12)), manual: 3),
      );
      await service.saveHistory(record(date: yesterday));

      expect(await service.getHistory(), hasLength(4));
      final items = await service.getHistoryByProduct('CAT001', 'A');
      expect(items.map((item) => item.date), [today, yesterday]);
      expect(items.map((item) => item.totalSales), [5, 3]);
    },
  );

  test('Data tidak valid ditolak sebelum penyimpanan', () async {
    for (final item in [
      record(stock: -1, produced: 10),
      record(produced: -1),
      record(manual: -1),
      record(transactions: -1),
      record(manual: 6),
      record(date: DateTime(now.year, now.month, now.day + 1)),
    ]) {
      await expectLater(service.saveHistory(item), throwsArgumentError);
    }
    expect(await service.getHistory(), isEmpty);
  });

  test('Controller memakai ID keranjang dan mereset riwayat kosong', () async {
    final controller = SurplusController();
    final product = Product(
      id: 1,
      name: 'Produk',
      image: '',
      originalPrice: 10,
      discountPrice: 8,
      stock: 5,
      category: '',
      description: '',
      tenantName: 'A',
    );
    final cartItem = CartSession.itemFor(product);
    for (int i = 0; i < 3; i++) {
      await controller.saveHistory(
        product: product,
        tenantId: cartItem.tenantId,
        date: DateTime(now.year, now.month, now.day - i),
        openingStock: 5,
        producedQuantity: 2,
        manualSales: i,
        transactionSales: 1,
      );
    }
    expect(controller.historyRecords.first.productId, cartItem.productId);
    expect(controller.salesHistory, [1, 2, 3]);
    expect(controller.hasEnoughHistory.value, isTrue);
    expect(controller.currentStock.value, 6);
    expect(controller.producedQuantity.value, 2);

    await controller.loadHistory(product, 'B');
    expect(controller.historyRecords, isEmpty);
    expect(controller.salesHistory, isEmpty);
    expect(controller.hasEnoughHistory.value, isFalse);
    expect(controller.currentStock.value, 0);
    expect(controller.producedQuantity.value, 0);
  });
}
