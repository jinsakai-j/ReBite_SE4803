import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rebite_mobile/data/cart_session.dart';
import 'package:rebite_mobile/data/dummy_products.dart';
import 'package:rebite_mobile/models/sales_history_model.dart';
import 'package:rebite_mobile/pages/smart_features/surplus_prediction_page.dart';
import 'package:rebite_mobile/services/sales_history_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> openPage(WidgetTester tester, List<int> sales) async {
  for (int i = 0; i < sales.length; i++) {
    final cart = CartSession.itemFor(dummyProducts.first);
    await SalesHistoryService().saveHistory(
      SalesHistoryModel(
        productId: cart.productId,
        tenantId: cart.tenantId,
        date: DateTime(2025, 1, i + 1),
        openingStock: 0,
        producedQuantity: 30,
        manualSales: sales[i],
        transactionSales: 0,
      ),
    );
  }
  await tester.pumpWidget(const MaterialApp(home: SurplusPredictionPage()));
  await tester.pumpAndSettle();
}

Future<void> tapText(WidgetTester tester, String label) async {
  final target = find.text(label);
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<void> calculate(WidgetTester tester, String value) async {
  await tester.enterText(find.byType(TextFormField), value);
  await tapText(tester, 'Hitung Prediksi');
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets(
    'Peringatan mengikuti produk dan prediksi dihitung ulang setelah dilengkapi',
    (tester) async {
      final cart = CartSession.itemFor(dummyProducts.first);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        'completed_sales',
        jsonEncode([
          {
            'productId': cart.productId,
            'tenantId': cart.tenantId,
            'orderId': 'baru',
            'quantity': 10,
            'completedAt': '2025-01-04T12:00:00',
          },
        ]),
      );
      await openPage(tester, [2, 2, 2]);
      final notice = find.textContaining('Sebagian transaksi');
      expect(notice, findsOneWidget);
      await tapText(tester, dummyProducts.first.name);
      await tester.tap(find.text(dummyProducts[1].name).last);
      await tester.pumpAndSettle();
      expect(notice, findsNothing);
      expect(find.text('0 hari'), findsOneWidget);
      await tapText(tester, dummyProducts[1].name);
      await tester.tap(find.text(dummyProducts.first.name).last);
      await tester.pumpAndSettle();
      expect(notice, findsOneWidget);
      await calculate(tester, '12');
      expect(find.text('Potensi surplus: 10 porsi'), findsOneWidget);
      await tapText(tester, 'Kelola Riwayat Penjualan');
      await tapText(tester, 'Lengkapi Riwayat');
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), '0');
      await tester.enterText(fields.at(1), '10');
      await tester.enterText(fields.at(2), '0');
      await tapText(tester, 'Simpan');
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(notice, findsNothing);
      expect(find.text('4 hari'), findsOneWidget);
      expect(find.text('Potensi surplus: 8 porsi'), findsOneWidget);
    },
  );

  testWidgets('Prediksi membedakan kegagalan sinkronisasi', (tester) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('completed_sales', 'rusak');
    await openPage(tester, []);
    expect(find.textContaining('Sinkronisasi gagal'), findsOneWidget);
    expect(find.text('Kelola Riwayat Penjualan'), findsOneWidget);
    await prefs.remove('completed_sales');
    await tapText(tester, 'Coba Lagi');
    expect(find.textContaining('Sinkronisasi gagal'), findsNothing);
  });

  testWidgets('Katalog kosong', (tester) async {
    final products = dummyProducts.toList();
    addTearDown(() => dummyProducts.addAll(products));
    dummyProducts.clear();
    await openPage(tester, []);
    expect(find.text('Belum ada produk di katalog.'), findsOneWidget);
  });

  testWidgets('Riwayat kosong menawarkan pengelolaan riwayat', (tester) async {
    await openPage(tester, []);
    expect(find.textContaining('Belum ada riwayat'), findsOneWidget);
    expect(find.text('Kelola Riwayat Penjualan'), findsOneWidget);
    expect(find.text('Hasil Prediksi'), findsNothing);
  });

  testWidgets('Dua hari hanya menampilkan ringkasan', (tester) async {
    await openPage(tester, [3, 4]);
    expect(find.textContaining('Saat ini tersedia 2 hari'), findsOneWidget);
    expect(find.text('3,50 porsi/hari'), findsOneWidget);
    expect(
      tester.widget<ElevatedButton>(find.byType(ElevatedButton)).onPressed,
      isNull,
    );
  });

  testWidgets(
    'Menolak input kosong, negatif, pecahan, teks dan angka terlalu besar',
    (tester) async {
      await openPage(tester, [1, 2, 3]);
      await tapText(tester, 'Hitung Prediksi');
      expect(find.textContaining('wajib diisi'), findsOneWidget);
      for (final input in ['-1', '2.5', 'abc', '999999999999999999999']) {
        await calculate(tester, input);
        expect(find.textContaining('bilangan bulat'), findsOneWidget);
        expect(find.text('Hasil Prediksi'), findsNothing);
      }
    },
  );

  testWidgets('Prediksi dan rincian memakai penjualan per tanggal', (
    tester,
  ) async {
    await openPage(tester, [10, 8, 14]);
    await calculate(tester, '20');
    expect(find.text('3 hari'), findsOneWidget);
    expect(find.text('32 porsi'), findsOneWidget);
    expect(find.text('10,67 porsi/hari'), findsOneWidget);
    expect(find.text('11 porsi'), findsNWidgets(2));
    expect(find.text('Potensi surplus: 9 porsi'), findsOneWidget);
    expect(find.text('1/1/2025'), findsNothing);
    await tapText(tester, 'Rincian Perhitungan');
    expect(find.text('1/1/2025'), findsOneWidget);
    expect(
      find.text('Total penjualan = 10 + 8 + 14 = 32 porsi'),
      findsOneWidget,
    );
    expect(find.text('Rata-rata = 32 / 3 = 10,67 porsi/hari'), findsOneWidget);
    expect(find.text('Prediksi surplus = 20 - 11 = 9 porsi'), findsOneWidget);
    await tapText(tester, 'Rincian Perhitungan');
    expect(find.text('1/1/2025'), findsNothing);
  });

  testWidgets(
    'Perubahan input menghapus hasil dan membedakan dua kondisi tanpa surplus',
    (tester) async {
      await openPage(tester, [2, 3, 4]);
      await calculate(tester, '3');
      expect(find.textContaining('sesuai dengan estimasi'), findsOneWidget);
      await tester.enterText(find.byType(TextFormField), '0');
      await tester.pumpAndSettle();
      expect(find.text('Hasil Prediksi'), findsNothing);
      await tapText(tester, 'Hitung Prediksi');
      expect(find.text('Potensi surplus: 0 porsi'), findsOneWidget);
      expect(find.textContaining('di bawah estimasi'), findsOneWidget);
    },
  );

  testWidgets(
    'Ganti produk membersihkan hasil dan membuka riwayat produk terpilih',
    (tester) async {
      await openPage(tester, [2, 3, 4]);
      await calculate(tester, '6');
      await tapText(tester, dummyProducts.first.name);
      await tester.tap(find.text(dummyProducts[1].name).last);
      await tester.pumpAndSettle();
      expect(find.text('Hasil Prediksi'), findsNothing);
      expect(find.text('6'), findsNothing);
      await tapText(tester, 'Kelola Riwayat Penjualan');
      expect(find.text(dummyProducts[1].name), findsOneWidget);
      expect(find.textContaining('Belum ada riwayat'), findsOneWidget);
    },
  );

  testWidgets('Edit riwayat memperbarui hasil saat kembali', (tester) async {
    await openPage(tester, [10, 8, 14]);
    await calculate(tester, '20');
    await tapText(tester, 'Kelola Riwayat Penjualan');
    await tester.tap(find.byTooltip('Edit riwayat').first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).last, '6');
    await tapText(tester, 'Simpan');
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('24 porsi'), findsOneWidget);
    expect(find.text('Potensi surplus: 12 porsi'), findsOneWidget);
  });

  testWidgets('Layar kecil tetap dapat digulir saat keyboard terbuka', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 568);
    addTearDown(tester.view.reset);
    await openPage(tester, [10, 8, 14]);
    tester.view.viewInsets = const FakeViewPadding(bottom: 260);
    await calculate(tester, '20');
    await tapText(tester, 'Rincian Perhitungan');
    await tester.ensureVisible(
      find.text('Prediksi surplus = 20 - 11 = 9 porsi'),
    );
    expect(tester.takeException(), isNull);
  });
}
