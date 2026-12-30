class Product {
  final int id;
  final String name;
  final String image;
  final int originalPrice;
  final int discountPrice;
  final int stock;
  final String category;
  final String description;
  final String tenantName;

  Product({
    required this.id,
    required this.name,
    required this.image,
    required this.originalPrice,
    required this.discountPrice,
    required this.stock,
    required this.category,
    required this.description,
    required this.tenantName,
  });

  factory Product.fromJson(Map<String, dynamic> json) {
    return Product(
      id: int.tryParse(json['id'].toString()) ?? 0,
      name: json['name']?.toString() ?? '',
      image: json['image']?.toString() ?? '',
      originalPrice: int.tryParse(json['originalPrice'].toString()) ?? 0,
      discountPrice: int.tryParse(json['discountPrice'].toString()) ?? 0,
      stock: int.tryParse(json['stock'].toString()) ?? 0,
      category: json['category']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      tenantName: json['tenantName']?.toString() ?? '',
    );
  }
}
