import 'package:intl/intl.dart';
import 'package:track_mate/DATABASE.dart';
import 'package:track_mate/EXPENSE%20TRACKING/MODELS/budget_model.dart';

class BudgetRepository {
  final _db = FirebaseDatabaseService.instance;

  Future<bool> hasBudgetForCategory(
    dynamic categoryId, {
    dynamic excludeBudgetId,
  }) async {
    final categId = int.tryParse(categoryId.toString());
    if (categId == null) return false;
    final excludeId = excludeBudgetId != null
        ? int.tryParse(excludeBudgetId.toString())
        : null;

    final snap = await _db
        .collection('BUDGET')
        .where('CATEG_ID', isEqualTo: categId)
        .get();
    return snap.docs.any((doc) {
      if (excludeId == null) return true;
      final bId = (doc.data()['BUDGET_ID'] as num?)?.toInt();
      return bId != excludeId;
    });
  }

  Future<void> addBudget(dynamic AMOUNT, dynamic CATEG_ID) async {
    final amount = double.tryParse(AMOUNT.toString());
    if (amount == null || !amount.isFinite || amount <= 0) {
      throw ArgumentError('Budget amount must be greater than zero.');
    }
    final categId = int.tryParse(CATEG_ID.toString());
    if (categId == null) {
      throw ArgumentError('Invalid category ID.');
    }
    if (await hasBudgetForCategory(categId)) {
      throw StateError('A budget already exists for this category.');
    }
    final formattedDate = DateFormat('MMM dd yyyy').format(DateTime.now());
    final id = await _db.nextId('BUDGET');
    await _db.collection('BUDGET').doc(id.toString()).set({
      'BUDGET_ID': id,
      'BUDGET_AMOUNT': amount,
      'DATE': formattedDate,
      'CATEG_ID': categId,
    });
  }

  Future<List<BudgetModel>> fetchBudget() async {
    final now = DateTime.now();
    final currentMonth = DateFormat('MMM').format(now);
    final currentYear = DateFormat('yyyy').format(now);

    final results = await Future.wait([
      _db.collection('BUDGET').orderBy('BUDGET_ID', descending: true).get(),
      _db.collection('CATEGORY').get(),
      _db.collection('EXPENSE').get(),
    ]);

    final Map<int, String> categoryMap = {};
    for (final doc in results[1].docs) {
      final data = doc.data();
      final id = (data['CATEG_ID'] as num?)?.toInt();
      if (id != null) {
        categoryMap[id] = (data['CATEG_NAME'] ?? '').toString();
      }
    }

    final Map<int, double> expenseByCategory = {};
    for (final doc in results[2].docs) {
      final data = doc.data();
      final dateStr = (data['DATE'] ?? '').toString();
      if (dateStr.length >= 11 &&
          dateStr.substring(0, 3) == currentMonth &&
          dateStr.substring(7, 11) == currentYear) {
        final categId = (data['CATEG_ID'] as num?)?.toInt();
        final amt = (data['AMOUNT'] as num?)?.toDouble() ?? 0.0;
        if (categId != null) {
          expenseByCategory[categId] = (expenseByCategory[categId] ?? 0.0) + amt;
        }
      }
    }

    final List<BudgetModel> budgets = [];
    for (final doc in results[0].docs) {
      final row = Map<String, dynamic>.from(doc.data());
      final categId = (row['CATEG_ID'] as num?)?.toInt();
      if (categId == null || !categoryMap.containsKey(categId)) continue;
      row['CATEG_NAME'] = categoryMap[categId];
      row['CATEG_EXPENSE'] = expenseByCategory[categId] ?? 0.0;
      budgets.add(BudgetModel.fromMap(row));
    }
    return budgets;
  }

  Future<double> fetchMonthlyExpense() async {
    final now = DateTime.now();
    final currentMonth = DateFormat('MMM').format(now);
    final currentYear = DateFormat('yyyy').format(now);
    final snap = await _db.collection('EXPENSE').get();
    double total = 0.0;
    for (final doc in snap.docs) {
      final data = doc.data();
      final dateStr = (data['DATE'] ?? '').toString();
      if (dateStr.length >= 11 &&
          dateStr.substring(0, 3) == currentMonth &&
          dateStr.substring(7, 11) == currentYear) {
        total += (data['AMOUNT'] as num?)?.toDouble() ?? 0.0;
      }
    }
    return total;
  }

  Future<void> deleteBudget(dynamic budgetId) async {
    final id = int.tryParse(budgetId.toString());
    if (id == null) return;
    await _db.collection('BUDGET').doc(id.toString()).delete();
  }

  Future<void> updateBudget(
    dynamic BUDGET_ID,
    dynamic AMOUNT,
    dynamic CATEG_ID,
  ) async {
    final budgetId = int.tryParse(BUDGET_ID.toString());
    final categId = int.tryParse(CATEG_ID.toString());
    final amount = double.tryParse(AMOUNT.toString());
    if (budgetId == null || categId == null) {
      throw ArgumentError('Invalid budget or category ID.');
    }
    if (amount == null || !amount.isFinite || amount <= 0) {
      throw ArgumentError('Budget amount must be greater than zero.');
    }
    if (await hasBudgetForCategory(categId, excludeBudgetId: budgetId)) {
      throw StateError('A budget already exists for this category.');
    }
    final formattedDate = DateFormat('MMM dd yyyy').format(DateTime.now());
    await _db.collection('BUDGET').doc(budgetId.toString()).update({
      'BUDGET_AMOUNT': amount,
      'DATE': formattedDate,
      'CATEG_ID': categId,
    });
  }
}
