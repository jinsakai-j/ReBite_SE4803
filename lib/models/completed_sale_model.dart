class CompletedSaleModel {
  final String orderId;
  final String productId;
  final String tenantId;
  final int quantity;
  final DateTime completedAt;

  CompletedSaleModel({
    required this.orderId,
    required this.productId,
    required this.tenantId,
    required this.quantity,
    required DateTime completedAt,
  }) : completedAt = completedAt.toLocal();

  Map<String, dynamic> toJson() {
    return {
      'orderId': orderId,
      'productId': productId,
      'tenantId': tenantId,
      'quantity': quantity,
      'completedAt': completedAt.toUtc().toIso8601String(),
    };
  }

  factory CompletedSaleModel.fromJson(Map<String, dynamic> json) {
    return CompletedSaleModel(
      orderId: json['orderId'],
      productId: json['productId'],
      tenantId: json['tenantId'],
      quantity: json['quantity'],
      completedAt: DateTime.parse(json['completedAt']),
    );
  }
}
