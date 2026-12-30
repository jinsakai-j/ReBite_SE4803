import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../controllers/surplus_controller.dart';
import '../../data/cart_session.dart';
import '../../data/dummy_products.dart';
import '../../models/completed_sale_model.dart';
import '../../theme/app_colors.dart';

class FoodRescueImpactPage extends StatefulWidget {
  const FoodRescueImpactPage({super.key, this.tenantId = 'TNT001'});

  final String tenantId;

  @override
  State<FoodRescueImpactPage> createState() => _FoodRescueImpactPageState();
}

class _FoodRescueImpactPageState extends State<FoodRescueImpactPage> {
  final controller = Get.isRegistered<SurplusController>()
      ? Get.find<SurplusController>()
      : SurplusController();

  static const heading = TextStyle(fontSize: 17, fontWeight: FontWeight.w600);
  static const muted = TextStyle(fontSize: 13, color: Color(0xFF53645A));
  static const green = AppColors.primary;
  static const mint = Color(0xFFE5F5EB);

  @override
  void initState() {
    super.initState();
    _reload();
  }

  @override
  void didUpdateWidget(FoodRescueImpactPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.tenantId != oldWidget.tenantId) _reload();
  }

  Future<void> _reload() => controller.loadImpact(widget.tenantId);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.textPrimary,
        title: const FittedBox(
          fit: BoxFit.scaleDown,
          child: Text('Food Rescue Impact', style: heading),
        ),
      ),
      body: SafeArea(
        child: RefreshIndicator(
          color: green,
          onRefresh: _reload,
          child: Obx(_content),
        ),
      ),
    );
  }

  Widget _content() {
    final loading = controller.isImpactLoading.value;
    final failed = controller.impactSyncFailed.value;
    final total = controller.totalRescuedPortions.value;
    final count = controller.completedOrders.value;
    final products = controller.portionsByProduct.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final names = {
      for (final product in dummyProducts)
        CartSession.productIdFor(product): product.name,
    };

    // Riwayat dari controller sudah diurutkan dari yang terbaru.
    final grouped = <String, List<CompletedSaleModel>>{};
    for (final sale in controller.impactHistory) {
      grouped.putIfAbsent(sale.orderId, () => []).add(sale);
    }
    final orders = grouped.values.toList();

    if (loading && orders.isEmpty) {
      return const Center(child: CircularProgressIndicator(color: green));
    }

    return ListView.builder(
      key: ValueKey(widget.tenantId),
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      itemCount: orders.length + 1,
      itemBuilder: (context, index) {
        if (index > 0) return _orderCard(orders[index - 1], names);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Lihat berapa banyak makanan yang berhasil diselamatkan melalui pesanan ReBite.',
              style: muted,
            ),
            if (failed) _warning(orders.isNotEmpty, loading),
            _statistics(total, count),
            const Text(
              'Setiap porsi dihitung setelah pembeli mengambil makanan dan pesanan dinyatakan selesai.',
              style: muted,
            ),
            if (orders.isEmpty && !failed)
              _card(
                const Column(
                  children: [
                    Icon(Icons.restaurant_outlined, size: 36, color: green),
                    SizedBox(height: 12),
                    Text(
                      'Belum ada makanan yang terselamatkan.',
                      textAlign: TextAlign.center,
                      style: heading,
                    ),
                    SizedBox(height: 6),
                    Text(
                      'Statistik akan diperbarui setelah pesanan berhasil diambil oleh pembeli.',
                      textAlign: TextAlign.center,
                      style: muted,
                    ),
                  ],
                ),
              ),
            if (orders.isNotEmpty) ...[
              const SizedBox(height: 24),
              const Text('Ringkasan per Produk', style: heading),
              _card(
                Column(
                  children: [
                    for (final product in products) ...[
                      _productRow(
                        names[product.key] ?? product.key,
                        product.value,
                      ),
                      const SizedBox(height: 6),
                      LinearProgressIndicator(
                        value: total > 0 ? product.value / total : 0,
                        minHeight: 7,
                        borderRadius: BorderRadius.circular(6),
                        color: green,
                        backgroundColor: mint,
                      ),
                      if (product != products.last) const SizedBox(height: 16),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),
              const Text('Riwayat Penyelamatan', style: heading),
            ],
          ],
        );
      },
    );
  }

  Widget _card(Widget child) {
    return Card(
      color: AppColors.card,
      elevation: 0,
      margin: const EdgeInsets.only(top: 12, bottom: 4),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppColors.border),
      ),
      child: Padding(padding: const EdgeInsets.all(16), child: child),
    );
  }

  Widget _warning(bool hasLocalData, bool loading) {
    return _card(
      Column(
        children: [
          const Icon(Icons.sync_problem, color: Color(0xFF985400)),
          const SizedBox(height: 8),
          Text(
            hasLocalData
                ? 'Sinkronisasi gagal. Data yang tersimpan di perangkat tetap ditampilkan.'
                : 'Sinkronisasi gagal. Statistik belum dapat dimuat.',
            textAlign: TextAlign.center,
          ),
          TextButton.icon(
            onPressed: loading ? null : _reload,
            icon: const Icon(Icons.refresh),
            label: const Text('Coba Lagi'),
          ),
        ],
      ),
    );
  }

  Widget _statistics(int total, int count) {
    return _card(
      Column(
        children: [
          const CircleAvatar(
            backgroundColor: mint,
            foregroundColor: green,
            child: Icon(Icons.eco_outlined),
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              '$total Porsi',
              style: const TextStyle(
                fontSize: 36,
                fontWeight: FontWeight.bold,
                color: green,
              ),
            ),
          ),
          const Text('Makanan Terselamatkan', textAlign: TextAlign.center),
          const Divider(height: 28, color: AppColors.border),
          Text(
            '$count Pesanan Selesai',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: green,
              fontSize: 17,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _productRow(String name, int quantity) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: Text(name)),
        const SizedBox(width: 12),
        Text(
          '$quantity porsi',
          style: const TextStyle(color: green, fontWeight: FontWeight.w600),
        ),
      ],
    );
  }

  Widget _orderCard(List<CompletedSaleModel> items, Map<String, String> names) {
    final order = items.first;
    final time = order.completedAt.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return _card(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  order.orderId,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: mint,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Text(
                  'Selesai',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: green,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '${two(time.day)}/${two(time.month)}/${time.year} • ${two(time.hour)}:${two(time.minute)}',
            style: muted,
          ),
          const Divider(height: 20, color: AppColors.border),
          for (final item in items)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: _productRow(
                names[item.productId] ?? item.productId,
                item.quantity,
              ),
            ),
        ],
      ),
    );
  }
}
