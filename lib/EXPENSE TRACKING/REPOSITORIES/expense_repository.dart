import 'package:track_mate/BACKUP/SERVICES/local_auto_backup_service.dart';
import 'package:track_mate/DATABASE.dart';
import 'package:track_mate/EXPENSE%20TRACKING/MODELS/expense_model.dart';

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
    print("expenseId $expenseId");
    final resp = await db.rawDelete(
      'DELETE FROM EXPENSE WHERE EXPENSE_ID = ?',
      [expenseId],
    );
    print("Response After Deleting Expense: $resp");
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
