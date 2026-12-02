import 'package:intl/intl.dart';
import 'package:track_mate/BACKUP/SERVICES/local_auto_backup_service.dart';
import 'package:track_mate/DATABASE.dart';
import 'package:track_mate/EXPENSE%20TRACKING/MODELS/budget_model.dart';

class BudgetRepository {
  Future<bool> hasBudgetForCategory(dynamic categoryId,
      {dynamic excludeBudgetId}) async {
    final rows = excludeBudgetId == null
        ? await db.rawQuery(
            'SELECT BUDGET_ID FROM BUDGET WHERE CATEG_ID = ?',
            [categoryId],
          )
        : await db.rawQuery(
            'SELECT BUDGET_ID FROM BUDGET WHERE CATEG_ID = ? AND BUDGET_ID != ?',
            [categoryId, excludeBudgetId],
          );
    return rows.isNotEmpty;
  }

  addBudget(AMOUNT, CATEG_ID) async {
    final amount = double.tryParse(AMOUNT.toString());
    if (amount == null || !amount.isFinite || amount <= 0) {
      throw ArgumentError('Budget amount must be greater than zero.');
    }
    if (await hasBudgetForCategory(CATEG_ID)) {
      throw StateError('A budget already exists for this category.');
    }
    final selectDate = DateTime.now();
    final String formattedDate = DateFormat('MMM dd yyyy').format(selectDate);
    await db.rawInsert(
      'INSERT INTO BUDGET (BUDGET_AMOUNT,DATE,CATEG_ID) VALUES (?,?,?)',
      [amount, formattedDate, CATEG_ID],
    );
    LocalAutoBackupService.instance.notifyDatabaseChanged();
  }

  Future<List<BudgetModel>> fetchBudget() async {
    final now = DateTime.now();
    final currentMonth = DateFormat('MMM').format(now);
    final currentYear = DateFormat('yyyy').format(now);

    final resp = await db.rawQuery(
      '''
      SELECT
        b.BUDGET_ID,
        b.BUDGET_AMOUNT,
        b.DATE,
        b.CATEG_ID,
        c.CATEG_NAME,
        COALESCE(SUM(e.AMOUNT), 0) AS CATEG_EXPENSE
      FROM BUDGET b
      INNER JOIN CATEGORY c ON b.CATEG_ID = c.CATEG_ID
      LEFT JOIN EXPENSE e
        ON e.CATEG_ID = b.CATEG_ID
        AND SUBSTR(e.DATE, 1, 3) = ?
        AND SUBSTR(e.DATE, 8, 4) = ?
      GROUP BY b.BUDGET_ID, b.BUDGET_AMOUNT, b.DATE, b.CATEG_ID, c.CATEG_NAME
      ORDER BY b.BUDGET_ID DESC
      ''',
      [currentMonth, currentYear],
    );

    return resp.map((element) => BudgetModel.fromMap(element)).toList();
  }

  Future<double> fetchMonthlyExpense() async {
    final now = DateTime.now();
    final currentMonth = DateFormat('MMM').format(now);
    final currentYear = DateFormat('yyyy').format(now);
    final resp = await db.rawQuery(
      'SELECT COALESCE(SUM(AMOUNT), 0) AS MONTH_EXPENSE FROM EXPENSE WHERE SUBSTR(DATE, 1, 3) = ? AND SUBSTR(DATE, 8, 4) = ?',
      [currentMonth, currentYear],
    );
    return (resp[0]['MONTH_EXPENSE'] as num?)?.toDouble() ?? 0.0;
  }

  deleteBudget(budgetId) async {
    await db.rawDelete(
      'DELETE FROM BUDGET WHERE BUDGET_ID = ?',
      [budgetId],
    );
    LocalAutoBackupService.instance.notifyDatabaseChanged();
  }

  updateBudget(BUDGET_ID, AMOUNT, CATEG_ID) async {
    final amount = double.tryParse(AMOUNT.toString());
    if (amount == null || !amount.isFinite || amount <= 0) {
      throw ArgumentError('Budget amount must be greater than zero.');
    }
    if (await hasBudgetForCategory(CATEG_ID, excludeBudgetId: BUDGET_ID)) {
      throw StateError('A budget already exists for this category.');
    }
    final selectDate = DateTime.now();
    final String formattedDate = DateFormat('MMM dd yyyy').format(selectDate);
    await db.rawUpdate(
      'UPDATE BUDGET SET BUDGET_AMOUNT = ?, DATE = ?, CATEG_ID = ? WHERE BUDGET_ID = ?',
      [amount, formattedDate, CATEG_ID, BUDGET_ID],
    );
    LocalAutoBackupService.instance.notifyDatabaseChanged();
  }
}
