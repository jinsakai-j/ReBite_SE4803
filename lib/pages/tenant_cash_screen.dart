import 'package:flutter/material.dart';

import '../models/cash_transaction_model.dart';
import '../services/tenant_cash_service.dart';

class TenantCashScreen extends StatefulWidget {
  final String tenantId;

  const TenantCashScreen({super.key, required this.tenantId});

  @override
  State<TenantCashScreen> createState() => _TenantCashScreenState();
}

class _TenantCashScreenState extends State<TenantCashScreen> {
  final TenantCashService _service = TenantCashService.instance;

  final TextEditingController _descriptionController = TextEditingController();

  final TextEditingController _amountController = TextEditingController();

  String _category = 'Bahan baku';

  final List<String> _categories = [
    'Bahan baku',
    'Kemasan',
    'Operasional',
    'Lainnya',
  ];

  // Format nominal menjadi Rupiah
  String _formatRupiah(int amount) {
    final formatted = amount.toString().replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (match) => '.',
    );

    return 'Rp $formatted';
  }

  // Menampilkan dialog tambah pengeluaran
  Future<void> _showExpenseDialog() async {
    _descriptionController.clear();
    _amountController.clear();
    _category = 'Bahan baku';

    await showDialog(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text(
                'Tambah Pengeluaran',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Keterangan pengeluaran
                    TextField(
                      controller: _descriptionController,
                      decoration: const InputDecoration(
                        labelText: 'Keterangan',
                        hintText: 'Contoh: Membeli tepung',
                        border: OutlineInputBorder(),
                      ),
                    ),

                    const SizedBox(height: 12),

                    // Nominal pengeluaran
                    TextField(
                      controller: _amountController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Nominal',
                        prefixText: 'Rp ',
                        border: OutlineInputBorder(),
                      ),
                    ),

                    const SizedBox(height: 12),

                    // Kategori pengeluaran
                    DropdownButtonFormField<String>(
                      initialValue: _category,
                      decoration: const InputDecoration(
                        labelText: 'Kategori',
                        border: OutlineInputBorder(),
                      ),
                      items: _categories.map((category) {
                        return DropdownMenuItem<String>(
                          value: category,
                          child: Text(category),
                        );
                      }).toList(),
                      onChanged: (value) {
                        if (value != null) {
                          setDialogState(() {
                            _category = value;
                          });
                        }
                      },
                    ),
                  ],
                ),
              ),
              actions: [
                // Tombol batal
                TextButton(
                  onPressed: () {
                    Navigator.pop(dialogContext);
                  },
                  child: const Text('Batal'),
                ),

                // Tombol simpan
                ElevatedButton(
                  onPressed: () {
                    final description = _descriptionController.text.trim();

                    final amount = int.tryParse(_amountController.text.trim());

                    // Validasi input
                    if (description.isEmpty || amount == null || amount <= 0) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Isi keterangan dan nominal dengan benar.',
                          ),
                        ),
                      );
                      return;
                    }

                    try {
                      _service.addExpense(
                        tenantId: widget.tenantId,
                        category: _category,
                        description: description,
                        amount: amount,
                      );

                      Navigator.pop(dialogContext);

                      setState(() {});

                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Pengeluaran berhasil dicatat.'),
                          backgroundColor: Color(0xFF176B45),
                        ),
                      );
                    } catch (error) {
                      ScaffoldMessenger.of(context)
                          .showSnackBar(SnackBar(content: Text('$error')));
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF176B45),
                    foregroundColor: Colors.white,
                  ),
                  child: const Text('Simpan'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  // Kartu ringkasan keuangan
  Widget _summaryCard(String title, int amount, IconData icon, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFD9E3DC)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color, size: 24),

            const SizedBox(height: 10),

            Text(
              title,
              style: const TextStyle(color: Color(0xFF718076), fontSize: 12),
            ),

            const SizedBox(height: 5),

            FittedBox(
              child: Text(
                _formatRupiah(amount),
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: color,
                  fontSize: 16,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _descriptionController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Mengambil data keuangan tenant
    final income = _service.getTotalIncome(widget.tenantId);

    final expense = _service.getTotalExpense(widget.tenantId);

    final balance = _service.getBalance(widget.tenantId);

    final transactions = _service.getTransactions(widget.tenantId);

    return Scaffold(
      backgroundColor: const Color(0xFFF7FAF7),

      // APP BAR
      appBar: AppBar(
        title: const Text(
          'Catatan Kas Tenant',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: Color(0xFF242B26),
          ),
        ),
        centerTitle: true,
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF242B26),
        elevation: 0,
      ),

      // BODY
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Ringkasan Keuangan',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Color(0xFF242B26),
            ),
          ),

          const SizedBox(height: 12),

          // SALDO KAS
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: const Color(0xFF176B45),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Saldo Kas',
                  style: TextStyle(color: Colors.white70, fontSize: 14),
                ),

                const SizedBox(height: 8),

                Text(
                  _formatRupiah(balance),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),

          // TOTAL PEMASUKAN DAN PENGELUARAN
          Row(
            children: [
              _summaryCard(
                'Pemasukan',
                income,
                Icons.trending_up,
                Colors.green,
              ),

              const SizedBox(width: 10),

              _summaryCard(
                'Pengeluaran',
                expense,
                Icons.trending_down,
                Colors.red,
              ),
            ],
          ),

          const SizedBox(height: 24),

          // RIWAYAT KAS
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Riwayat Kas',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF242B26),
                ),
              ),

              ElevatedButton.icon(
                onPressed: _showExpenseDialog,
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Pengeluaran'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF176B45),
                  foregroundColor: Colors.white,
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          // KONDISI BELUM ADA TRANSAKSI
          if (transactions.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFD9E3DC)),
              ),
              child: const Column(
                children: [
                  Icon(
                    Icons.receipt_long_outlined,
                    size: 40,
                    color: Color(0xFF9AA69D),
                  ),

                  SizedBox(height: 8),

                  Text(
                    'Belum ada riwayat transaksi kas.',
                    style: TextStyle(color: Color(0xFF718076)),
                  ),
                ],
              ),
            )
          // DAFTAR RIWAYAT TRANSAKSI
          else
            ...transactions.map((transaction) {
              final isIncome = transaction.type == CashTransactionType.income;

              final date = transaction.createdAt;

              final formattedDate = '${date.day}/${date.month}/${date.year}';

              return Card(
                color: Colors.white,
                elevation: 0,
                margin: const EdgeInsets.only(bottom: 10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: const BorderSide(color: Color(0xFFD9E3DC)),
                ),
                child: ListTile(
                  contentPadding: const EdgeInsets.all(12),

                  leading: CircleAvatar(
                    backgroundColor: isIncome
                        ? Colors.green.shade50
                        : Colors.red.shade50,
                    child: Icon(
                      isIncome ? Icons.arrow_downward : Icons.arrow_upward,
                      color: isIncome ? Colors.green : Colors.red,
                    ),
                  ),

                  title: Text(
                    transaction.description,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF242B26),
                    ),
                  ),

                  subtitle: Text(
                    '${transaction.category} • $formattedDate',
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF718076),
                    ),
                  ),

                  trailing: Text(
                    '${isIncome ? '+' : '-'}'
                    '${_formatRupiah(transaction.amount)}',
                    style: TextStyle(
                      color: isIncome ? Colors.green : Colors.red,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}
