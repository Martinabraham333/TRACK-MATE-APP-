const List<String> kIncomeCategories = [
  'Salary',
  'Freelance',
  'Business',
  'Gift',
  'Bonus',
  'Investment',
  'Rental',
  'Other',
];

class IncomeModel {
  final int id;
  final String title;
  final double amount;
  final String date; // MMM dd yyyy
  final String category;
  final String description;
  final int? accountId;
  final String accountName;
  final String createdAt;

  const IncomeModel({
    required this.id,
    required this.title,
    required this.amount,
    required this.date,
    required this.category,
    this.description = '',
    this.accountId,
    this.accountName = '',
    required this.createdAt,
  });

  factory IncomeModel.fromMap(Map<String, dynamic> map) {
    return IncomeModel(
      id: (map['INCOME_ID'] as num).toInt(),
      title: (map['TITLE'] ?? '').toString(),
      amount: (map['AMOUNT'] as num?)?.toDouble() ?? 0.0,
      date: (map['DATE'] ?? '').toString(),
      category: (map['CATEGORY'] ?? 'Other').toString(),
      description: (map['DESCRIPTION'] ?? '').toString(),
      accountId: (map['ACCOUNT_ID'] as num?)?.toInt(),
      accountName: (map['ACCOUNT_NAME'] ?? '').toString(),
      createdAt: (map['CREATED_AT'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toMap() => {
        'INCOME_ID': id,
        'TITLE': title,
        'AMOUNT': amount,
        'DATE': date,
        'CATEGORY': category,
        'DESCRIPTION': description,
        'ACCOUNT_ID': accountId,
        'CREATED_AT': createdAt,
      };
}
