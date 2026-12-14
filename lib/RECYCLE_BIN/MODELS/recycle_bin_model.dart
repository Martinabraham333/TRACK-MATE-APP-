enum RecycleBinItemType {
  expense,
  income,
  note,
  reminder;

  String get dbValue => name;

  String get label {
    switch (this) {
      case RecycleBinItemType.expense:
        return 'Expense';
      case RecycleBinItemType.income:
        return 'Income';
      case RecycleBinItemType.note:
        return 'Note';
      case RecycleBinItemType.reminder:
        return 'Reminder';
    }
  }

  static RecycleBinItemType fromDb(String raw) {
    return RecycleBinItemType.values.firstWhere(
      (e) => e.name == raw.trim().toLowerCase(),
      orElse: () => RecycleBinItemType.note,
    );
  }
}

class RecycleBinItem {
  final int binId;
  final RecycleBinItemType type;
  final int originalId;
  final String title;
  final String subtitle;
  final String payloadJson;
  final String deletedAt;

  const RecycleBinItem({
    required this.binId,
    required this.type,
    required this.originalId,
    required this.title,
    required this.subtitle,
    required this.payloadJson,
    required this.deletedAt,
  });

  factory RecycleBinItem.fromMap(Map<String, dynamic> map) {
    return RecycleBinItem(
      binId: (map['BIN_ID'] as num).toInt(),
      type: RecycleBinItemType.fromDb((map['ITEM_TYPE'] ?? '').toString()),
      originalId: (map['ORIGINAL_ID'] as num?)?.toInt() ?? 0,
      title: (map['TITLE'] ?? '').toString(),
      subtitle: (map['SUBTITLE'] ?? '').toString(),
      payloadJson: (map['PAYLOAD_JSON'] ?? '{}').toString(),
      deletedAt: (map['DELETED_AT'] ?? '').toString(),
    );
  }
}
