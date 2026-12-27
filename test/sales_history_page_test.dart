import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rebite_mobile/data/cart_session.dart';
import 'package:rebite_mobile/data/dummy_products.dart';
import 'package:rebite_mobile/models/sales_history_model.dart';
import 'package:rebite_mobile/pages/smart_features/sales_history_page.dart';
import 'package:rebite_mobile/services/sales_history_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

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
  });
}
