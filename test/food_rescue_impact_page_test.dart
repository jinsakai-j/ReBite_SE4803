import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:rebite_mobile/controllers/surplus_controller.dart';
import 'package:rebite_mobile/data/cart_session.dart';
import 'package:rebite_mobile/data/dummy_products.dart';
import 'package:rebite_mobile/models/completed_sale_model.dart';
import 'package:rebite_mobile/pages/smart_features/food_rescue_impact_page.dart';
import 'package:rebite_mobile/services/completed_sale_service.dart';
import 'package:rebite_mobile/services/food_rescue_impact_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

final nasi = CartSession.productIdFor(dummyProducts.first);
final roti = CartSession.productIdFor(dummyProducts[1]);

CompletedSaleModel sale(
  String order,
  String product,
  int quantity, {
  int day = 1,
  String tenant = 'TNT001',
}) {
  return CompletedSaleModel(
    orderId: order,
    productId: product,
    tenantId: tenant,
    quantity: quantity,
    completedAt: DateTime(2026, 1, day, 14, 5),
  );
}

final example = [
  sale('ORD001', roti, 3),
  sale('ORD001', nasi, 2),
  sale('ORD002', nasi, 4, day: 2),
];

Future<void> save(List<CompletedSaleModel> sales) async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString('completed_sales', jsonEncode(sales));
}

Future<void> openPage(WidgetTester tester, {String tenant = 'TNT001'}) async {
  await tester.pumpWidget(
    MaterialApp(home: FoodRescueImpactPage(tenantId: tenant)),
  );
  await tester.pumpAndSettle();
}

Future<void> refresh(WidgetTester tester) async {
  await tester.drag(find.byType(ListView), const Offset(0, 400));
  await tester.pumpAndSettle();
}

Finder cardWith(String text) =>
    find.ancestor(of: find.text(text), matching: find.byType(Card));

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() => Get.reset());

  testWidgets('Loading awal lalu statistik kosong', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: FoodRescueImpactPage()));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.byType(AppBar), findsOneWidget);
    expect(find.text('0 Porsi'), findsOneWidget);
    expect(find.text('0 Pesanan Selesai'), findsOneWidget);
    expect(find.text('Belum ada makanan yang terselamatkan.'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsNothing);
  });

  testWidgets('Total porsi, pesanan unik dan ringkasan dari porsi terbanyak', (
    tester,
  ) async {
    await save(example);
    await openPage(tester);
    expect(find.text('9 Porsi'), findsOneWidget);
    expect(find.text('2 Pesanan Selesai'), findsOneWidget);
    final summary = cardWith('6 porsi');
    final rice = find.descendant(of: summary, matching: find.text('Nasi Ayam'));
    final bread = find.descendant(
      of: summary,
      matching: find.text('Roti Croissant'),
    );
    expect(tester.getTopLeft(rice).dy, lessThan(tester.getTopLeft(bread).dy));
    expect(
      find.descendant(of: summary, matching: find.text('3 porsi')),
      findsOneWidget,
    );
    final bars = tester.widgetList<LinearProgressIndicator>(
      find.byType(LinearProgressIndicator),
    );
    expect(bars.map((bar) => bar.value), [6 / 9, 3 / 9]);
  });

  testWidgets('Pesanan terbaru di atas, beberapa produk dalam satu kartu', (
    tester,
  ) async {
    await save(example);
    await openPage(tester);
    await tester.drag(find.byType(ListView), const Offset(0, -500));
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.text('ORD002')).dy,
      lessThan(tester.getTopLeft(find.text('ORD001')).dy),
    );
    expect(find.text('Selesai'), findsNWidgets(2));
    for (final label in ['Nasi Ayam', '2 porsi', 'Roti Croissant', '3 porsi']) {
      expect(
        find.descendant(of: cardWith('ORD001'), matching: find.text(label)),
        findsOneWidget,
      );
    }
    for (final label in ['02/01/2026 • 14:05', 'Nasi Ayam', '4 porsi']) {
      expect(
        find.descendant(of: cardWith('ORD002'), matching: find.text(label)),
        findsOneWidget,
      );
    }
  });

  testWidgets('Produk di luar katalog tetap muncul dengan ID dan porsi', (
    tester,
  ) async {
    await save([sale('lama', 'CAT999999', 7)]);
    await openPage(tester);
    expect(find.text('7 Porsi'), findsOneWidget);
    expect(find.text('CAT999999'), findsNWidgets(2));
    expect(find.text('7 porsi'), findsNWidgets(2));
  });

  testWidgets('Tarik dari kosong dan ulangi tanpa menggandakan transaksi', (
    tester,
  ) async {
    await openPage(tester);
    await save(example);
    for (int i = 0; i < 2; i++) {
      await refresh(tester);
      expect(find.text('9 Porsi'), findsOneWidget);
      expect(find.text('2 Pesanan Selesai'), findsOneWidget);
    }
  });

  testWidgets('Sinkronisasi gagal mempertahankan data lokal sampai Coba Lagi', (
    tester,
  ) async {
    await save([example.first]);
    bool failed = true;
    int attempts = 0;
    final sales = CompletedSaleService(
      ordersForTenant: (_) {
        attempts++;
        if (failed) throw StateError('Tidak tersedia');
        return [];
      },
    );
    Get.put(
      SurplusController(
        impactService: FoodRescueImpactService(completedSales: sales),
      ),
    );
    await openPage(tester);
    expect(attempts, 1);
    expect(find.textContaining('Sinkronisasi gagal'), findsOneWidget);
    expect(find.text('3 Porsi'), findsOneWidget);
    await save(example);
    failed = false;
    await tester.tap(find.text('Coba Lagi'));
    await tester.pumpAndSettle();
    expect(attempts, 2);
    expect(find.text('Coba Lagi'), findsNothing);
    expect(find.text('9 Porsi'), findsOneWidget);
  });

  testWidgets('Pergantian tenant mengganti statistik dan riwayat', (
    tester,
  ) async {
    await save([...example, sale('ORD003', roti, 5, tenant: 'B')]);
    await openPage(tester);
    expect(find.text('9 Porsi'), findsOneWidget);
    await openPage(tester, tenant: 'B');
    expect(find.text('5 Porsi'), findsOneWidget);
    expect(find.text('ORD003'), findsOneWidget);
    expect(find.text('Nasi Ayam'), findsNothing);
  });

  testWidgets('Riwayat panjang dapat digulir pada layar kecil', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 568);
    addTearDown(tester.view.reset);
    const longId =
        'Produk lama dengan nama yang sangat panjang dan perlu beberapa baris';
    await save([
      for (int i = 1; i <= 25; i++)
        sale('ORD-PESANAN-PANJANG-$i', longId, 1, day: i),
    ]);
    await openPage(tester);
    expect(find.text('25 Porsi'), findsOneWidget);
    final last = find.text('ORD-PESANAN-PANJANG-1');
    expect(last, findsNothing);
    await tester.scrollUntilVisible(last, 300);
    await tester.pumpAndSettle();
    expect(last, findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
