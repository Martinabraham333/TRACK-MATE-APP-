import 'package:track_mate/BACKUP/SERVICES/local_auto_backup_service.dart';
import 'package:track_mate/DATABASE.dart';
import 'package:track_mate/EXPENSE%20TRACKING/MODELS/account_model.dart';

class AccountHasTransactionsException implements Exception {
  final int transactionCount;
  AccountHasTransactionsException(this.transactionCount);

  @override
  String toString() =>
      'This account has $transactionCount linked transaction(s). Reassign them before deleting.';
}

class AccountSummarySnapshot {
  final List<AccountModel> accounts;
  final double totalAvailableBalance;
  final double totalRecordedIncome;
  final double totalRecordedExpenses;
  final int unassignedIncomeCount;
  final int unassignedExpenseCount;

  const AccountSummarySnapshot({
    required this.accounts,
    required this.totalAvailableBalance,
    required this.totalRecordedIncome,
    required this.totalRecordedExpenses,
    required this.unassignedIncomeCount,
    required this.unassignedExpenseCount,
  });

  bool get hasUnassignedTransactions =>
      unassignedIncomeCount > 0 || unassignedExpenseCount > 0;
}

class AccountRepository {
  Future<AccountSummarySnapshot> fetchSummarySnapshot() async {
    final accountRows =
        await db.query('ACCOUNTS', orderBy: 'ACCOUNT_ID ASC');

    final incomeRows = await db.rawQuery('''
      SELECT ACCOUNT_ID,
             COALESCE(SUM(AMOUNT), 0) AS TOTAL,
             COUNT(*) AS CNT
      FROM INCOME
      GROUP BY ACCOUNT_ID
    ''');

    final expenseRows = await db.rawQuery('''
      SELECT ACCOUNT_ID,
             COALESCE(SUM(AMOUNT), 0) AS TOTAL,
             COUNT(*) AS CNT
      FROM EXPENSE
      GROUP BY ACCOUNT_ID
    ''');

    final Map<int, double> incomeByAccount = {};
    final Map<int, int> incomeCountByAccount = {};
    double totalIncome = 0.0;
    int unassignedIncomeCount = 0;

    for (final row in incomeRows) {
      final total = (row['TOTAL'] as num?)?.toDouble() ?? 0.0;
      final cnt = (row['CNT'] as num?)?.toInt() ?? 0;
      totalIncome += total;
      final accountId = (row['ACCOUNT_ID'] as num?)?.toInt();
      if (accountId == null) {
        unassignedIncomeCount += cnt;
      } else {
        incomeByAccount[accountId] = total;
        incomeCountByAccount[accountId] = cnt;
      }
    }

    final Map<int, double> expenseByAccount = {};
    final Map<int, int> expenseCountByAccount = {};
    double totalExpenses = 0.0;
    int unassignedExpenseCount = 0;

    for (final row in expenseRows) {
      final total = (row['TOTAL'] as num?)?.toDouble() ?? 0.0;
      final cnt = (row['CNT'] as num?)?.toInt() ?? 0;
      totalExpenses += total;
      final accountId = (row['ACCOUNT_ID'] as num?)?.toInt();
      if (accountId == null) {
        unassignedExpenseCount += cnt;
      } else {
        expenseByAccount[accountId] = total;
        expenseCountByAccount[accountId] = cnt;
      }
    }

    final accounts = accountRows.map((row) {
      final id = (row['ACCOUNT_ID'] as num).toInt();
      final inc = incomeByAccount[id] ?? 0.0;
      final exp = expenseByAccount[id] ?? 0.0;
      final txCount =
          (incomeCountByAccount[id] ?? 0) + (expenseCountByAccount[id] ?? 0);
      return AccountModel.fromMap(
        row,
        totalIncome: inc,
        totalExpense: exp,
        transactionCount: txCount,
      );
    }).toList();

    final double availableBalance =
        accounts.fold<double>(0.0, (sum, a) => sum + a.currentBalance);

    return AccountSummarySnapshot(
      accounts: accounts,
      totalAvailableBalance: availableBalance,
      totalRecordedIncome: totalIncome,
      totalRecordedExpenses: totalExpenses,
      unassignedIncomeCount: unassignedIncomeCount,
      unassignedExpenseCount: unassignedExpenseCount,
    );
  }

  Future<int> createAccount({
    required String name,
    required String type,
    double openingBalance = 0.0,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('Account name cannot be empty.');
    }
    if (!openingBalance.isFinite) {
      throw ArgumentError('Opening balance must be a valid number.');
    }
    final now = DateTime.now().toIso8601String();
    final id = await db.insert('ACCOUNTS', {
      'NAME': trimmed,
      'TYPE': type.trim().isEmpty ? 'Cash' : type.trim(),
      'OPENING_BALANCE': openingBalance,
      'CREATED_AT': now,
      'UPDATED_AT': now,
    });
    LocalAutoBackupService.instance.notifyDatabaseChanged();
    return id;
  }

  Future<void> updateAccount({
    required int id,
    required String name,
    required String type,
    required double openingBalance,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('Account name cannot be empty.');
    }
    if (!openingBalance.isFinite) {
      throw ArgumentError('Opening balance must be a valid number.');
    }
    await db.update(
      'ACCOUNTS',
      {
        'NAME': trimmed,
        'TYPE': type.trim().isEmpty ? 'Cash' : type.trim(),
        'OPENING_BALANCE': openingBalance,
        'UPDATED_AT': DateTime.now().toIso8601String(),
      },
      where: 'ACCOUNT_ID = ?',
      whereArgs: [id],
    );
    LocalAutoBackupService.instance.notifyDatabaseChanged();
  }

  Future<void> deleteAccountSafe({
    required int id,
    int? reassignToAccountId,
  }) async {
    if (reassignToAccountId != null && reassignToAccountId == id) {
      throw ArgumentError('Target account must be different.');
    }

    await db.transaction((txn) async {
      final incRows = await txn.rawQuery(
        'SELECT COUNT(*) AS CNT FROM INCOME WHERE ACCOUNT_ID = ?',
        [id],
      );
      final expRows = await txn.rawQuery(
        'SELECT COUNT(*) AS CNT FROM EXPENSE WHERE ACCOUNT_ID = ?',
        [id],
      );
      final txCount = ((incRows.first['CNT'] as num?)?.toInt() ?? 0) +
          ((expRows.first['CNT'] as num?)?.toInt() ?? 0);

      if (txCount > 0 && reassignToAccountId == null) {
        throw AccountHasTransactionsException(txCount);
      }

      if (txCount > 0 && reassignToAccountId != null) {
        await txn.update(
          'INCOME',
          {'ACCOUNT_ID': reassignToAccountId},
          where: 'ACCOUNT_ID = ?',
          whereArgs: [id],
        );
        await txn.update(
          'EXPENSE',
          {'ACCOUNT_ID': reassignToAccountId},
          where: 'ACCOUNT_ID = ?',
          whereArgs: [id],
        );
      }

      await txn.delete(
        'ACCOUNTS',
        where: 'ACCOUNT_ID = ?',
        whereArgs: [id],
      );
    });
    LocalAutoBackupService.instance.notifyDatabaseChanged();
  }

  Future<void> assignLegacyTransactionsToAccount(int accountId) async {
    await db.transaction((txn) async {
      await txn.update(
        'INCOME',
        {'ACCOUNT_ID': accountId},
        where: 'ACCOUNT_ID IS NULL',
      );
      await txn.update(
        'EXPENSE',
        {'ACCOUNT_ID': accountId},
        where: 'ACCOUNT_ID IS NULL',
      );
    });
    LocalAutoBackupService.instance.notifyDatabaseChanged();
  }
}
