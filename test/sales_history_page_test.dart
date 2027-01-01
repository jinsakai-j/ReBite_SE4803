import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rebite_mobile/data/cart_session.dart';
import 'package:rebite_mobile/data/dummy_products.dart';
import 'package:rebite_mobile/models/sales_history_model.dart';
import 'package:rebite_mobile/pages/smart_features/sales_history_page.dart';
import 'package:rebite_mobile/services/sales_history_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> setSales(Map<String, int> orders) async {
  final cart = CartSession.itemFor(dummyProducts.first);
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString(
    'completed_sales',
    jsonEncode([
      for (final order in orders.entries)
        {
          'productId': cart.productId,
          'tenantId': cart.tenantId,
          'orderId': order.key,
          'quantity': order.value,
          'completedAt': '2025-01-04T12:00:00',
        },
    ]),
  );
}

Future<void> tapLabel(WidgetTester tester, String label) async {
  final target = find.text(label);
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('Lengkapi transaksi otomatis pada layar kecil', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 568);
    addTearDown(tester.view.reset);
    await setSales({'a': 2, 'b': 3});
    await tester.pumpWidget(const MaterialApp(home: SalesHistoryPage()));
    await tester.pumpAndSettle();
    expect(find.text('Riwayat Perlu Dilengkapi'), findsOneWidget);
    expect(find.textContaining('5 porsi penjualan'), findsOneWidget);
    expect(find.textContaining('4 Januari 2025'), findsOneWidget);
    await tapLabel(tester, 'Lengkapi Riwayat');
    expect(tester.widget<ListTile>(find.byType(ListTile)).onTap, isNull);
    expect(find.textContaining('4 Januari 2025'), findsOneWidget);
    expect(
      find.text('Masukkan penjualan di luar aplikasi ReBite.'),
      findsOneWidget,
    );
    expect(find.text('Penjualan dari transaksi: 5 porsi'), findsOneWidget);
    final fields = find.byType(TextFormField);
    expect(fields, findsNWidgets(3));
    await tester.enterText(fields.at(0), '1');
    await tester.enterText(fields.at(1), '7');
    await tester.enterText(fields.at(2), '2');
    await tapLabel(tester, 'Simpan');
    expect(find.text('Lengkapi Riwayat'), findsNothing);
    expect(find.text('5 porsi'), findsOneWidget);
    final saved = (await SalesHistoryService().getHistory()).single;
    expect(saved.date, DateTime(2025, 1, 4));
    expect(saved.totalSales, 7);
    expect(saved.remainingStock, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Perbaiki stok memakai transaksi lama dan tambahan sekali saja', (
    tester,
  ) async {
    final cart = CartSession.itemFor(dummyProducts.first);
    final service = SalesHistoryService();
    await setSales({'a': 2});
    await service.saveHistory(
      SalesHistoryModel(
        productId: cart.productId,
        tenantId: cart.tenantId,
        date: DateTime(2025, 1, 4),
        openingStock: 1,
        producedQuantity: 4,
        manualSales: 3,
        transactionSales: 0,
      ),
    );
    await setSales({'a': 2, 'b': 4});
    await tester.pumpWidget(const MaterialApp(home: SalesHistoryPage()));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('4 Januari 2025 mencapai 6 porsi'),
      findsOneWidget,
    );
    await tapLabel(tester, 'Perbaiki Riwayat');
    expect(find.text('Penjualan dari transaksi: 6 porsi'), findsOneWidget);
    expect(
      tester
          .widgetList<EditableText>(find.byType(EditableText))
          .map((e) => e.controller.text),
      ['1', '4', '3'],
    );
    await tapLabel(tester, 'Simpan');
    expect(find.textContaining('melebihi stok'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).at(1), '8');
    await tapLabel(tester, 'Simpan');
    expect(find.text('Perbaiki Riwayat'), findsNothing);
    expect(find.text('6 porsi'), findsOneWidget);
    final saved = (await service.getHistory()).single;
    expect(saved.manualSales, 3);
    expect(saved.remainingStock, 0);
    expect(saved.syncedOrderIds, ['a', 'b']);
  });

  testWidgets(
    'Sinkronisasi gagal tetap menampilkan riwayat lokal dan bisa diulang',
    (tester) async {
      final cart = CartSession.itemFor(dummyProducts.first);
      await SalesHistoryService().saveHistory(
        SalesHistoryModel(
          productId: cart.productId,
          tenantId: cart.tenantId,
          date: DateTime(2025, 1, 4),
          openingStock: 8,
          producedQuantity: 4,
          manualSales: 3,
          transactionSales: 0,
        ),
      );
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('completed_sales', 'rusak');
      await tester.pumpWidget(const MaterialApp(home: SalesHistoryPage()));
      await tester.pumpAndSettle();
      expect(find.text('Sinkronisasi gagal'), findsOneWidget);
      expect(find.text('9 porsi'), findsOneWidget);
      await setSales({'a': 2});
      await tapLabel(tester, 'Coba Lagi');
      expect(find.text('Sinkronisasi gagal'), findsNothing);
      expect(find.text('2 porsi'), findsOneWidget);
      expect(find.text('7 porsi'), findsOneWidget);
    },
  );

  testWidgets('Form dapat digulir dan dibatalkan saat keyboard muncul', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 568);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: SalesHistoryPage()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tambah Riwayat'));
    await tester.pumpAndSettle();
    tester.view.viewInsets = const FakeViewPadding(bottom: 260);
    await tester.enterText(find.byType(TextFormField).first, '5');
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Batal'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();
    expect(find.text('Riwayat Penjualan'), findsOneWidget);
    expect(await SalesHistoryService().getHistory(), isEmpty);
  });

  testWidgets('Tambah riwayat, validasi input, dan ganti produk', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: SalesHistoryPage()));
    await tester.pumpAndSettle();
    expect(find.textContaining('Belum ada riwayat'), findsOneWidget);
    await tester.tap(find.text('Tambah Riwayat'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tanggal'));
    await tester.pumpAndSettle();
    expect(find.byType(DatePickerDialog), findsOneWidget);
    await tester.tap(find.text('Batal').last);
    await tester.pumpAndSettle();

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), '-1');
    await tester.enterText(fields.at(1), '2.5');
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    expect(find.textContaining('bilangan bulat'), findsNWidgets(2));
    expect(find.textContaining('wajib diisi'), findsOneWidget);

    await tester.enterText(fields.at(0), '3');
    await tester.enterText(fields.at(1), '5');
    await tester.enterText(fields.at(2), '2');
    await tester.ensureVisible(find.text('Simpan'));
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    expect(find.text('6 porsi'), findsOneWidget);
    expect(find.textContaining('berhasil disimpan'), findsOneWidget);
    await tester.tap(find.text(dummyProducts.first.name));
    await tester.pumpAndSettle();
    await tester.tap(find.text(dummyProducts[1].name).last);
    await tester.pumpAndSettle();
    expect(find.textContaining('Belum ada riwayat'), findsOneWidget);
  });

  testWidgets('Edit mempertahankan transaksi dan memeriksa total penjualan', (
    tester,
  ) async {
    final cart = CartSession.itemFor(dummyProducts.first);
    final service = SalesHistoryService();
    await service.saveHistory(
      SalesHistoryModel(
        productId: cart.productId,
        tenantId: cart.tenantId,
        date: DateTime.now(),
        openingStock: 4,
        producedQuantity: 6,
        manualSales: 1,
        transactionSales: 3,
      ),
    );
    await tester.pumpWidget(const MaterialApp(home: SalesHistoryPage()));
    await tester.pumpAndSettle();
    expect(find.text('Transaksi Lama Perlu Diperiksa'), findsOneWidget);
    expect(find.text('Lengkapi Riwayat'), findsNothing);
    expect(find.text('Perbaiki Riwayat'), findsNothing);
    await tester.tap(find.byTooltip('Edit riwayat'));
    await tester.pumpAndSettle();
    final manual = find.byType(TextFormField).last;
    await tester.enterText(manual, '8');
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    expect(find.textContaining('melebihi stok'), findsOneWidget);
    await tester.enterText(manual, '7');
    await tester.ensureVisible(find.text('Simpan'));
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    expect(find.text('0 porsi'), findsOneWidget);
    final saved = (await service.getHistory()).single;
    expect(saved.manualSales, 7);
    expect(saved.transactionSales, 3);
    expect(find.text('Transaksi Lama Perlu Diperiksa'), findsOneWidget);
  });
}
