import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../controllers/surplus_controller.dart';
import '../../data/cart_session.dart';
import '../../data/dummy_products.dart';
import '../../models/product.dart';
import '../../theme/app_colors.dart';
import 'sales_history_page.dart';

class SurplusPredictionPage extends StatefulWidget {
  const SurplusPredictionPage({super.key});

  @override
  State<SurplusPredictionPage> createState() => _SurplusPredictionPageState();
}

class _SurplusPredictionPageState extends State<SurplusPredictionPage> {
  final controller = SurplusController();
  final production = TextEditingController();
  final showResult = false.obs;
  late Product product;
  late Future<void> loading;
  String? error;

  @override
  void initState() {
    super.initState();
    if (dummyProducts.isNotEmpty) _selectProduct(dummyProducts.first);
  }

  @override
  void dispose() {
    production.dispose();
    super.dispose();
  }

  void _selectProduct(Product item) {
    product = item;
    production.clear();
    error = null;
    showResult.value = false;
    _reload();
  }

  void _reload() {
    loading = controller.loadHistory(
      product,
      CartSession.itemFor(product).tenantId,
    );
  }

  Future<void> _manageHistory() async {
    FocusScope.of(context).unfocus();
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SalesHistoryPage(initialProduct: product),
      ),
    );
    if (mounted) setState(_reload);
  }

  void _calculate() {
    FocusScope.of(context).unfocus();
    final input = production.text;
    final quantity = int.tryParse(input);
    if (quantity == null || !RegExp(r'^\d+$').hasMatch(input)) {
      setState(() {
        error = input.isEmpty
            ? 'Rencana produksi wajib diisi.'
            : 'Masukkan bilangan bulat mulai dari 0.';
      });
      return;
    }
    controller.setPlannedProduction(quantity);
    showResult.value = true;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        title: const Text(
          'Prediksi Surplus',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Perkirakan permintaan dan jumlah porsi yang mungkin tersisa berdasarkan riwayat penjualan harian.',
              ),
              const SizedBox(height: 16),
              if (dummyProducts.isEmpty)
                const Text('Belum ada produk di katalog.')
              else
                FutureBuilder<void>(future: loading, builder: _content),
            ],
          ),
        ),
      ),
    );
  }

  Widget _content(BuildContext context, AsyncSnapshot<void> snapshot) {
    final busy = snapshot.connectionState != ConnectionState.done;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DropdownButtonFormField<Product>(
          initialValue: product,
          isExpanded: true,
          decoration: const InputDecoration(
            labelText: 'Pilih produk',
            filled: true,
            fillColor: AppColors.card,
            border: OutlineInputBorder(),
          ),
          items: [
            for (final item in dummyProducts)
              DropdownMenuItem(
                value: item,
                child: Text(item.name, overflow: TextOverflow.ellipsis),
              ),
          ],
          onChanged: busy
              ? null
              : (item) {
                  if (item != null && item != product) {
                    setState(() => _selectProduct(item));
                  }
                },
        ),
        const SizedBox(height: 16),
        TextFormField(
          controller: production,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            labelText: 'Rencana produksi',
            suffixText: 'porsi',
            filled: true,
            fillColor: AppColors.card,
            border: const OutlineInputBorder(),
            errorText: error,
            errorMaxLines: 3,
          ),
          onChanged: (_) {
            showResult.value = false;
            if (error != null) setState(() => error = null);
          },
        ),
        const SizedBox(height: 12),
        if (busy) const LinearProgressIndicator() else Obx(_prediction),
      ],
    );
  }

  String get average =>
      controller.averageSales.value.toStringAsFixed(2).replaceAll('.', ',');

  Widget _prediction() {
    final days = controller.historyCount;
    final ready = controller.hasEnoughHistory.value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (controller.hasIncompleteSales)
          Card(
            margin: const EdgeInsets.only(bottom: 12),
            color: Colors.orange.shade50,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    controller.syncFailed.value
                        ? 'Sinkronisasi gagal. Hasil prediksi mungkin belum mencakup transaksi terbaru.'
                        : 'Sebagian transaksi belum masuk ke riwayat penjualan. Hasil prediksi mungkin belum mencakup seluruh penjualan.',
                    style: TextStyle(color: Colors.orange.shade900),
                  ),
                  if (controller.syncFailed.value)
                    TextButton(
                      onPressed: () => setState(_reload),
                      child: const Text('Coba Lagi'),
                    ),
                ],
              ),
            ),
          ),
        ElevatedButton(
          onPressed: ready ? _calculate : null,
          child: const Text('Hitung Prediksi'),
        ),
        _card('Ringkasan Riwayat', [
          _row('Jumlah histori', '$days hari'),
          _row('Total penjualan', '${controller.totalSales.value} porsi'),
          _row('Rata-rata penjualan', days == 0 ? '–' : '$average porsi/hari'),
          if (!ready) ...[
            const Divider(height: 24),
            Text(
              days == 0
                  ? 'Belum ada riwayat penjualan untuk produk ini. Dibutuhkan minimal 3 hari riwayat penjualan untuk membuat prediksi.'
                  : 'Riwayat penjualan belum mencukupi. Dibutuhkan minimal 3 hari riwayat penjualan untuk membuat prediksi. Saat ini tersedia $days hari.',
            ),
          ],
          TextButton(
            onPressed: _manageHistory,
            child: const Text(
              'Kelola Riwayat Penjualan',
              textAlign: TextAlign.center,
            ),
          ),
        ]),
        if (ready && showResult.value) ...[_result(), _details()],
      ],
    );
  }

  Widget _result() {
    final plan = controller.plannedProduction;
    final demand = controller.estimatedDemand.value;
    final surplus = controller.potentialSurplus.value;
    final suggestion = controller.recommendedProduction.value;
    String message;
    if (surplus > 0) {
      message =
          'Dari $plan porsi yang direncanakan, sekitar $demand porsi diperkirakan terjual dan $surplus porsi berpotensi tersisa. Produksi sekitar $suggestion porsi untuk mengurangi risiko makanan tersisa.';
    } else if (plan < demand) {
      message =
          'Rencana $plan porsi masih di bawah estimasi permintaan $demand porsi. Pertimbangkan menambah produksi hingga $suggestion porsi agar permintaan terpenuhi.';
    } else {
      message =
          'Rencana $plan porsi sesuai dengan estimasi permintaan. Pertahankan produksi sekitar $suggestion porsi. Tidak ada surplus yang diperkirakan.';
    }
    return _card('Hasil Prediksi', [
      _row('Estimasi permintaan', '$demand porsi'),
      Container(
        margin: const EdgeInsets.symmetric(vertical: 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: surplus > 0 ? Colors.orange.shade50 : Colors.green.shade50,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          'Potensi surplus: $surplus porsi',
          style: TextStyle(
            color: surplus > 0 ? Colors.orange.shade900 : AppColors.primary,
            fontWeight: FontWeight.bold,
            fontSize: 16,
          ),
        ),
      ),
      _row('Saran produksi berikutnya', '$suggestion porsi'),
      const Divider(height: 24),
      Text(message),
    ]);
  }

  Widget _details() {
    final plan = controller.plannedProduction;
    final demand = controller.estimatedDemand.value;
    final total = controller.totalSales.value;
    final records = controller.historyRecords.reversed;
    final sum = records.map((item) => item.totalSales).join(' + ');
    return Card(
      margin: const EdgeInsets.only(top: 12),
      child: ExpansionTile(
        title: const Text('Rincian Perhitungan'),
        expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        children: [
          for (final item in records)
            _row(
              '${item.date.day}/${item.date.month}/${item.date.year}',
              '${item.totalSales} porsi',
            ),
          const Divider(),
          Text('Total penjualan = $sum = $total porsi'),
          Text(
            'Rata-rata = $total / ${controller.historyCount} = $average porsi/hari',
          ),
          const SizedBox(height: 8),
          const Text(
            'Estimasi permintaan memakai rata-rata asli yang dibulatkan ke atas ke porsi utuh.',
          ),
          Text('Estimasi permintaan = $demand porsi'),
          const SizedBox(height: 8),
          const Text(
            'Surplus adalah rencana produksi dikurangi estimasi permintaan. Jika selisihnya negatif, surplus dihitung 0.',
          ),
          Text(
            plan < demand
                ? 'Prediksi surplus = maks(0, $plan - $demand) = ${controller.potentialSurplus.value} porsi'
                : 'Prediksi surplus = $plan - $demand = ${controller.potentialSurplus.value} porsi',
          ),
        ],
      ),
    );
  }

  Widget _card(String title, List<Widget> children) {
    return Card(
      margin: const EdgeInsets.only(top: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              title,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: 8),
            ...children,
          ],
        ),
      ),
    );
  }

  Widget _row(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(child: Text(label)),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              value,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}
