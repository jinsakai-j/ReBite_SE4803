import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:get/get.dart';

import '../../controllers/surplus_controller.dart';
import '../../data/cart_session.dart';
import '../../data/dummy_products.dart';
import '../../models/product.dart';
import '../../models/sales_history_model.dart';
import '../../services/sales_history_service.dart';
import '../../theme/app_colors.dart';

// Bahasa kalender hanya berlaku pada halaman riwayat dan dialog tanggal.
Widget _indonesian(BuildContext context, Widget child) {
  return Localizations.override(
    context: context,
    locale: const Locale('id'),
    delegates: GlobalMaterialLocalizations.delegates,
    child: child,
  );
}

class SalesHistoryPage extends StatefulWidget {
  const SalesHistoryPage({super.key, this.initialProduct});

  final Product? initialProduct;

  @override
  State<SalesHistoryPage> createState() => _SalesHistoryPageState();
}

class _SalesHistoryPageState extends State<SalesHistoryPage> {
  final controller = SurplusController();
  late Product product;
  late Future<void> loading;

  @override
  void initState() {
    super.initState();
    if (dummyProducts.isNotEmpty) {
      _selectProduct(widget.initialProduct ?? dummyProducts.first);
    }
  }

  void _selectProduct(Product selected) {
    product = selected;
    loading = controller.loadHistory(
      product,
      CartSession.itemFor(product).tenantId,
    );
  }

  Future<void> _openForm({
    SalesHistoryModel? record,
    DateTime? lockedDate,
  }) async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (context) => _indonesian(
          context,
          _HistoryForm(
            controller: controller,
            product: product,
            record: record,
            lockedDate: lockedDate,
          ),
        ),
      ),
    );
    if (!mounted || saved != true) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Riwayat penjualan berhasil disimpan.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return _indonesian(
      context,
      Scaffold(
        appBar: AppBar(
          backgroundColor: AppColors.background,
          title: const Text(
            'Riwayat Penjualan',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
          ),
        ),
        body: dummyProducts.isEmpty
            ? const Center(child: Text('Belum ada produk di katalog.'))
            : SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: FutureBuilder<void>(
                    future: loading,
                    builder: _content,
                  ),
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
                  if (item != null) setState(() => _selectProduct(item));
                },
        ),
        const SizedBox(height: 12),
        if (busy)
          const LinearProgressIndicator()
        else ...[
          ElevatedButton.icon(
            onPressed: () => _openForm(),
            icon: const Icon(Icons.add),
            label: const Text('Tambah Riwayat'),
          ),
          const SizedBox(height: 12),
          Expanded(child: Obx(_historyList)),
        ],
      ],
    );
  }

  Widget _historyList() {
    final records = controller.historyRecords.toList();
    final pending = controller.pendingSales.toList();
    final failed = controller.syncFailed.value;
    if (records.isEmpty && pending.isEmpty && !failed) {
      return const Center(
        child: Text(
          'Belum ada riwayat penjualan untuk produk ini.',
          textAlign: TextAlign.center,
        ),
      );
    }
    return ListView.builder(
      key: ValueKey(product.id),
      itemCount: records.length + pending.length + (failed ? 1 : 0),
      itemBuilder: (context, index) {
        if (failed) {
          if (index == 0) {
            return _notice(
              'Sinkronisasi gagal',
              'Riwayat penjualan mungkin belum mencakup transaksi terbaru.',
              action: 'Coba Lagi',
              onPressed: () => setState(() => _selectProduct(product)),
            );
          }
          index--;
        }
        if (index < pending.length) {
          return _pendingCard(context, pending[index], records);
        }
        return _card(context, records[index - pending.length]);
      },
    );
  }

  Widget _pendingCard(
    BuildContext context,
    PendingSale sale,
    List<SalesHistoryModel> records,
  ) {
    final date = MaterialLocalizations.of(context).formatFullDate(sale.date);
    switch (sale.reason) {
      case HistoryIssue.missingHistory:
        return _notice(
          'Riwayat Perlu Dilengkapi',
          'Terdapat ${sale.quantity} porsi penjualan dari transaksi selesai pada $date. '
              'Lengkapi stok awal dan jumlah produksi untuk mencatat penjualan tersebut.',
          action: 'Lengkapi Riwayat',
          onPressed: () => _openForm(lockedDate: sale.date),
        );
      case HistoryIssue.insufficientStock:
        final record = records.firstWhere((item) => item.date == sale.date);
        final total = record.transactionSales + sale.quantity;
        return _notice(
          'Stok Belum Mencukupi',
          'Penjualan dari transaksi pada $date mencapai $total porsi. '
              'Stok awal dan produksi yang tercatat belum mencukupi total penjualan. '
              'Masih ada ${sale.quantity} porsi yang belum tercatat.',
          action: 'Perbaiki Riwayat',
          onPressed: () => _openForm(record: record),
        );
      case HistoryIssue.reconciliation:
        return _notice(
          'Transaksi Lama Perlu Diperiksa',
          'Data transaksi lama pada $date belum dapat dicocokkan dengan pesanan selesai.',
        );
    }
  }

  Widget _notice(
    String title,
    String message, {
    String? action,
    VoidCallback? onPressed,
  }) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      color: Colors.orange.shade50,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: TextStyle(
                color: Colors.orange.shade900,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 6),
            Text(message),
            if (action != null)
              TextButton(onPressed: onPressed, child: Text(action)),
          ],
        ),
      ),
    );
  }

  Widget _card(BuildContext context, SalesHistoryModel item) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    MaterialLocalizations.of(context)
                        .formatShortDate(item.date),
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: AppColors.primary,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Edit riwayat',
                  onPressed: () => _openForm(record: item),
                  icon: const Icon(
                    Icons.edit_outlined,
                    color: AppColors.primary,
                  ),
                ),
              ],
            ),
            _row('Stok awal', item.openingStock),
            _row('Jumlah produksi', item.producedQuantity),
            _row('Penjualan manual', item.manualSales),
            _row('Penjualan dari transaksi', item.transactionSales),
            const Divider(),
            _row('Total penjualan', item.totalSales),
            _row('Sisa stok', item.remainingStock),
          ],
        ),
      ),
    );
  }

  Widget _row(String label, int value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(child: Text(label)),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              '$value porsi',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

class _HistoryForm extends StatefulWidget {
  const _HistoryForm({
    required this.controller,
    required this.product,
    this.record,
    this.lockedDate,
  });

  final SurplusController controller;
  final Product product;
  final SalesHistoryModel? record;
  final DateTime? lockedDate;

  @override
  State<_HistoryForm> createState() => _HistoryFormState();
}

class _HistoryFormState extends State<_HistoryForm> {
  final formKey = GlobalKey<FormState>();
  late DateTime date =
      widget.record?.date ??
      widget.lockedDate ??
      DateUtils.dateOnly(DateTime.now());
  int stock = 0;
  int production = 0;
  int manual = 0;
  bool saving = false;
  String? error;

  int get transactions {
    final saved = widget.record?.transactionSales ?? 0;
    for (final sale in widget.controller.pendingSales) {
      if (sale.date == date && sale.reason != HistoryIssue.reconciliation) {
        return saved + sale.quantity;
      }
    }
    return saved;
  }

  Future<void> _pickDate() async {
    FocusScope.of(context).unfocus();
    final picked = await showDatePicker(
      context: context,
      initialDate: date,
      firstDate: DateTime(1),
      lastDate: DateTime.now(),
      builder: (context, child) => _indonesian(context, child!),
    );
    if (picked != null && mounted) {
      setState(() {
        date = picked;
        error = null;
      });
    }
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    if (!formKey.currentState!.validate()) return;
    formKey.currentState!.save();

    // Catatan yang sudah ada harus diedit agar angka transaksi tetap utuh.
    if (widget.record == null &&
        widget.controller.historyRecords.any((item) => item.date == date)) {
      setState(
        () => error = 'Tanggal ini sudah tercatat. Pilih tanggal lain atau edit catatan yang ada.',
      );
      return;
    }

    setState(() {
      saving = true;
      error = null;
    });
    try {
      await widget.controller.saveHistory(
        product: widget.product,
        tenantId: CartSession.itemFor(widget.product).tenantId,
        date: date,
        openingStock: stock,
        producedQuantity: production,
        manualSales: manual,
        transactionSales: transactions,
      );
      if (mounted) Navigator.pop(context, true);
    } on ArgumentError catch (e) {
      if (mounted) setState(() => error = e.message.toString());
    } catch (_) {
      if (mounted) {
        setState(() => error = 'Riwayat gagal disimpan. Silakan coba lagi.');
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Widget _numberField(String label, int? initial, ValueChanged<int> onSaved) {
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: TextFormField(
        initialValue: initial?.toString(),
        enabled: !saving,
        keyboardType: TextInputType.number,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
          errorMaxLines: 2,
        ),
        validator: (text) {
          if (text == null || text.isEmpty) return '$label wajib diisi.';
          if (!RegExp(r'^\d+$').hasMatch(text) || int.tryParse(text) == null) {
            return 'Masukkan bilangan bulat mulai dari 0.';
          }
          return null;
        },
        onSaved: (text) => onSaved(int.parse(text!)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.record;
    final canPickDate = item == null && widget.lockedDate == null;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.background,
        title: Text(item == null ? 'Tambah Riwayat' : 'Edit Riwayat'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Form(
                key: formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      widget.product.name,
                      style: const TextStyle(
                        color: AppColors.primary,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Tanggal'),
                      subtitle: Text(
                        MaterialLocalizations.of(context).formatFullDate(date),
                      ),
                      trailing: Icon(
                        canPickDate
                            ? Icons.calendar_month_outlined
                            : Icons.lock_outline,
                      ),
                      onTap: canPickDate && !saving ? _pickDate : null,
                    ),
                    _numberField(
                      'Stok awal',
                      item?.openingStock,
                      (value) => stock = value,
                    ),
                    _numberField(
                      'Jumlah produksi',
                      item?.producedQuantity,
                      (value) => production = value,
                    ),
                    _numberField(
                      'Penjualan manual',
                      item?.manualSales,
                      (value) => manual = value,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Masukkan penjualan di luar aplikasi ReBite.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 12),
                    Text('Penjualan dari transaksi: $transactions porsi'),
                    if (error != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Text(
                          error!,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: saving ? null : _save,
                      child: Text(saving ? 'Menyimpan...' : 'Simpan'),
                    ),
                    TextButton(
                      onPressed: saving ? null : () => Navigator.pop(context),
                      child: const Text('Batal'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
