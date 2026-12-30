import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/product.dart';

class ProductService {
  static const String baseUrl = 'http://127.0.0.1:8000/api';

  Future<List<Product>> getProducts() async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/products'),
        headers: {'Accept': 'application/json'},
      );

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);

        final List<dynamic> data = decoded is List ? decoded : decoded['data'];

        return data.map((item) {
          return Product.fromJson(item);
        }).toList();
      }

      throw Exception('Gagal mengambil produk. Status: ${response.statusCode}');
    } catch (e) {
      throw Exception('Terjadi kesalahan saat mengambil produk: $e');
    }
  }
}
