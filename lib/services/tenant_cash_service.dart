import '../models/cash_transaction_model.dart';

class TenantCashService {
  TenantCashService._();

  static final TenantCashService instance = TenantCashService._();

  final List<CashTransaction> _transactions = [];

  List<CashTransaction> getTransactions(String tenantId) {
    return _transactions.where((item) => item.tenantId == tenantId).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  int getTotalIncome(String tenantId) {
    return _transactions
        .where(
          (item) =>
              item.tenantId == tenantId &&
              item.type == CashTransactionType.income,
        )
        .fold(0, (total, item) => total + item.amount);
  }

  int getTotalExpense(String tenantId) {
    return _transactions
        .where(
          (item) =>
              item.tenantId == tenantId &&
              item.type == CashTransactionType.expense,
        )
        .fold(0, (total, item) => total + item.amount);
  }

  int getBalance(String tenantId) {
    return getTotalIncome(tenantId) - getTotalExpense(tenantId);
  }

  void addExpense({
    required String tenantId,
    required String category,
    required String description,
    required int amount,
  }) {
    if (tenantId.trim().isEmpty) {
      throw ArgumentError('ID tenant tidak boleh kosong.');
    }

    if (description.trim().isEmpty) {
      throw ArgumentError('Keterangan wajib diisi.');
    }

    if (amount <= 0) {
      throw ArgumentError('Nominal harus lebih dari nol.');
    }

    _transactions.add(
      CashTransaction(
        id: 'EXP-${DateTime.now().microsecondsSinceEpoch}',
        tenantId: tenantId,
        type: CashTransactionType.expense,
        category: category,
        description: description.trim(),
        amount: amount,
        createdAt: DateTime.now(),
      ),
    );
  }

  void recordCompletedOrder({
    required String tenantId,
    required String orderId,
    required int amount,
  }) {
    if (tenantId.trim().isEmpty || orderId.trim().isEmpty) {
      throw ArgumentError('Identitas transaksi tidak valid.');
    }

    if (amount <= 0) {
      throw ArgumentError('Nominal pemasukan tidak valid.');
    }

    // Cegah satu order dicatat lebih dari satu kali.
    final alreadyRecorded = _transactions.any(
      (item) =>
          item.type == CashTransactionType.income &&
          item.referenceId == orderId,
    );

    if (alreadyRecorded) return;

    _transactions.add(
      CashTransaction(
        id: 'INC-${DateTime.now().microsecondsSinceEpoch}',
        tenantId: tenantId,
        type: CashTransactionType.income,
        category: 'Penjualan',
        description: 'Penjualan pesanan $orderId',
        amount: amount,
        referenceId: orderId,
        createdAt: DateTime.now(),
      ),
    );
  }
}
