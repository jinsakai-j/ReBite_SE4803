import 'package:get/get.dart';

import '../data/dummy_products.dart';
import '../models/product.dart';

class ProductController extends GetxController {
  final RxList<Product> products = <Product>[].obs;

  final RxString searchQuery = ''.obs;
  final RxString selectedCategory = 'Semua'.obs;

  final RxBool isLoading = false.obs;
  final RxString errorMessage = ''.obs;

  @override
  void onInit() {
    super.onInit();
    loadDummyProducts();
  }

  void loadDummyProducts() {
    isLoading.value = true;
    errorMessage.value = '';

    try {
      products.assignAll(dummyProducts);
    } catch (e) {
      errorMessage.value = 'Gagal memuat produk.';
    } finally {
      isLoading.value = false;
    }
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

  void refreshProducts() {
    loadDummyProducts();
  }
}
