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

  final String tenantAddress;
  final double? tenantLatitude;
  final double? tenantLongitude;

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
    this.tenantAddress = '',
    this.tenantLatitude,
    this.tenantLongitude,
  });

  factory Product.fromJson(Map<String, dynamic> json) {
    final tenant = json['tenant'] is Map
        ? Map<String, dynamic>.from(json['tenant'])
        : <String, dynamic>{};

    return Product(
      id: _toInt(json['id']),
      name: json['name']?.toString() ?? '',
      image: json['image_path']?.toString() ?? json['image']?.toString() ?? '',
      originalPrice: _toInt(json['original_price'] ?? json['originalPrice']),
      discountPrice: _toInt(json['discount_price'] ?? json['discountPrice']),
      stock: _toInt(json['stock']),
      category: json['category']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      tenantName:
          tenant['name']?.toString() ?? json['tenantName']?.toString() ?? '',
      tenantAddress: tenant['address']?.toString() ?? '',
      tenantLatitude: _toDouble(tenant['latitude']),
      tenantLongitude: _toDouble(tenant['longitude']),
    );
  }

  static int _toInt(dynamic value) {
    if (value == null) return 0;
    if (value is num) return value.toInt();
    return int.tryParse(value.toString()) ?? 0;
  }

  static double? _toDouble(dynamic value) {
    if (value == null) return null;
    if (value is num) return value.toDouble();
    return double.tryParse(value.toString());
  }
}
