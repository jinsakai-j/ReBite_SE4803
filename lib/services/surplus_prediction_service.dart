import '../models/surplus_prediction_model.dart';

class SurplusPredictionResult {
  final bool isAvailable;
  final int totalSales;
  final double averageSales;
  final int estimatedDemand;
  final int potentialSurplus;
  final int recommendedProduction;
  final String message;

  SurplusPredictionResult({
    required this.isAvailable,
    required this.totalSales,
    required this.averageSales,
    required this.estimatedDemand,
    required this.potentialSurplus,
    required this.recommendedProduction,
    required this.message,
  });
}

class SurplusPredictionService {
  static SurplusPredictionResult calculate(SurplusPredictionModel product) {
    return calculateFromSales(
      dailySales: product.salesHistory,
      plannedProduction: product.producedQuantity,
      currentStock: product.currentStock,
    );
  }

  static SurplusPredictionResult calculateFromSales({
    required List<int> dailySales,
    required int plannedProduction,
    int currentStock = 0,
  }) {
    if (dailySales.any((sales) => sales < 0) ||
        plannedProduction < 0 ||
        currentStock < 0) {
      return SurplusPredictionResult(
        isAvailable: false,
        totalSales: 0,
        averageSales: 0,
        estimatedDemand: 0,
        potentialSurplus: 0,
        recommendedProduction: 0,
        message: 'Data produksi, stok, atau penjualan tidak valid.',
      );
    }

    int totalSales = 0;
    for (int sales in dailySales) {
      totalSales += sales;
    }

    final averageSales = dailySales.isEmpty
        ? 0.0
        : totalSales / dailySales.length;
    if (dailySales.length < 3) {
      return SurplusPredictionResult(
        isAvailable: false,
        totalSales: totalSales,
        averageSales: averageSales,
        estimatedDemand: 0,
        potentialSurplus: 0,
        recommendedProduction: 0,
        message: 'Data penjualan belum cukup untuk membuat prediksi.',
      );
    }

    final int estimatedDemand = averageSales.ceil();
    int potentialSurplus = plannedProduction - estimatedDemand;
    if (potentialSurplus < 0) {
      potentialSurplus = 0;
    }

    return SurplusPredictionResult(
      isAvailable: true,
      totalSales: totalSales,
      averageSales: averageSales,
      estimatedDemand: estimatedDemand,
      potentialSurplus: potentialSurplus,
      recommendedProduction: estimatedDemand,
      message: 'Hasil merupakan estimasi berdasarkan riwayat penjualan.',
    );
  }
}
