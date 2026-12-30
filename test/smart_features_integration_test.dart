import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rebite_mobile/controllers/surplus_controller.dart';
import 'package:rebite_mobile/data/cart_session.dart';
import 'package:rebite_mobile/data/dummy_products.dart';
import 'package:rebite_mobile/models/cart_item_model.dart';
import 'package:rebite_mobile/models/order_model.dart';
import 'package:rebite_mobile/models/product.dart';
import 'package:rebite_mobile/pages/smart_features/food_rescue_impact_page.dart';
import 'package:rebite_mobile/pages/smart_features/surplus_prediction_page.dart';
import 'package:rebite_mobile/services/completed_sale_service.dart';
import 'package:rebite_mobile/services/food_rescue_impact_service.dart';
import 'package:rebite_mobile/services/sales_history_service.dart';
import 'package:rebite_mobile/services/transaction_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

final transactions = TransactionService.instance;

OrderModel orderCash(List<CartItemModel> items) {
  return transactions.createOrder(
    consumerId: 'CNS001',
    cartItems: items,
    paymentMethod: PaymentMethod.cash,
  );
}

String confirm(OrderModel order) {
  transactions.confirmPayment(orderId: order.orderId, tenantId: order.tenantId);
  expect(order.status, OrderStatus.readyForPickup);
  return transactions.pickupQrData(order);
}

void pickup(OrderModel order, String qr) {
  final result = transactions.verifyPickupQr(
    qrData: qr,
    tenantId: order.tenantId,
  );
  expect(result.status, OrderStatus.completed);
  expect(result.completedAt, isNotNull);
}

// Stok di singleton memakai ID produk, sedangkan pesanan dibaca per tenant.
// Setiap tes memakai produk dan tenant berbeda agar urutan tes bebas.
CartItemModel itemForTenant(Product product, String tenant, int quantity) {
  final item = CartSession.itemFor(product);
  return CartItemModel(
    productId: item.productId,
    productName: item.productName,
    tenantId: tenant,
    price: item.price,
    stock: item.stock,
    quantity: quantity,
  );
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets(
    'Cash sampai QR menyelaraskan Impact, riwayat dan prediksi tiga hari',
    (tester) async {
      final product = dummyProducts.first;
      final item = CartSession.itemFor(product)..quantity = 4;
      final controller = SurplusController();
      final today = DateUtils.dateOnly(DateTime.now());
      final sales = [10, 12, 8];
      for (int i = 0; i < sales.length; i++) {
        await controller.saveHistory(
          product: product,
          tenantId: item.tenantId,
          date: DateTime(today.year, today.month, today.day - 2 + i),
          openingStock: 5,
          producedQuantity: 20,
          manualSales: sales[i],
          transactionSales: 0,
        );
      }
      controller.setPlannedProduction(20);

      Future<void> checkBeforePickup() async {
        await controller.loadImpact(item.tenantId);
        expect(controller.impactSyncFailed.value, isFalse);
        expect(controller.totalRescuedPortions.value, 0);
        expect(controller.completedOrders.value, 0);
        await controller.loadHistory(product, item.tenantId);
        expect(controller.historyRecords.first.transactionSales, 0);
        expect(controller.currentStock.value, 17);
        expect(controller.totalSales.value, 30);
        expect(controller.averageSales.value, 10);
        expect(controller.estimatedDemand.value, 10);
        expect(controller.potentialSurplus.value, 10);
        expect(controller.hasIncompleteSales, isFalse);
      }

      await checkBeforePickup();
      final order = orderCash([item]);
      expect(order.status, OrderStatus.waitingConfirmation);
      await checkBeforePickup();
      final qr = confirm(order);
      await checkBeforePickup();

      await tester.pumpWidget(const MaterialApp(home: SurplusPredictionPage()));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField), '20');
      await tester.tap(find.text('Hitung Prediksi'));
      await tester.pumpAndSettle();
      expect(find.text('Potensi surplus: 10 porsi'), findsOneWidget);

      pickup(order, qr);
      await controller.loadImpact(item.tenantId);
      expect(controller.totalRescuedPortions.value, 4);
      expect(controller.completedOrders.value, 1);
      expect(
        () => transactions.verifyPickupQr(qrData: qr, tenantId: item.tenantId),
        throwsStateError,
      );
      final manage = find.text('Kelola Riwayat Penjualan');
      await tester.ensureVisible(manage);
      await tester.tap(manage);
      await tester.pumpAndSettle();
      final latest = find.byType(Card).first;
      final dates = MaterialLocalizations.of(tester.element(latest));
      for (final value in [
        dates.formatShortDate(today),
        '8 porsi',
        '4 porsi',
        '12 porsi',
        '13 porsi',
      ]) {
        expect(
          find.descendant(of: latest, matching: find.text(value)),
          findsOneWidget,
        );
      }
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.text('34 porsi'), findsOneWidget);
      expect(find.text('11,33 porsi/hari'), findsOneWidget);
      expect(find.text('Potensi surplus: 8 porsi'), findsOneWidget);

      void checkAfterPickup(SurplusController current) {
        expect(current.impactSyncFailed.value, isFalse);
        expect(current.totalRescuedPortions.value, 4);
        expect(current.completedOrders.value, 1);
        expect(current.portionsByProduct, {item.productId: 4});
        final sale = current.impactHistory.single;
        expect(sale.orderId, order.orderId);
        expect(sale.quantity, 4);
        expect(sale.completedAt, order.completedAt);
        final row = current.historyRecords.first;
        expect(row.date, today);
        expect(row.manualSales, 8);
        expect(row.transactionSales, sale.quantity);
        expect(row.syncedOrderIds, [order.orderId]);
        expect(row.totalSales, 12);
        expect(row.remainingStock, 13);
        expect(current.salesHistory, [12, 12, 10]);
        expect(current.totalSales.value, 34);
        expect(current.averageSales.value, closeTo(34 / 3, 0.000001));
        expect(current.estimatedDemand.value, 12);
        expect(current.plannedProduction, 20);
        expect(current.potentialSurplus.value, 8);
        expect(current.hasIncompleteSales, isFalse);
      }

      for (int i = 0; i < 2; i++) {
        await controller.loadImpact(item.tenantId);
        await controller.loadHistory(product, item.tenantId);
        checkAfterPickup(controller);
      }

      await tester.pumpWidget(const MaterialApp(home: FoodRescueImpactPage()));
      await tester.pumpAndSettle();
      void checkImpactPage() {
        expect(
          find.text('${controller.totalRescuedPortions.value} Porsi'),
          findsOneWidget,
        );
        expect(
          find.text('${controller.completedOrders.value} Pesanan Selesai'),
          findsOneWidget,
        );
        expect(find.text(product.name), findsNWidgets(2));
        expect(find.text('4 porsi'), findsNWidgets(2));
        expect(find.text(order.orderId), findsOneWidget);
      }

      checkImpactPage();
      await tester.drag(find.byType(ListView), const Offset(0, 400));
      await tester.pumpAndSettle();
      checkImpactPage();

      // Simulasikan pembukaan ulang tanpa pesanan di memori.
      final prefs = await SharedPreferences.getInstance();
      SharedPreferences.setMockInitialValues({
        for (final key in prefs.getKeys()) key: prefs.getString(key)!,
      });
      final offline = CompletedSaleService(ordersForTenant: (_) => []);
      expect((await offline.getCompletedSales()).single.orderId, order.orderId);
      final reopened = SurplusController(
        historyService: SalesHistoryService(completedSales: offline),
        impactService: FoodRescueImpactService(completedSales: offline),
      );
      await reopened.loadImpact(item.tenantId);
      await reopened.loadHistory(product, item.tenantId);
      reopened.setPlannedProduction(20);
      checkAfterPickup(reopened);

      Future<void> editToday(int manual, int production) async {
        await reopened.saveHistory(
          product: product,
          tenantId: item.tenantId,
          date: today,
          openingStock: 5,
          producedQuantity: production,
          manualSales: manual,
          transactionSales: 4,
        );
        await reopened.loadImpact(item.tenantId);
        expect(reopened.historyRecords.first.transactionSales, 4);
        expect(reopened.totalRescuedPortions.value, 4);
        expect(reopened.completedOrders.value, 1);
        expect(reopened.impactHistory.single.orderId, order.orderId);
      }

      await editToday(11, 20);
      expect(reopened.totalSales.value, 37);
      expect(reopened.estimatedDemand.value, 13);
      expect(reopened.potentialSurplus.value, 7);
      expect(reopened.currentStock.value, 10);
      await editToday(11, 25);
      expect(reopened.currentStock.value, 15);
      expect(reopened.potentialSurplus.value, 7);
    },
  );

  test(
    'Pembatalan Cash tidak ikut terhitung saat stok dipesan kembali',
    () async {
      final product = dummyProducts[1];
      final item = itemForTenant(product, 'batal', product.stock);
      final order = orderCash([item]);
      transactions.cancelOrder(
        orderId: order.orderId,
        actor: CancellationActor.consumer,
        actorId: order.consumerId,
        stockStillSellable: true,
      );
      expect(order.status, OrderStatus.cancelled);
      final controller = SurplusController();
      await controller.loadImpact(item.tenantId);
      expect(controller.totalRescuedPortions.value, 0);
      expect(controller.completedOrders.value, 0);
      await controller.loadHistory(product, item.tenantId);
      expect(controller.historyRecords, isEmpty);
      expect(controller.hasIncompleteSales, isFalse);
      final next = orderCash([item]);
      pickup(next, confirm(next));
      await controller.loadHistory(product, item.tenantId);
      expect(controller.pendingSales.single.quantity, item.quantity);
      await controller.loadImpact(item.tenantId);
      expect(controller.totalRescuedPortions.value, item.quantity);
      expect(controller.impactHistory.single.orderId, next.orderId);
      expect(
        (await CompletedSaleService().getCompletedSales()).single.orderId,
        next.orderId,
      );
    },
  );

  test('Dua produk dan dua tenant tetap terpisah saat riwayat diperbaiki bersamaan', () async {
    final juice = dummyProducts[2];
    final rice = dummyProducts[3];
    final a = SurplusController();
    final b = SurplusController();
    final date = DateUtils.dateOnly(DateTime.now());
    Future<void> save(
      SurplusController controller,
      Product product,
      int stock,
    ) {
      return controller.saveHistory(
        product: product,
        tenantId: 'A',
        date: date,
        openingStock: stock,
        producedQuantity: 0,
        manualSales: 1,
        transactionSales: 0,
      );
    }

    await save(a, juice, 2);
    final first = orderCash([
      itemForTenant(juice, 'A', 3),
      itemForTenant(rice, 'A', 2),
    ]);
    final second = orderCash([itemForTenant(juice, 'B', 1)]);
    pickup(first, confirm(first));
    pickup(second, confirm(second));
    final other = SurplusController();
    await Future.wait([
      a.loadHistory(juice, 'A'),
      b.loadHistory(rice, 'A'),
      other.loadHistory(juice, 'B'),
    ]);
    expect(a.pendingSales.single, (
      date: date,
      quantity: 3,
      reason: HistoryIssue.insufficientStock,
    ));
    expect(a.currentStock.value, 1);
    expect(b.pendingSales.single, (
      date: date,
      quantity: 2,
      reason: HistoryIssue.missingHistory,
    ));
    expect(other.pendingSales.single.quantity, 1);
    // Impact sudah berlaku meski produksi belum dicatat atau stok kurang.
    await a.loadImpact('A');
    expect(a.completedOrders.value, 1);
    expect(a.totalRescuedPortions.value, 5);
    expect(a.portionsByProduct, {
      CartSession.productIdFor(juice): 3,
      CartSession.productIdFor(rice): 2,
    });
    expect(a.impactHistory.map((sale) => sale.orderId), [
      first.orderId,
      first.orderId,
    ]);
    await other.loadImpact('B');
    expect(other.totalRescuedPortions.value, 1);
    expect(other.impactHistory.single.orderId, second.orderId);
    await Future.wait([save(a, juice, 4), save(b, rice, 5)]);
    await a.loadImpact('A');
    expect(a.totalRescuedPortions.value, 5);
    expect(a.completedOrders.value, 1);
    expect(a.hasIncompleteSales, isFalse);
    expect(b.hasIncompleteSales, isFalse);
    expect(a.historyRecords.single.transactionSales, 3);
    expect(a.currentStock.value, 0);
    expect(b.historyRecords.single.transactionSales, 2);
    expect(b.currentStock.value, 2);
    await a.loadHistory(juice, 'B');
    await a.loadImpact('B');
    expect(a.portionsByProduct, {CartSession.productIdFor(juice): 1});
    expect(a.impactHistory.single.orderId, second.orderId);
    expect(a.historyRecords, isEmpty);
    expect(a.totalSales.value, 0);
    expect(a.pendingSales.single.quantity, 1);
    expect(await SalesHistoryService().getHistory(), hasLength(2));
    expect(await CompletedSaleService().getCompletedSales(), hasLength(3));
  });
}
