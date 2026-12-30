import '../models/completed_sale_model.dart';
import '../models/food_rescue_impact_model.dart';
import 'completed_sale_service.dart';

class FoodRescueImpactResult {
  final int totalRescuedPortions;
  final int completedOrders;
  final Map<String, int> portionsByProduct;
  final List<CompletedSaleModel> history;
  final bool syncFailed;

  FoodRescueImpactResult({
    required this.totalRescuedPortions,
    required this.completedOrders,
    this.portionsByProduct = const {},
    this.history = const [],
    this.syncFailed = false,
  });
}

class FoodRescueImpactService {
  final CompletedSaleService _completedSales;

  FoodRescueImpactService({CompletedSaleService? completedSales})
    : _completedSales = completedSales ?? CompletedSaleService();

  Future<FoodRescueImpactResult> loadImpact(String tenantId) async {
    bool syncFailed = false;
    try {
      await _completedSales.syncCompletedOrders(tenantId);
    } catch (_) {
      // Transaksi yang sudah tersimpan tetap bisa dihitung.
      syncFailed = true;
    }

    final sales = await _completedSales.getCompletedSales();
    final history = <CompletedSaleModel>[];
    final portionsByProduct = <String, int>{};
    final orderIds = <String>{};
    final items = <(String, String)>{};
    int total = 0;

    for (final sale in sales) {
      if (sale.tenantId != tenantId ||
          sale.tenantId.trim().isEmpty ||
          sale.orderId.trim().isEmpty ||
          sale.productId.trim().isEmpty ||
          sale.quantity <= 0) {
        continue;
      }
      // Setelah filter tenant, cukup cek pasangan pesanan dan produk.
      if (!items.add((sale.orderId, sale.productId))) continue;

      history.add(sale);
      orderIds.add(sale.orderId);
      total += sale.quantity;
      portionsByProduct[sale.productId] =
          (portionsByProduct[sale.productId] ?? 0) + sale.quantity;
    }
    history.sort((a, b) => b.completedAt.compareTo(a.completedAt));

    return FoodRescueImpactResult(
      totalRescuedPortions: total,
      completedOrders: orderIds.length,
      portionsByProduct: portionsByProduct,
      history: history,
      syncFailed: syncFailed,
    );
  }

  // Halaman lama masih mengirim satu baris per pesanan.
  static FoodRescueImpactResult calculate(List<FoodRescueImpactModel> orders) {
    final Set<String> countedOrderIds = {};

    int totalRescuedPortions = 0;
    int completedOrders = 0;

    for (final order in orders) {
      if (!order.isPickedUp) {
        continue;
      }

      if (countedOrderIds.contains(order.orderId)) {
        continue;
      }

      countedOrderIds.add(order.orderId);

      totalRescuedPortions += order.quantity;
      completedOrders++;
    }

    return FoodRescueImpactResult(
      totalRescuedPortions: totalRescuedPortions,
      completedOrders: completedOrders,
    );
  }
}
