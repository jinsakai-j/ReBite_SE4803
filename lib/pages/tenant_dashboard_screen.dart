import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';

import 'smart_features/smart_features_page.dart';
import '../models/product_model.dart';
import '../data/shared_product_catalog.dart';
import 'product_form_screen.dart';
import 'tenant_cash_screen.dart';

class TenantDashboardScreen extends StatefulWidget {
  const TenantDashboardScreen({super.key});

  @override
  State<TenantDashboardScreen> createState() => _TenantDashboardScreenState();
}

class _TenantDashboardScreenState extends State<TenantDashboardScreen> {
  List<Product> get products => SharedProductCatalog.tenantProducts;

  // Navigasi tambah dan edit produk
  void _navigateToForm({Product? product, int? index}) async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ProductFormScreen(product: product),
      ),
    );

    if (!mounted) return;

    if (result != null && result is Product) {
      setState(() {
        SharedProductCatalog.save(index ?? products.length, result);
      });
    }
  }

  // Hapus produk dengan konfirmasi
  void _deleteProduct(int index) {
    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Hapus Produk'),
          content: Text(
            'Apakah kamu yakin ingin menghapus '
            '"${products[index].name}"?',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext);
              },
              child: const Text('Batal'),
            ),
            ElevatedButton(
              onPressed: () {
                setState(() {
                  SharedProductCatalog.delete(index);
                });

                Navigator.pop(dialogContext);

                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Produk berhasil dihapus.')),
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.redAccent,
                foregroundColor: Colors.white,
              ),
              child: const Text('Hapus'),
            ),
          ],
        );
      },
    );
  }

  // Navigasi ke halaman Catatan Kas
  void _openCashScreen() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const TenantCashScreen(tenantId: 'tenant_001'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7FAF7),

      // APP BAR
      appBar: AppBar(
        title: const Text(
          'Tenant Dashboard',
          style: TextStyle(
            color: Color(0xFF242B26),
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
        backgroundColor: const Color(0xFFFFFFFF),
        elevation: 0,
        centerTitle: true,
        iconTheme: const IconThemeData(color: Color(0xFF242B26)),
        actions: [
          IconButton(
            tooltip: 'Smart Features',
            icon: const Icon(Icons.insights_outlined),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => const SmartFeaturesPage(),
                ),
              );
            },
          ),
        ],
      ),

      // BODY
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // GREETING
            const Text(
              'Halo, Selamat Datang! 👋',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Color(0xFF242B26),
              ),
            ),

            const SizedBox(height: 8),

            // LOKASI TENANT
            const Row(
              children: [
                Icon(Icons.location_on, color: Color(0xFF176B45), size: 18),
                SizedBox(width: 5),
                Text(
                  'Bojongsoang, Bandung',
                  style: TextStyle(color: Color(0xFF647067), fontSize: 13),
                ),
              ],
            ),

            const SizedBox(height: 22),

            // TOTAL PRODUK
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: const Color(0xFFFFFFFF),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFD9E3DC)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Total Produk',
                        style: TextStyle(
                          color: Color(0xFF718076),
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${products.length} Menu',
                        style: const TextStyle(
                          color: Color(0xFF242B26),
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),

                  ElevatedButton.icon(
                    onPressed: () => _navigateToForm(),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF176B45),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      elevation: 0,
                    ),
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Tambah'),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // CATATAN KAS TENANT
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFD9E3DC)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(
                        Icons.account_balance_wallet_outlined,
                        color: Color(0xFF176B45),
                        size: 23,
                      ),
                      SizedBox(width: 8),
                      Text(
                        'Catatan Kas Tenant',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF242B26),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 8),

                  const Text(
                    'Kelola pemasukan, pengeluaran, dan saldo '
                    'kas usaha tenant secara terstruktur.',
                    style: TextStyle(fontSize: 13, color: Color(0xFF718076)),
                  ),

                  const SizedBox(height: 14),

                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: _openCashScreen,
                      icon: const Icon(Icons.receipt_long_outlined),
                      label: const Text('Buka Catatan Kas'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF176B45),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                        elevation: 0,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // JUDUL DAFTAR PRODUK
            const Text(
              'Kelola Produk Tenant',
              style: TextStyle(
                color: Color(0xFF242B26),
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 12),

            // DAFTAR PRODUK
            if (products.isEmpty)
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
                      Icons.inventory_2_outlined,
                      size: 40,
                      color: Color(0xFF9AA69D),
                    ),
                    SizedBox(height: 8),
                    Text(
                      'Belum ada produk.',
                      style: TextStyle(color: Color(0xFF718076)),
                    ),
                  ],
                ),
              )
            else
              ListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: products.length,
                itemBuilder: (context, index) {
                  final product = products[index];

                  return Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFFFFF),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFD9E3DC)),
                    ),
                    child: Material(
                      color: Colors.transparent,
                      child: ListTile(
                        contentPadding: const EdgeInsets.all(12),

                        // GAMBAR PRODUK
                        leading: ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: product.imagePath.startsWith('data:image/')
                              ? Image.memory(
                                  base64Decode(
                                    product.imagePath.split(',').last,
                                  ),
                                  width: 55,
                                  height: 55,
                                  fit: BoxFit.cover,
                                )
                              : product.imagePath.startsWith('http')
                              ? Image.network(
                                  product.imagePath,
                                  width: 55,
                                  height: 55,
                                  fit: BoxFit.cover,
                                  errorBuilder: (context, error, stackTrace) {
                                    return Container(
                                      width: 55,
                                      height: 55,
                                      color: Colors.grey.shade200,
                                      child: const Icon(
                                        Icons.image,
                                        color: Colors.grey,
                                      ),
                                    );
                                  },
                                )
                              : product.imagePath.isNotEmpty && !kIsWeb
                              ? Image.file(
                                  File(product.imagePath),
                                  width: 55,
                                  height: 55,
                                  fit: BoxFit.cover,
                                  errorBuilder: (context, error, stackTrace) {
                                    return Container(
                                      width: 55,
                                      height: 55,
                                      color: Colors.grey.shade200,
                                      child: const Icon(
                                        Icons.image,
                                        color: Colors.grey,
                                      ),
                                    );
                                  },
                                )
                              : Container(
                                  width: 55,
                                  height: 55,
                                  color: Colors.grey.shade200,
                                  child: const Icon(
                                    Icons.image,
                                    color: Colors.grey,
                                  ),
                                ),
                        ),

                        // INFORMASI PRODUK
                        title: Text(
                          product.name,
                          style: const TextStyle(
                            color: Color(0xFF242B26),
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                          ),
                        ),

                        subtitle: Padding(
                          padding: const EdgeInsets.only(top: 4.0),
                          child: Text(
                            '${product.price}  •  '
                            'Stok: ${product.stock}',
                            style: const TextStyle(
                              color: Color(0xFF718076),
                              fontSize: 13,
                            ),
                          ),
                        ),

                        // TOMBOL EDIT DAN HAPUS
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: 'Edit Produk',
                              icon: const Icon(
                                Icons.edit_outlined,
                                color: Color(0xFF176B45),
                              ),
                              onPressed: () {
                                _navigateToForm(product: product, index: index);
                              },
                            ),

                            IconButton(
                              tooltip: 'Hapus Produk',
                              icon: const Icon(
                                Icons.delete_outline,
                                color: Colors.redAccent,
                              ),
                              onPressed: () {
                                _deleteProduct(index);
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}
