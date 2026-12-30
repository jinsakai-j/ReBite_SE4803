import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:rebite_mobile/data/cart_session.dart';
import 'package:rebite_mobile/data/dummy_products.dart';
import 'package:rebite_mobile/models/cart_item_model.dart';
import 'package:rebite_mobile/models/order_model.dart';
import 'package:rebite_mobile/services/completed_sale_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

final first = CartSession.productIdFor(dummyProducts.first);
final second = CartSession.productIdFor(dummyProducts[1]);
final day = DateTime(2026, 1, 2, 12);

CartItemModel item(String productId, int quantity, {String tenant = 'A'}) {
  return CartItemModel(
    productId: productId,
    productName: dummyProducts.first.name,
    tenantId: tenant,
    price: 10000,
    stock: 10,
    quantity: quantity,
  );
}

OrderModel order({
  String id = 'ORD1',
  String tenant = 'A',
  OrderStatus status = OrderStatus.completed,
  List<CartItemModel>? items,
  DateTime? completedAt,
}) {
  final products = items ?? [item(first, 2, tenant: tenant)];
  return OrderModel(
    orderId: id,
    consumerId: 'pelanggan',
    tenantId: tenant,
    productName: 'Pesanan',
    quantity: products.fold<int>(0, (sum, item) => sum + item.quantity),
    totalPrice: 20000,
    paymentMethod: PaymentMethod.cash,
    createdAt: DateTime(2026, 1, 1),
    completedAt: completedAt ?? day,
    status: status,
    items: products,
  );
}

void main() {
  late List<OrderModel> orders;
  late CompletedSaleService service;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    orders = [];
    service = CompletedSaleService(ordersForTenant: (_) => orders);
  });

  test(
    'Transaksi selesai hanya menyimpan lima atribut yang diperlukan',
    () async {
      orders.add(order());
      await service.syncCompletedOrders('A');
      final prefs = await SharedPreferences.getInstance();
      final List<dynamic> rows = jsonDecode(
        prefs.getString('completed_sales')!,
      );
      expect(rows.single, {
        'orderId': 'ORD1',
        'productId': first,
        'tenantId': 'A',
        'quantity': 2,
        'completedAt': day.toUtc().toIso8601String(),
      });
      final sale = (await service.getCompletedSales()).single;
      expect(sale.completedAt, day);
      expect(sale.quantity, 2);
    },
  );

  for (final status in OrderStatus.values) {
    if (status == OrderStatus.completed) continue;
    test('Abaikan status ${status.name}', () async {
      orders.add(order(status: status));
      await service.syncCompletedOrders('A');
      expect(await service.getCompletedSales(), isEmpty);
    });
  }

  test('Abaikan pesanan tanpa waktu selesai, item, atau ID valid', () async {
    orders.addAll([
      order()..completedAt = null,
      order(id: 'ORD2', items: []),
      order(id: '  '),
    ]);
    await service.syncCompletedOrders('A');
    expect(await service.getCompletedSales(), isEmpty);
  });

  test('Sumber bawaan mengabaikan pesanan dummy lama', () async {
    final source = CompletedSaleService();
    await source.syncCompletedOrders(
      CartSession.itemFor(dummyProducts.first).tenantId,
    );
    expect(await source.getCompletedSales(), isEmpty);
  });

  test(
    'Abaikan ID di luar katalog, tenant salah dan jumlah tidak positif',
    () async {
      orders.add(
        order(
          items: [
            item('PRD001', 1),
            item('', 1),
            item('CAT999999', 2),
            item(first, 4, tenant: 'B'),
            item(first, 0),
            item(second, -1),
          ],
        ),
      );
      await service.syncCompletedOrders('A');
      expect(await service.getCompletedSales(), isEmpty);
    },
  );

  test(
    'Pesanan berulang dalam satu dan beberapa sinkronisasi tetap unik',
    () async {
      orders.addAll([order(), order()]);
      await service.syncCompletedOrders('A');
      await service.syncCompletedOrders('A');
      expect(await service.getCompletedSales(), hasLength(1));
      expect(await service.getTotalByDate(first, 'A', day), 2);
    },
  );

  test('Semua produk tersimpan dengan jumlah per item', () async {
    orders.add(order(items: [item(first, 2), item(second, 3)]));
    await service.syncCompletedOrders('A');
    expect(await service.getTotalByDate(first, 'A', day), 2);
    expect(await service.getTotalByDate(second, 'A', day), 3);
  });

  test('Jumlahkan beberapa pesanan produk yang sama pada satu hari', () async {
    orders.addAll([
      order(),
      order(
        id: 'ORD2',
        items: [item(first, 5)],
        completedAt: DateTime(2026, 1, 2, 23),
      ),
    ]);
    await service.syncCompletedOrders('A');
    expect(await service.getTotalByDate(first, 'A', day), 7);
  });

  test('ID pesanan dan produk yang sama tetap terpisah per tenant', () async {
    orders.addAll([order(), order(tenant: 'B')]);
    await service.syncCompletedOrders('A');
    expect(await service.getSalesByProduct(first, 'B'), isEmpty);
    await service.syncCompletedOrders('B');
    expect(await service.getSalesByProduct(first, 'A'), hasLength(1));
    expect(await service.getSalesByProduct(first, 'B'), hasLength(1));
  });

  test('Pisahkan tanggal lokal selesai, abaikan tanggal pemesanan', () async {
    final next = DateTime(2026, 1, 3, 0, 1);
    orders.addAll([order(), order(id: 'ORD2', completedAt: next.toUtc())]);
    await service.syncCompletedOrders('A');
    expect(await service.getTotalByDate(first, 'A', orders.first.createdAt), 0);
    expect(await service.getTotalByDate(first, 'A', day), 2);
    expect(await service.getTotalByDate(first, 'A', next), 2);
    expect((await service.getCompletedSales()).last.completedAt, next);
  });

  test(
    'Data lokal tetap ada setelah mulai ulang dengan sumber kosong',
    () async {
      orders.add(order());
      await service.syncCompletedOrders('A');
      final prefs = await SharedPreferences.getInstance();
      SharedPreferences.setMockInitialValues({
        'completed_sales': prefs.getString('completed_sales')!,
      });
      final restarted = CompletedSaleService(ordersForTenant: (_) => []);
      await restarted.syncCompletedOrders('A');
      expect(await restarted.getTotalByDate(first, 'A', day), 2);
    },
  );

  test('Sinkronisasi bersamaan antar-instance tidak kehilangan data', () async {
    orders.add(order());
    final other = CompletedSaleService(
      ordersForTenant: (_) => [order(), order(id: 'ORD2'), order(tenant: 'B')],
    );
    await Future.wait([
      service.syncCompletedOrders('A'),
      other.syncCompletedOrders('A'),
      other.syncCompletedOrders('B'),
      service.syncCompletedOrders('A'),
    ]);
    expect(await service.getCompletedSales(), hasLength(3));
    expect(await service.getTotalByDate(first, 'A', day), 4);
    expect(await service.getTotalByDate(first, 'B', day), 2);
  });

  test('Sumber gagal tidak merusak data atau menghentikan antrean', () async {
    orders.add(order());
    await service.syncCompletedOrders('A');
    final failed = CompletedSaleService(
      ordersForTenant: (_) => throw StateError('Gagal membaca pesanan'),
    );
    await expectLater(failed.syncCompletedOrders('A'), throwsStateError);
    expect(await service.getCompletedSales(), hasLength(1));
    orders.add(order(id: 'ORD2'));
    await service.syncCompletedOrders('A');
    expect(await service.getCompletedSales(), hasLength(2));
  });

  test('JSON lama yang rusak tidak ditimpa dengan data baru', () async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('completed_sales', '[{');
    orders.add(order());
    await expectLater(service.syncCompletedOrders('A'), throwsFormatException);
    expect(prefs.getString('completed_sales'), '[{');
  });
}
