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
  final _db = FirebaseDatabaseService.instance;

  Future<AccountSummarySnapshot> fetchSummarySnapshot() async {
    final results = await Future.wait([
      _db.collection('ACCOUNTS').orderBy('ACCOUNT_ID').get(),
      _db.collection('INCOME').get(),
      _db.collection('EXPENSE').get(),
    ]);

    final accountDocs = results[0].docs;
    final incomeDocs = results[1].docs;
    final expenseDocs = results[2].docs;

    final Map<int, double> incomeByAccount = {};
    final Map<int, int> incomeCountByAccount = {};
    double totalIncome = 0.0;
    int unassignedIncomeCount = 0;

    for (final doc in incomeDocs) {
      final row = doc.data();
      final amount = (row['AMOUNT'] as num?)?.toDouble() ?? 0.0;
      totalIncome += amount;
      final accountId = (row['ACCOUNT_ID'] as num?)?.toInt();
      if (accountId == null) {
        unassignedIncomeCount++;
      } else {
        incomeByAccount[accountId] = (incomeByAccount[accountId] ?? 0.0) + amount;
        incomeCountByAccount[accountId] =
            (incomeCountByAccount[accountId] ?? 0) + 1;
      }
    }

    final Map<int, double> expenseByAccount = {};
    final Map<int, int> expenseCountByAccount = {};
    double totalExpenses = 0.0;
    int unassignedExpenseCount = 0;

    for (final doc in expenseDocs) {
      final row = doc.data();
      final amount = (row['AMOUNT'] as num?)?.toDouble() ?? 0.0;
      totalExpenses += amount;
      final accountId = (row['ACCOUNT_ID'] as num?)?.toInt();
      if (accountId == null) {
        unassignedExpenseCount++;
      } else {
        expenseByAccount[accountId] =
            (expenseByAccount[accountId] ?? 0.0) + amount;
        expenseCountByAccount[accountId] =
            (expenseCountByAccount[accountId] ?? 0) + 1;
      }
    }

    final accounts = accountDocs.map((doc) {
      final row = doc.data();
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
    final id = await _db.nextId('ACCOUNTS');
    await _db.collection('ACCOUNTS').doc(id.toString()).set({
      'ACCOUNT_ID': id,
      'NAME': trimmed,
      'TYPE': type.trim().isEmpty ? 'Cash' : type.trim(),
      'OPENING_BALANCE': openingBalance,
      'CREATED_AT': now,
      'UPDATED_AT': now,
    });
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
    await _db.collection('ACCOUNTS').doc(id.toString()).update({
      'NAME': trimmed,
      'TYPE': type.trim().isEmpty ? 'Cash' : type.trim(),
      'OPENING_BALANCE': openingBalance,
      'UPDATED_AT': DateTime.now().toIso8601String(),
    });
  }

  Future<void> deleteAccountSafe({
    required int id,
    int? reassignToAccountId,
  }) async {
    if (reassignToAccountId != null && reassignToAccountId == id) {
      throw ArgumentError('Target account must be different.');
    }

    final incSnap = await _db
        .collection('INCOME')
        .where('ACCOUNT_ID', isEqualTo: id)
        .get();
    final expSnap = await _db
        .collection('EXPENSE')
        .where('ACCOUNT_ID', isEqualTo: id)
        .get();

    final txCount = incSnap.docs.length + expSnap.docs.length;
    if (txCount > 0 && reassignToAccountId == null) {
      throw AccountHasTransactionsException(txCount);
    }

    final batch = _db.firestore.batch();
    if (txCount > 0 && reassignToAccountId != null) {
      for (final doc in incSnap.docs) {
        batch.update(doc.reference, {'ACCOUNT_ID': reassignToAccountId});
      }
      for (final doc in expSnap.docs) {
        batch.update(doc.reference, {'ACCOUNT_ID': reassignToAccountId});
      }
    }
    batch.delete(_db.collection('ACCOUNTS').doc(id.toString()));
    await batch.commit();
  }

  Future<void> assignLegacyTransactionsToAccount(int accountId) async {
    final incSnap = await _db.collection('INCOME').get();
    final expSnap = await _db.collection('EXPENSE').get();

    final batch = _db.firestore.batch();
    for (final doc in incSnap.docs) {
      if (doc.data()['ACCOUNT_ID'] == null) {
        batch.update(doc.reference, {'ACCOUNT_ID': accountId});
      }
    }
    for (final doc in expSnap.docs) {
      if (doc.data()['ACCOUNT_ID'] == null) {
        batch.update(doc.reference, {'ACCOUNT_ID': accountId});
      }
    }
    await batch.commit();
  }
}
