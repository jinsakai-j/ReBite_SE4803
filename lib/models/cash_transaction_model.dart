enum CashTransactionType { income, expense }

class CashTransaction {
  final String id;
  final String tenantId;
  final CashTransactionType type;
  final String category;
  final String description;
  final int amount;
  final String? referenceId;
  final DateTime createdAt;

  const CashTransaction({
    required this.id,
    required this.tenantId,
    required this.type,
    required this.category,
    required this.description,
    required this.amount,
    this.referenceId,
    required this.createdAt,
  });
}
