import 'package:flutter_test/flutter_test.dart';
import 'package:rebite_mobile/controllers/surplus_controller.dart';
import 'package:rebite_mobile/data/cart_session.dart';
import 'package:rebite_mobile/data/dummy_products.dart';
import 'package:rebite_mobile/models/cart_item_model.dart';
import 'package:rebite_mobile/models/order_model.dart';
import 'package:rebite_mobile/services/completed_sale_service.dart';
import 'package:rebite_mobile/services/sales_history_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final product = dummyProducts.first;
  final other = dummyProducts[1];
  final day = DateTime(2026, 1, 3);
  final orders = <OrderModel>[];
  bool failed = false;
  late SurplusController controller;

  SurplusController createController() {
    final completed = CompletedSaleService(
      ordersForTenant: (_) {
        if (failed) throw StateError('Sumber transaksi gagal');
        return orders;
      },
    );
    return SurplusController(
      historyService: SalesHistoryService(completedSales: completed),
    );
  }

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    orders.clear();
    failed = false;
    controller = createController();
  });

  void complete(
    String id,
    int quantity, {
    String tenant = 'A',
    int extra = 0,
    DateTime? date,
  }) {
    CartItemModel item(String productId, int count) => CartItemModel(
      productId: productId,
      tenantId: tenant,
      quantity: count,
      productName: 'Produk',
      price: 1000,
      stock: 30,
    );
    orders.add(
      OrderModel(
        orderId: id,
        tenantId: tenant,
        consumerId: 'C',
        productName: 'Pesanan',
        quantity: quantity + extra,
        totalPrice: 10000,
        paymentMethod: PaymentMethod.cash,
        status: OrderStatus.completed,
        createdAt: DateTime(2025, 12, 31),
        completedAt: (date ?? day.add(const Duration(minutes: 5))).toUtc(),
        items: [
          item(CartSession.productIdFor(product), quantity),
          if (extra > 0) item(CartSession.productIdFor(other), extra),
        ],
      ),
    );
  }

  Future<void> save({
    int manual = 8,
    int produced = 20,
    int transactions = 0,
    String tenant = 'A',
    DateTime? date,
    bool second = false,
    SurplusController? target,
  }) {
    return (target ?? controller).saveHistory(
      product: second ? other : product,
      tenantId: tenant,
      date: date ?? day,
      openingStock: 5,
      producedQuantity: produced,
      manualSales: manual,
      transactionSales: transactions,
    );
  }

  Future<void> load() => controller.loadHistory(product, 'A');

  test('8 manual + 4 transaksi tetap 12 saat sinkronisasi berulang', () async {
    await save();
    expect(controller.currentStock.value, 17);
    expect(controller.totalSales.value, 8);
    complete('1', 4);
    for (int i = 0; i < 3; i++) {
      await load();
      final row = controller.historyRecords.single;
      expect(row.date, day);
      expect(row.openingStock, 5);
      expect(row.producedQuantity, 20);
      expect(row.manualSales, 8);
      expect(row.transactionSales, 4);
      expect(row.totalSales, 12);
      expect(row.remainingStock, 13);
      expect(controller.hasIncompleteSales, isFalse);
    }
  });

  test('Gabungkan pesanan berbeda pada tanggal lokal yang sama', () async {
    await save();
    complete('1', 3);
    complete('2', 5, date: day.add(const Duration(hours: 23)));
    await load();
    expect(controller.historyRecords.single.transactionSales, 8);
  });

  test('Satu pemuatan memperbarui kedua produk dalam pesanan', () async {
    await save();
    await save(second: true);
    complete('1', 4, extra: 2);
    await load();
    expect(controller.historyRecords.single.transactionSales, 4);
    final rows = await SalesHistoryService().getHistoryByProduct(
      CartSession.productIdFor(other),
      'A',
    );
    expect(rows.single.transactionSales, 2);
  });

  test('Tenant dengan produk dan nomor pesanan sama tetap terpisah', () async {
    complete('1', 4);
    complete('1', 1, tenant: 'B');
    await save();
    await save(tenant: 'B');
    expect(controller.historyRecords.single.transactionSales, 1);
    await load();
    expect(controller.historyRecords.single.transactionSales, 4);
  });

  test(
    'Tanpa riwayat, simpan tanggal dan jumlah tertunda tanpa membuat stok',
    () async {
      complete('1', 4);
      await load();
      expect(controller.pendingSales.single, (
        date: day,
        quantity: 4,
        reason: HistoryIssue.missingHistory,
      ));
      expect(controller.hasIncompleteSales, isTrue);
      expect(await SalesHistoryService().getHistory(), isEmpty);
      expect(await CompletedSaleService().getCompletedSales(), hasLength(1));
      await controller.loadHistory(other, 'A');
      expect(controller.pendingSales, isEmpty);
      await save();
      expect(controller.pendingSales, isEmpty);
      expect(controller.historyRecords.single.totalSales, 12);
    },
  );

  test('Stok kurang mempertahankan catatan valid sampai diperbaiki', () async {
    complete('1', 2);
    await save(produced: 5);
    complete('2', 4);
    await load();
    expect(controller.currentStock.value, 0);
    expect(controller.pendingSales.single, (
      date: day,
      quantity: 4,
      reason: HistoryIssue.insufficientStock,
    ));
    await expectLater(save(produced: 5), throwsArgumentError);
    expect(
      (await SalesHistoryService().getHistory()).single.transactionSales,
      2,
    );
    expect(await CompletedSaleService().getCompletedSales(), hasLength(2));
    await save(produced: 10);
    expect(controller.historyRecords.single.transactionSales, 6);
    expect(controller.currentStock.value, 1);
    expect(controller.hasIncompleteSales, isFalse);
  });

  test(
    'Edit memakai transaksi terbaru meski formulir belum diperbarui',
    () async {
      complete('1', 2);
      await save();
      complete('2', 4);
      await save(manual: 7, transactions: 2);
      await save(manual: 6, transactions: 0);
      expect(controller.historyRecords.single.transactionSales, 6);
      expect(controller.historyRecords.single.manualSales, 6);
    },
  );

  test(
    'Angka lama tanpa ID tetap perlu rekonsiliasi walau jumlah sama',
    () async {
      await save(transactions: 3);
      await load();
      expect(
        controller.pendingSales.single.reason,
        HistoryIssue.reconciliation,
      );
      complete('1', 3);
      await load();
      expect(
        controller.pendingSales.single.reason,
        HistoryIssue.reconciliation,
      );
      complete('2', 2);
      await save(manual: 7);
      expect(controller.historyRecords.single.transactionSales, 3);
      expect(controller.totalSales.value, 10);
      expect(controller.hasIncompleteSales, isTrue);
    },
  );

  test(
    'Transaksi baru menghitung ulang prediksi tanpa mengubah rencana',
    () async {
      await save(date: DateTime(2026, 1, 1));
      await save(date: DateTime(2026, 1, 2));
      await save();
      controller.setPlannedProduction(20);
      expect(controller.estimatedDemand.value, 8);
      complete('1', 4);
      await load();
      expect(controller.salesHistory, [12, 8, 8]);
      expect(controller.estimatedDemand.value, 10);
      expect(controller.potentialSurplus.value, 10);
    },
  );

  test(
    'Restart tanpa pesanan di memori mempertahankan ID dan penjualan',
    () async {
      complete('1', 4);
      await save();
      final prefs = await SharedPreferences.getInstance();
      SharedPreferences.setMockInitialValues({
        for (final key in prefs.getKeys()) key: prefs.getString(key)!,
      });
      orders.clear();
      controller = createController();
      await load();
      expect(controller.totalSales.value, 12);
      expect(controller.pendingSales, isEmpty);
      complete('2', 1);
      await load();
      expect(controller.historyRecords.single.transactionSales, 5);
    },
  );

  test('Sinkronisasi gagal menjaga riwayat dan antrean berikutnya', () async {
    await save();
    complete('1', 4);
    failed = true;
    await expectLater(load(), throwsStateError);
    expect(controller.syncFailed.value, isTrue);
    expect(controller.totalSales.value, 8);
    expect((await SalesHistoryService().getHistory()).single.totalSales, 8);
    failed = false;
    await load();
    expect(controller.totalSales.value, 12);
    expect(controller.hasIncompleteSales, isFalse);
  });

  test(
    'Simpan dan muat bersamaan menjaga data serta pilihan terakhir',
    () async {
      final another = createController();
      complete('1', 4, extra: 2);
      await Future.wait([
        save(),
        save(target: another, second: true),
        save(tenant: 'B', target: another),
        load(),
        controller.loadHistory(other, 'A'),
      ]);
      expect((await SalesHistoryService().getHistory()), hasLength(3));
      expect(
        controller.historyRecords.single.productId,
        CartSession.productIdFor(other),
      );
      expect(controller.totalSales.value, 10);
      await load();
      expect(controller.totalSales.value, 12);
    },
  );
}
