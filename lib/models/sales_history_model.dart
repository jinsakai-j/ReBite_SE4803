class SalesHistoryModel {
  final String productId;
  final String tenantId;
  final DateTime date;
  final int openingStock;
  final int producedQuantity;
  final int manualSales;
  final int transactionSales;
  final List<String> syncedOrderIds;

  SalesHistoryModel({
    required this.productId,
    required this.tenantId,
    required DateTime date,
    required this.openingStock,
    required this.producedQuantity,
    required this.manualSales,
    required this.transactionSales,
    this.syncedOrderIds = const [],
  }) : date = _localDate(date);

  // Jam yang berbeda pada hari yang sama tetap dihitung satu catatan.
  static DateTime _localDate(DateTime date) {
    final local = date.toLocal();
    return DateTime(local.year, local.month, local.day);
  }

  int get totalSales => manualSales + transactionSales;

  int get remainingStock => openingStock + producedQuantity - totalSales;

  SalesHistoryModel withTransactions(int quantity, List<String> orderIds) {
    return SalesHistoryModel(
      productId: productId,
      tenantId: tenantId,
      date: date,
      openingStock: openingStock,
      producedQuantity: producedQuantity,
      manualSales: manualSales,
      transactionSales: quantity,
      syncedOrderIds: orderIds,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'productId': productId,
      'tenantId': tenantId,
      'date': date.toIso8601String().split('T').first,
      'openingStock': openingStock,
      'producedQuantity': producedQuantity,
      'manualSales': manualSales,
      'transactionSales': transactionSales,
      if (syncedOrderIds.isNotEmpty) 'syncedOrderIds': syncedOrderIds,
    };
  }

  factory SalesHistoryModel.fromJson(Map<String, dynamic> json) {
    return SalesHistoryModel(
      productId: json['productId'],
      tenantId: json['tenantId'],
      date: DateTime.parse(json['date']),
      openingStock: json['openingStock'],
      producedQuantity: json['producedQuantity'],
      manualSales: json['manualSales'],
      transactionSales: json['transactionSales'],
      syncedOrderIds: List<String>.from(json['syncedOrderIds'] ?? []),
    );
  }
}
