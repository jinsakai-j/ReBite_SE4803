import 'package:get/get.dart';

import '../data/cart_session.dart';
import '../models/product.dart';
import '../models/sales_history_model.dart';
import '../services/sales_history_service.dart';

class SurplusController extends GetxController {
  final _historyService = SalesHistoryService();
  final historyRecords = <SalesHistoryModel>[].obs;
  final salesHistory = <int>[].obs;
  final producedQuantity = 0.obs;
  final currentStock = 0.obs;

  final averageSales = 0.0.obs;
  final estimatedDemand = 0.obs;
  final potentialSurplus = 0.obs;
  final hasEnoughHistory = false.obs;

  Future<void> loadHistory(Product product, String tenantId) async {
    final records = await _historyService.getHistoryByProduct(
      CartSession.productIdFor(product),
      tenantId,
    );

    historyRecords.assignAll(records);
    salesHistory.assignAll(records.map((item) => item.totalSales));
    hasEnoughHistory.value = records.length >= 3;

    // Gunakan catatan terbaru, atau nol jika produk belum memiliki riwayat.
    producedQuantity.value = records.isEmpty
        ? 0
        : records.first.producedQuantity;
    currentStock.value = records.isEmpty ? 0 : records.first.remainingStock;
  }

  Future<void> saveHistory({
    required Product product,
    required String tenantId,
    required DateTime date,
    required int openingStock,
    required int producedQuantity,
    required int manualSales,
    required int transactionSales,
  }) async {
    final item = SalesHistoryModel(
      productId: CartSession.productIdFor(product),
      tenantId: tenantId,
      date: date,
      openingStock: openingStock,
      producedQuantity: producedQuantity,
      manualSales: manualSales,
      transactionSales: transactionSales,
    );
    await _historyService.saveHistory(item);
    await loadHistory(product, tenantId);
  }
}
