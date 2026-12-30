import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:rebite_mobile/controllers/surplus_controller.dart';
import 'package:rebite_mobile/data/cart_session.dart';
import 'package:rebite_mobile/data/dummy_products.dart';
import 'package:rebite_mobile/data/smart_features_dummy_data.dart';
import 'package:rebite_mobile/models/cart_item_model.dart';
import 'package:rebite_mobile/models/completed_sale_model.dart';
import 'package:rebite_mobile/models/food_rescue_impact_model.dart';
import 'package:rebite_mobile/models/order_model.dart';
import 'package:rebite_mobile/services/completed_sale_service.dart';
import 'package:rebite_mobile/services/food_rescue_impact_service.dart';
import 'package:rebite_mobile/services/sales_history_service.dart';

final nasi = CartSession.productIdFor(dummyProducts[0]);
final roti = CartSession.productIdFor(dummyProducts[1]);
final jus = CartSession.productIdFor(dummyProducts[2]);
final day = DateTime(2026, 1, 2);

OrderModel order(
  String id,
  Map<String, int> quantities, {
  String tenant = 'A',
  OrderStatus status = OrderStatus.completed,
  DateTime? time,
}) {
  final items = [
    for (final entry in quantities.entries)
      CartItemModel(
        productId: entry.key,
        productName: dummyProducts
            .firstWhere(
              (product) => CartSession.productIdFor(product) == entry.key,
            )
            .name,
        tenantId: tenant,
        price: 10000,
        stock: 10,
        quantity: entry.value,
      ),
  ];
  final quantity = quantities.values.reduce((a, b) => a + b);
  return OrderModel(
    orderId: id,
    consumerId: 'C',
    tenantId: tenant,
    productName: items.map((item) => item.productName).join(', '),
    quantity: quantity,
    totalPrice: quantity * 10000,
    paymentMethod: PaymentMethod.cash,
    createdAt: DateTime(2026, 1, 1),
    completedAt: time ?? day,
    status: status,
    items: items,
  );
}

void main() {
  final orders = <OrderModel>[];
  bool failSync = false;
  late SurplusController controller;

  SurplusController createController() {
    final sales = CompletedSaleService(
      ordersForTenant: (_) {
        if (failSync) throw StateError('Gagal membaca pesanan');
        return orders;
      },
    );
    return SurplusController(
      impactService: FoodRescueImpactService(completedSales: sales),
      historyService: SalesHistoryService(completedSales: sales),
    );
  }

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    orders.clear();
    failSync = false;
    controller = createController();
  });

  test('Tanpa transaksi, impact kosong dan loading berakhir', () async {
    final loading = controller.loadImpact('A');
    expect(controller.isImpactLoading.value, isTrue);
    await loading;
    expect(controller.isImpactLoading.value, isFalse);
    expect(controller.impactSyncFailed.value, isFalse);
    expect(controller.totalRescuedPortions.value, 0);
    expect(controller.completedOrders.value, 0);
    expect(controller.impactHistory, isEmpty);
    expect(controller.portionsByProduct, isEmpty);
  });

  test('Dua pesanan menyelamatkan 9 porsi meski disinkronkan ulang', () async {
    final first = order('ORD001', {nasi: 2, roti: 3});
    orders.addAll([
      first,
      first,
      order('ORD002', {nasi: 4}, time: DateTime(2026, 1, 3)),
      order('ORD003', {jus: 2}, status: OrderStatus.cancelled),
    ]);
    for (int i = 0; i < 2; i++) {
      await controller.loadImpact('A');
      expect(controller.totalRescuedPortions.value, 9);
      expect(controller.completedOrders.value, 2);
      expect(controller.portionsByProduct, {nasi: 6, roti: 3});
      expect(controller.impactHistory.map((sale) => sale.orderId), [
        'ORD002',
        'ORD001',
        'ORD001',
      ]);
    }
  });

  test('Impact berubah setelah pesanan benar-benar selesai', () async {
    final pending = order('ORD001', {
      nasi: 2,
    }, status: OrderStatus.readyForPickup)..completedAt = null;
    orders.add(pending);
    await controller.loadImpact('A');
    expect(controller.impactHistory, isEmpty);
    pending.status = OrderStatus.completed;
    await controller.loadImpact('A');
    expect(controller.impactHistory, isEmpty);
    pending.completedAt = day;
    await controller.loadImpact('A');
    expect(controller.totalRescuedPortions.value, 2);
  });

  test('Penjualan manual diabaikan dan produksi belum wajib dicatat', () async {
    await controller.saveHistory(
      product: dummyProducts.first,
      tenantId: 'A',
      date: day,
      openingStock: 5,
      producedQuantity: 0,
      manualSales: 5,
      transactionSales: 0,
    );
    orders.add(order('ORD001', {nasi: 2, roti: 3}));
    await controller.loadHistory(dummyProducts[1], 'A');
    expect(controller.pendingSales.single.reason, HistoryIssue.missingHistory);
    await controller.loadImpact('A');
    expect(controller.portionsByProduct, {nasi: 2, roti: 3});
    expect(controller.totalRescuedPortions.value, 5);
  });

  test(
    'Pergantian tenant memisahkan ID sama dan mengabaikan hasil lama',
    () async {
      orders.addAll([
        order('ORD001', {nasi: 2, roti: 3}),
        order('ORD001', {nasi: 4}, tenant: 'B'),
      ]);
      await controller.loadImpact('A');
      expect(controller.totalRescuedPortions.value, 5);
      final refresh = controller.loadImpact('A');
      final change = controller.loadImpact('B');
      expect(controller.impactHistory, isEmpty);
      expect(controller.totalRescuedPortions.value, 0);
      await Future.wait([refresh, change]);
      expect(controller.impactHistory.single.tenantId, 'B');
      expect(controller.portionsByProduct, {nasi: 4});
      expect(controller.completedOrders.value, 1);
    },
  );

  test(
    'Service baru membaca data lokal saat sinkronisasi gagal lalu pulih',
    () async {
      orders.add(order('ORD001', {nasi: 2}));
      await controller.loadImpact('A');
      orders.clear();
      controller = createController();
      failSync = true;
      await controller.loadImpact('A');
      expect(controller.impactSyncFailed.value, isTrue);
      expect(controller.isImpactLoading.value, isFalse);
      expect(controller.totalRescuedPortions.value, 2);
      failSync = false;
      orders.add(order('ORD002', {roti: 3}));
      await controller.loadImpact('A');
      expect(controller.impactSyncFailed.value, isFalse);
      expect(controller.totalRescuedPortions.value, 5);
    },
  );

  test(
    'Produk di luar katalog tetap dihitung sekali dari data lokal',
    () async {
      final saved = CompletedSaleModel(
        orderId: 'ORD001',
        tenantId: 'A',
        productId: 'CAT999999',
        quantity: 3,
        completedAt: day,
      );
      SharedPreferences.setMockInitialValues({
        'completed_sales': jsonEncode([
          saved,
          saved,
          {...saved.toJson(), 'orderId': 'ORD002', 'quantity': -1},
        ]),
      });
      await controller.loadImpact('A');
      expect(controller.portionsByProduct, {'CAT999999': 3});
      expect(controller.impactHistory, hasLength(1));
    },
  );

  test('Menghitung hanya pesanan yang selesai diambil', () {
    final result = FoodRescueImpactService.calculate(
      SmartFeaturesDummyData.rescueOrders,
    );

    expect(result.totalRescuedPortions, 5);
    expect(result.completedOrders, 2);
  });

  test('Order ID yang sama tidak dihitung dua kali', () {
    final orders = [
      FoodRescueImpactModel(
        orderId: 'ORD001',
        tenantId: 'TEN001',
        consumerId: 'CON001',
        productName: 'Nasi Ayam',
        quantity: 3,
        isPickedUp: true,
      ),
      FoodRescueImpactModel(
        orderId: 'ORD001',
        tenantId: 'TEN001',
        consumerId: 'CON001',
        productName: 'Nasi Ayam',
        quantity: 3,
        isPickedUp: true,
      ),
    ];

    final result = FoodRescueImpactService.calculate(orders);

    expect(result.totalRescuedPortions, 3);
    expect(result.completedOrders, 1);
  });
}
