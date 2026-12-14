import 'package:track_mate/BACKUP/SERVICES/local_auto_backup_service.dart';
import 'package:track_mate/DATABASE.dart';
import 'package:track_mate/EXPENSE%20TRACKING/MODELS/expense_model.dart';
import 'package:track_mate/RECYCLE_BIN/MODELS/recycle_bin_model.dart';
import 'package:track_mate/RECYCLE_BIN/REPOSITORIES/recycle_bin_repository.dart';

class ExpenseRepository {
  addExpense(
    AMOUNT,
    DATE,
    CATEG_ID, [
    NOTE = '',
    String TITLE = '',
    int? ACCOUNT_ID,
  ]) async {
    final resp = await db.rawInsert(
      'INSERT INTO EXPENSE (AMOUNT,DATE,CATEG_ID,NOTE,TITLE,ACCOUNT_ID) VALUES (?,?,?,?,?,?)',
      [AMOUNT, DATE, CATEG_ID, NOTE, TITLE, ACCOUNT_ID],
    );
    print("Response After Inserting Expense : $resp");
    LocalAutoBackupService.instance.notifyDatabaseChanged();
  }

  fetchExpense() async {
    final resp = await db.rawQuery('''
      SELECT e.*, c.CATEG_NAME, COALESCE(a.NAME, '') AS ACCOUNT_NAME
      FROM EXPENSE e
      INNER JOIN CATEGORY c ON e.CATEG_ID = c.CATEG_ID
      LEFT JOIN ACCOUNTS a ON e.ACCOUNT_ID = a.ACCOUNT_ID
      ORDER BY e.EXPENSE_ID DESC
    ''');
    final List<ExpenseModel> data = [];
    for (var element in resp) {
      data.add(ExpenseModel.fromMap(element));
    }
    return data;
  }

  fetchExpenseByDate(date) async {
    final resp = await db.rawQuery(
      '''SELECT e.*, c.CATEG_NAME, COALESCE(a.NAME, '') AS ACCOUNT_NAME
         FROM EXPENSE e
         INNER JOIN CATEGORY c ON e.CATEG_ID = c.CATEG_ID
         LEFT JOIN ACCOUNTS a ON e.ACCOUNT_ID = a.ACCOUNT_ID
         WHERE e.DATE = ?
         ORDER BY e.EXPENSE_ID DESC''',
      [date],
    );

    final List<ExpenseModel> data = [];
    for (var element in resp) {
      data.add(ExpenseModel.fromMap(element));
    }
    return data;
  }



  deleteExpense(expenseId) async {
    final int? parsedId = int.tryParse(expenseId.toString());
    await db.transaction((txn) async {
      final rows = await txn.rawQuery(
        '''SELECT e.*, c.CATEG_NAME
           FROM EXPENSE e
           LEFT JOIN CATEGORY c ON e.CATEG_ID = c.CATEG_ID
           WHERE e.EXPENSE_ID = ?
           LIMIT 1''',
        [expenseId],
      );
      if (rows.isNotEmpty) {
        final row = rows.first;
        final rawTitle = (row['TITLE'] ?? '').toString().trim();
        final catName = (row['CATEG_NAME'] ?? 'Expense').toString();
        final amount = (row['AMOUNT'] as num?)?.toDouble() ?? 0.0;
        final date = (row['DATE'] ?? '').toString();
        await RecycleBinRepository.archiveRecord(
          executor: txn,
          type: RecycleBinItemType.expense,
          originalId: parsedId ?? 0,
          title: rawTitle.isNotEmpty ? rawTitle : catName,
          subtitle: '₹${amount.toStringAsFixed(2)} • $catName • $date',
          payload: Map<String, dynamic>.from(row),
        );
      }
      await txn.rawDelete(
        'DELETE FROM EXPENSE WHERE EXPENSE_ID = ?',
        [expenseId],
      );
    });
    LocalAutoBackupService.instance.notifyDatabaseChanged();
  }

  updateExpense(
    EXPENSE_ID,
    AMOUNT,
    DATE,
    CATEG_ID, [
    NOTE = '',
    String TITLE = '',
    int? ACCOUNT_ID,
  ]) async {
    final resp = await db.rawUpdate(
      'UPDATE EXPENSE SET AMOUNT = ?, DATE = ?, CATEG_ID = ?, NOTE = ?, TITLE = ?, ACCOUNT_ID = ? WHERE EXPENSE_ID = ?',
      [AMOUNT, DATE, CATEG_ID, NOTE, TITLE, ACCOUNT_ID, EXPENSE_ID],
    );
    print("Response After Updating Expense: $resp");
    LocalAutoBackupService.instance.notifyDatabaseChanged();
  }

  monthlyExpense(Month,Year) async {
    final resp = await db.rawQuery(
        'SELECT  SUM(AMOUNT)MONTH_EXPENSE FROM EXPENSE WHERE SUBSTR(DATE, 1, 3)=? AND SUBSTR(DATE, 8, 4) = ?',
        ["$Month","$Year"]);
    print("Response After fetching monthly Expense : $resp");
    return resp[0]['MONTH_EXPENSE'] ?? 0;
  }

  dayExpense(day) async {
    final resp = await db.rawQuery(
        'SELECT  SUM(AMOUNT)DAY_EXPENSE FROM EXPENSE WHERE DATE=?', [day]);
    print("Response After fetching Daily Expense : $resp");
    return resp[0]['DAY_EXPENSE'] ?? 0;
  }
}
