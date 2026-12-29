import 'package:get/get.dart';

import '../data/cart_session.dart';
import '../models/product.dart';
import '../models/sales_history_model.dart';
import '../services/sales_history_service.dart';
import '../services/surplus_prediction_service.dart';

class SurplusController extends GetxController {
  final SalesHistoryService _historyService;
  SurplusController({SalesHistoryService? historyService})
    : _historyService = historyService ?? SalesHistoryService();

  final pendingSales = <PendingSale>[].obs;
  final syncFailed = false.obs;
  bool get hasIncompleteSales => syncFailed.value || pendingSales.isNotEmpty;
  int _request = 0;
  final historyRecords = <SalesHistoryModel>[].obs;
  final salesHistory = <int>[].obs;
  final producedQuantity = 0.obs;
  final currentStock = 0.obs;

  final _plannedProduction = 0.obs;
  int get plannedProduction => _plannedProduction.value;
  int get historyCount => salesHistory.length;
  final totalSales = 0.obs;
  final averageSales = 0.0.obs;
  final estimatedDemand = 0.obs;
  final potentialSurplus = 0.obs;
  final recommendedProduction = 0.obs;
  final hasEnoughHistory = false.obs;

  String? _productId;
  String? _tenantId;

  void setPlannedProduction(int quantity) {
    if (quantity < 0) {
      throw ArgumentError('Rencana produksi tidak boleh negatif.');
    }
    _plannedProduction.value = quantity;
    _updatePrediction();
  }

  void _updatePrediction() {
    final result = SurplusPredictionService.calculateFromSales(
      dailySales: salesHistory,
      plannedProduction: plannedProduction,
    );
    totalSales.value = result.totalSales;
    averageSales.value = result.averageSales;
    hasEnoughHistory.value = result.isAvailable;
    estimatedDemand.value = result.estimatedDemand;
    potentialSurplus.value = result.potentialSurplus;
    recommendedProduction.value = result.recommendedProduction;
  }

  Future<void> loadHistory(Product product, String tenantId) {
    return _refresh(product, tenantId);
  }

  Future<void> _refresh(
    Product product,
    String tenantId, {
    SalesHistoryModel? edit,
  }) async {
    final request = ++_request;
    final productId = CartSession.productIdFor(product);
    if (_productId != productId || _tenantId != tenantId) {
      _productId = productId;
      _tenantId = tenantId;
      _plannedProduction.value = 0;
      pendingSales.clear();
      syncFailed.value = false;
      _applyHistory([]);
    }

    try {
      final result = await _historyService.syncHistory(
        productId,
        tenantId,
        edit: edit,
      );
      if (request != _request) return;
      syncFailed.value = false;
      pendingSales.assignAll(result.pending);
      _applyHistory(result.records);
    } catch (error) {
      if (request == _request && (edit == null || error is! ArgumentError)) {
        syncFailed.value = true;
        if (historyRecords.isEmpty && edit == null) {
          // Halaman yang baru dibuka belum memiliki salinan riwayat.
          final saved = await _historyService.getHistoryByProduct(
            productId,
            tenantId,
          );
          if (request == _request) _applyHistory(saved);
        }
      }
      rethrow;
    }
  }

  void _applyHistory(List<SalesHistoryModel> records) {
    // SalesHistoryService menyimpan satu catatan per tanggal untuk produk ini.
    historyRecords.assignAll(records);
    salesHistory.assignAll(records.map((item) => item.totalSales));

    // Gunakan catatan terbaru, atau nol jika produk belum memiliki riwayat.
    producedQuantity.value = records.isEmpty
        ? 0
        : records.first.producedQuantity;
    currentStock.value = records.isEmpty ? 0 : records.first.remainingStock;
    _updatePrediction();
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
    await _refresh(product, tenantId, edit: item);
  }
}
