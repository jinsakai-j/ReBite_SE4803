import 'package:flutter_test/flutter_test.dart';
import 'package:rebite_mobile/controllers/surplus_controller.dart';
import 'package:rebite_mobile/models/product.dart';
import 'package:rebite_mobile/models/surplus_prediction_model.dart';
import 'package:rebite_mobile/services/surplus_prediction_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late SurplusController controller;
  final today = DateTime.now();

  Product product(int id) => Product(
    id: id,
    name: 'Produk $id',
    image: '',
    originalPrice: 10,
    discountPrice: 8,
    stock: 5,
    category: 'Makanan',
    description: '',
    tenantName: 'Tenant',
  );

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    controller = SurplusController();
  });

  Future<void> saveDay(
    int daysAgo,
    int manual, {
    int transactions = 0,
    int id = 1,
    String tenant = 'A',
  }) {
    return controller.saveHistory(
      product: product(id),
      tenantId: tenant,
      date: DateTime(today.year, today.month, today.day - daysAgo),
      openingStock: 5,
      producedQuantity: 30,
      manualSales: manual,
      transactionSales: transactions,
    );
  }

  Future<void> prepareHistory() async {
    await saveDay(2, 14);
    await saveDay(1, 8);
    await saveDay(0, 7, transactions: 3);
    controller.setPlannedProduction(20);
  }

  test('Riwayat kosong aman dan belum menghasilkan prediksi', () async {
    await controller.loadHistory(product(1), 'A');
    controller.setPlannedProduction(20);
    expect(controller.historyCount, 0);
    expect(controller.hasEnoughHistory.value, isFalse);
    expect(controller.averageSales.value, 0);
    expect(controller.potentialSurplus.value, 0);
  });

  test('Tiga penyimpanan pada dua tanggal belum cukup', () async {
    await saveDay(1, 8);
    await saveDay(0, 10);
    await saveDay(0, 12);
    controller.setPlannedProduction(20);
    expect(controller.historyCount, 2);
    expect(controller.totalSales.value, 20);
    expect(controller.hasEnoughHistory.value, isFalse);
    expect(controller.estimatedDemand.value, 0);
    expect(controller.recommendedProduction.value, 0);
  });

  test(
    'Rencana 20 dengan penjualan 10, 8, 14 menghasilkan surplus 9',
    () async {
      await prepareHistory();
      expect(controller.salesHistory, [10, 8, 14]);
      expect(controller.historyCount, 3);
      expect(controller.totalSales.value, 32);
      expect(controller.hasEnoughHistory.value, isTrue);
      expect(controller.averageSales.value, closeTo(32 / 3, 0.00001));
      expect(controller.averageSales.value.toStringAsFixed(2), '10.67');
      expect(controller.estimatedDemand.value, 11);
      expect(controller.potentialSurplus.value, 9);
      expect(controller.recommendedProduction.value, 11);
      expect(controller.producedQuantity.value, 30);
    },
  );

  test('Surplus nol jika produksi sama atau kurang dari permintaan', () async {
    await prepareHistory();
    controller.setPlannedProduction(11);
    expect(controller.potentialSurplus.value, 0);
    controller.setPlannedProduction(5);
    expect(controller.potentialSurplus.value, 0);
    expect(controller.recommendedProduction.value, 11);
  });

  test('Edit hari yang sama menghitung ulang tanpa mengubah rencana', () async {
    await prepareHistory();
    await saveDay(1, 12);
    expect(controller.historyCount, 3);
    expect(controller.plannedProduction, 20);
    expect(controller.estimatedDemand.value, 12);
    expect(controller.potentialSurplus.value, 8);
  });

  test('Hari dengan nol penjualan tetap masuk rata-rata', () async {
    await saveDay(2, 0);
    await saveDay(1, 0);
    controller.setPlannedProduction(10);
    await saveDay(0, 6);
    expect(controller.hasEnoughHistory.value, isTrue);
    expect(controller.estimatedDemand.value, 2);
    expect(controller.potentialSurplus.value, 8);
  });

  test(
    'Ganti produk atau tenant membersihkan prediksi dan memisahkan data',
    () async {
      await saveDay(0, 1, id: 2);
      await saveDay(0, 2, tenant: 'B');
      await prepareHistory();
      final loading = controller.loadHistory(product(2), 'A');
      expect(controller.plannedProduction, 0);
      expect(controller.estimatedDemand.value, 0);
      expect(controller.potentialSurplus.value, 0);
      expect(controller.recommendedProduction.value, 0);
      await loading;
      expect(controller.salesHistory, [1]);
      await controller.loadHistory(product(1), 'A');
      expect(controller.salesHistory, [10, 8, 14]);
      controller.setPlannedProduction(20);
      await controller.loadHistory(product(1), 'B');
      expect(controller.salesHistory, [2]);
      expect(controller.hasEnoughHistory.value, isFalse);
      expect(controller.potentialSurplus.value, 0);
      expect(controller.plannedProduction, 0);
    },
  );

  test('Rencana negatif ditolak dan tidak mengganti rencana valid', () async {
    await prepareHistory();
    expect(() => controller.setPlannedProduction(-1), throwsArgumentError);
    expect(controller.plannedProduction, 20);
    final result = SurplusPredictionService.calculateFromSales(
      dailySales: [10, 8, 14],
      plannedProduction: -1,
    );
    expect(result.isAvailable, isFalse);
  });

  test('Prediksi Nasi Ayam menghasilkan 12 permintaan dan 8 surplus', () {
    final product = SurplusPredictionModel(
      productName: 'Nasi Ayam',
      category: 'Makanan',
      producedQuantity: 20,
      currentStock: 8,
      salesHistory: [12, 10, 14, 11, 13],
      salesDay: 'Senin',
      salesTime: 'Siang',
    );
    final result = SurplusPredictionService.calculate(product);

    expect(result.isAvailable, true);
    expect(result.estimatedDemand, 12);
    expect(result.potentialSurplus, 8);
    expect(result.recommendedProduction, 12);
  });
}
