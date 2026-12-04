const List<String> kAccountTypes = [
  'Cash',
  'Savings Account',
  'Current Account',
  'Bank Account',
  'Wallet',
  'Custom Account',
];

class AccountModel {
  final int id;
  final String name;
  final String type;
  final double openingBalance;
  final double totalIncome;
  final double totalExpense;
  final int transactionCount;
  final String createdAt;
  final String updatedAt;

  const AccountModel({
    required this.id,
    required this.name,
    required this.type,
    required this.openingBalance,
    this.totalIncome = 0.0,
    this.totalExpense = 0.0,
    this.transactionCount = 0,
    this.createdAt = '',
    this.updatedAt = '',
  });

  double get currentBalance => openingBalance + totalIncome - totalExpense;

  factory AccountModel.fromMap(
    Map<String, dynamic> map, {
    double totalIncome = 0.0,
    double totalExpense = 0.0,
    int transactionCount = 0,
  }) {
    return AccountModel(
      id: (map['ACCOUNT_ID'] as num).toInt(),
      name: (map['NAME'] ?? '').toString(),
      type: (map['TYPE'] ?? 'Cash').toString(),
      openingBalance: (map['OPENING_BALANCE'] as num?)?.toDouble() ?? 0.0,
      totalIncome: totalIncome,
      totalExpense: totalExpense,
      transactionCount: transactionCount,
      createdAt: (map['CREATED_AT'] ?? '').toString(),
      updatedAt: (map['UPDATED_AT'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toMap() => {
        'ACCOUNT_ID': id,
        'NAME': name,
        'TYPE': type,
        'OPENING_BALANCE': openingBalance,
        'CREATED_AT': createdAt,
        'UPDATED_AT': updatedAt,
      };
}
