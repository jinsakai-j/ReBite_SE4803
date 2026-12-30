import 'package:get/get.dart';

import '../data/dummy_products.dart';
import '../models/product.dart';
import '../services/product_service.dart';

class ProductController extends GetxController {
  final ProductService _productService = ProductService();

  final RxList<Product> products = <Product>[].obs;

  final RxString searchQuery = ''.obs;
  final RxString selectedCategory = 'Semua'.obs;

  final RxBool isLoading = false.obs;
  final RxString errorMessage = ''.obs;

  @override
  void onInit() {
    super.onInit();
    loadProducts();
  }

  Future<void> loadProducts() async {
    isLoading.value = true;
    errorMessage.value = '';

    try {
      final result = await _productService.getProducts();

      products.assignAll(result);
    } catch (e) {
      // Backend belum tersedia, gunakan dummy data.
      products.assignAll(dummyProducts);

      errorMessage.value =
          'Menggunakan data contoh karena server belum tersedia.';
    } finally {
      isLoading.value = false;
    }
  }

  void loadDummyProducts() {
    products.assignAll(dummyProducts);
    errorMessage.value = '';
  }

  void updateSearch(String value) {
    searchQuery.value = value;
  }

  void updateCategory(String category) {
    selectedCategory.value = category;
  }

  void resetFilter() {
    searchQuery.value = '';
    selectedCategory.value = 'Semua';
  }

  List<Product> get filteredProducts {
    return products.where((product) {
      final matchesSearch = product.name.toLowerCase().contains(
        searchQuery.value.toLowerCase(),
      );

      final matchesCategory =
          selectedCategory.value == 'Semua' ||
          product.category == selectedCategory.value;

      return matchesSearch && matchesCategory;
    }).toList();
  }

  Future<void> refreshProducts() async {
    await loadProducts();
  }
}
