import 'package:track_mate/BACKUP/SERVICES/local_auto_backup_service.dart';
import 'package:track_mate/DATABASE.dart';
import 'package:track_mate/EXPENSE%20TRACKING/MODELS/income_model.dart';
import 'package:track_mate/RECYCLE_BIN/MODELS/recycle_bin_model.dart';
import 'package:track_mate/RECYCLE_BIN/REPOSITORIES/recycle_bin_repository.dart';

class IncomeRepository {
  Future<int> addIncome({
    required String title,
    required double amount,
    required String date,
    String category = 'Other',
    String description = '',
    int? accountId,
  }) async {
    final trimmedTitle = title.trim();
    if (trimmedTitle.isEmpty) {
      throw ArgumentError('Income title cannot be empty.');
    }
    if (!amount.isFinite || amount <= 0) {
      throw ArgumentError('Income amount must be greater than zero.');
    }
    final id = await db.insert('INCOME', {
      'TITLE': trimmedTitle,
      'AMOUNT': amount,
      'DATE': date.trim(),
      'CATEGORY': category.trim().isEmpty ? 'Other' : category.trim(),
      'DESCRIPTION': description.trim(),
      'ACCOUNT_ID': accountId,
      'CREATED_AT': DateTime.now().toIso8601String(),
    });
    LocalAutoBackupService.instance.notifyDatabaseChanged();
    return id;
  }

  Future<void> updateIncome({
    required int id,
    required String title,
    required double amount,
    required String date,
    String category = 'Other',
    String description = '',
    int? accountId,
  }) async {
    final trimmedTitle = title.trim();
    if (trimmedTitle.isEmpty) {
      throw ArgumentError('Income title cannot be empty.');
    }
    if (!amount.isFinite || amount <= 0) {
      throw ArgumentError('Income amount must be greater than zero.');
    }
    await db.update(
      'INCOME',
      {
        'TITLE': trimmedTitle,
        'AMOUNT': amount,
        'DATE': date.trim(),
        'CATEGORY': category.trim().isEmpty ? 'Other' : category.trim(),
        'DESCRIPTION': description.trim(),
        'ACCOUNT_ID': accountId,
      },
      where: 'INCOME_ID = ?',
      whereArgs: [id],
    );
    LocalAutoBackupService.instance.notifyDatabaseChanged();
  }

  Future<void> deleteIncome(int id) async {
    await db.transaction((txn) async {
      final rows = await txn.query(
        'INCOME',
        where: 'INCOME_ID = ?',
        whereArgs: [id],
        limit: 1,
      );
      if (rows.isNotEmpty) {
        final row = rows.first;
        final amount = (row['AMOUNT'] as num?)?.toDouble() ?? 0.0;
        final category = (row['CATEGORY'] ?? 'Other').toString();
        final date = (row['DATE'] ?? '').toString();
        await RecycleBinRepository.archiveRecord(
          executor: txn,
          type: RecycleBinItemType.income,
          originalId: id,
          title: (row['TITLE'] ?? 'Income').toString(),
          subtitle: '+₹${amount.toStringAsFixed(2)} • $category • $date',
          payload: Map<String, dynamic>.from(row),
        );
      }
      await txn.delete('INCOME', where: 'INCOME_ID = ?', whereArgs: [id]);
    });
    LocalAutoBackupService.instance.notifyDatabaseChanged();
  }

  Future<List<IncomeModel>> fetchAllIncome() async {
    final rows = await db.rawQuery('''
      SELECT i.*, COALESCE(a.NAME, '') AS ACCOUNT_NAME
      FROM INCOME i
      LEFT JOIN ACCOUNTS a ON i.ACCOUNT_ID = a.ACCOUNT_ID
      ORDER BY i.INCOME_ID DESC
    ''');
    return rows.map(IncomeModel.fromMap).toList();
  }

  Future<double> monthlyIncome(String month, String year) async {
    final rows = await db.rawQuery(
      'SELECT COALESCE(SUM(AMOUNT), 0) AS MONTH_INCOME FROM INCOME WHERE SUBSTR(DATE, 1, 3) = ? AND SUBSTR(DATE, 8, 4) = ?',
      [month, year],
    );
    return (rows.first['MONTH_INCOME'] as num?)?.toDouble() ?? 0.0;
  }
}
