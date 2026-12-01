import 'dart:convert';

class BackupSettings {
  final bool googleConnected;
  final String? googleEmail;
  final String? googleDisplayName;
  final bool autoBackupEnabled;
  final DateTime? lastBackupAt;
  final String? lastBackupSource;

  const BackupSettings({
    this.googleConnected = false,
    this.googleEmail,
    this.googleDisplayName,
    this.autoBackupEnabled = false,
    this.lastBackupAt,
    this.lastBackupSource,
  });

  BackupSettings copyWith({
    bool? googleConnected,
    String? googleEmail,
    String? googleDisplayName,
    bool clearGoogleAccount = false,
    bool? autoBackupEnabled,
    DateTime? lastBackupAt,
    String? lastBackupSource,
  }) {
    return BackupSettings(
      googleConnected: googleConnected ?? this.googleConnected,
      googleEmail:
          clearGoogleAccount ? null : (googleEmail ?? this.googleEmail),
      googleDisplayName: clearGoogleAccount
          ? null
          : (googleDisplayName ?? this.googleDisplayName),
      autoBackupEnabled: autoBackupEnabled ?? this.autoBackupEnabled,
      lastBackupAt: lastBackupAt ?? this.lastBackupAt,
      lastBackupSource: lastBackupSource ?? this.lastBackupSource,
    );
  }
}

class BackupPayload {
  static const int currentSchemaVersion = 1;
  static const int currentDbVersion = 5;

  /// Tables ordered parent-first for safe foreign-key insertion.
  static const List<String> tableOrder = [
    'CATEGORY',
    'EXPENSE',
    'BUDGET',
    'WORKOUT',
    'WORKOUT_LOG',
    'DIARY_ENTRY',
    'QUICK_NOTE',
    'REMINDER',
  ];

  final int schemaVersion;
  final int dbVersion;
  final DateTime exportedAt;
  final Map<String, List<Map<String, dynamic>>> tables;

  const BackupPayload({
    required this.schemaVersion,
    required this.dbVersion,
    required this.exportedAt,
    required this.tables,
  });

  int countFor(String table) => tables[table]?.length ?? 0;

  int get expenseCount => countFor('EXPENSE');
  int get budgetCount => countFor('BUDGET');
  int get workoutCount => countFor('WORKOUT');
  int get diaryCount => countFor('DIARY_ENTRY');
  int get noteCount => countFor('QUICK_NOTE');
  int get reminderCount => countFor('REMINDER');

  int get totalRecords =>
      tables.values.fold<int>(0, (sum, rows) => sum + rows.length);

  Map<String, dynamic> toJson() {
    return {
      'app': 'Track Mate',
      'schemaVersion': schemaVersion,
      'dbVersion': dbVersion,
      'exportedAt': exportedAt.toIso8601String(),
      'tables': tables,
    };
  }

  String toJsonString() => const JsonEncoder.withIndent('  ').convert(toJson());

  factory BackupPayload.fromJsonString(String raw) {
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Invalid backup file format.');
    }

    final schema = (decoded['schemaVersion'] as num?)?.toInt();
    if (schema == null || schema < 1 || schema > currentSchemaVersion) {
      throw const FormatException('Unsupported backup schema version.');
    }

    final dbVer = (decoded['dbVersion'] as num?)?.toInt() ?? currentDbVersion;
    final exportedRaw = decoded['exportedAt']?.toString() ?? '';
    final exportedAt = DateTime.tryParse(exportedRaw) ?? DateTime.now();

    final rawTables = decoded['tables'];
    if (rawTables is! Map) {
      throw const FormatException('Backup file is missing table data.');
    }

    final parsedTables = <String, List<Map<String, dynamic>>>{};
    for (final table in tableOrder) {
      final rows = rawTables[table];
      if (rows == null) {
        parsedTables[table] = [];
        continue;
      }
      if (rows is! List) {
        throw FormatException('Invalid rows for table $table.');
      }
      parsedTables[table] = rows
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
    }

    return BackupPayload(
      schemaVersion: schema,
      dbVersion: dbVer,
      exportedAt: exportedAt,
      tables: parsedTables,
    );
  }
}
