import 'package:track_mate/DATABASE.dart';
import 'package:track_mate/EXPENSE%20TRACKING/MODELS/expense_model.dart';
import 'package:track_mate/RECYCLE_BIN/MODELS/recycle_bin_model.dart';
import 'package:track_mate/RECYCLE_BIN/REPOSITORIES/recycle_bin_repository.dart';

class ExpenseRepository {
  final _db = FirebaseDatabaseService.instance;

  Future<void> addExpense(
    dynamic AMOUNT,
    dynamic DATE,
    dynamic CATEG_ID, [
    dynamic NOTE = '',
    String TITLE = '',
    int? ACCOUNT_ID,
  ]) async {
    final id = await _db.nextId('EXPENSE');
    final amount = (AMOUNT is num)
        ? AMOUNT.toDouble()
        : (double.tryParse(AMOUNT.toString()) ?? 0.0);
    final categId = (CATEG_ID is num)
        ? CATEG_ID.toInt()
        : (int.tryParse(CATEG_ID.toString()) ?? 0);

    await _db.collection('EXPENSE').doc(id.toString()).set({
      'EXPENSE_ID': id,
      'AMOUNT': amount,
      'DATE': DATE.toString(),
      'CATEG_ID': categId,
      'NOTE': NOTE?.toString() ?? '',
      'TITLE': TITLE,
      'ACCOUNT_ID': ACCOUNT_ID,
    });
  }

  Future<List<ExpenseModel>> fetchExpense() async {
    final results = await Future.wait([
      _db.collection('EXPENSE').orderBy('EXPENSE_ID', descending: true).get(),
      _db.collection('CATEGORY').get(),
      _db.collection('ACCOUNTS').get(),
    ]);

    final Map<int, String> categNames = {};
    for (final doc in results[1].docs) {
      final d = doc.data();
      final id = (d['CATEG_ID'] as num?)?.toInt();
      if (id != null) categNames[id] = (d['CATEG_NAME'] ?? '').toString();
    }

    final Map<int, String> accountNames = {};
    for (final doc in results[2].docs) {
      final d = doc.data();
      final id = (d['ACCOUNT_ID'] as num?)?.toInt();
      if (id != null) accountNames[id] = (d['NAME'] ?? '').toString();
    }

    final List<ExpenseModel> data = [];
    for (final doc in results[0].docs) {
      final row = Map<String, dynamic>.from(doc.data());
      final categId = (row['CATEG_ID'] as num?)?.toInt();
      if (categId == null || !categNames.containsKey(categId)) continue;
      final accountId = (row['ACCOUNT_ID'] as num?)?.toInt();
      row['CATEG_NAME'] = categNames[categId];
      row['ACCOUNT_NAME'] =
          accountId != null ? (accountNames[accountId] ?? '') : '';
      data.add(ExpenseModel.fromMap(row));
    }
    return data;
  }

  Future<List<ExpenseModel>> fetchExpenseByDate(dynamic date) async {
    final all = await fetchExpense();
    final target = date.toString();
    return all.where((e) => e.val3 == target).toList();
  }

  Future<void> deleteExpense(dynamic expenseId) async {
    final parsedId = int.tryParse(expenseId.toString());
    if (parsedId == null) return;

    final docRef = _db.collection('EXPENSE').doc(parsedId.toString());
    final snap = await docRef.get();
    if (snap.exists && snap.data() != null) {
      final row = Map<String, dynamic>.from(snap.data()!);
      final categId = (row['CATEG_ID'] as num?)?.toInt();
      String catName = 'Expense';
      if (categId != null) {
        final categSnap =
            await _db.collection('CATEGORY').doc(categId.toString()).get();
        if (categSnap.exists) {
          catName = (categSnap.data()?['CATEG_NAME'] ?? 'Expense').toString();
        }
      }
      row['CATEG_NAME'] = catName;

      final rawTitle = (row['TITLE'] ?? '').toString().trim();
      final amount = (row['AMOUNT'] as num?)?.toDouble() ?? 0.0;
      final date = (row['DATE'] ?? '').toString();

      await RecycleBinRepository.archiveRecord(
        type: RecycleBinItemType.expense,
        originalId: parsedId,
        title: rawTitle.isNotEmpty ? rawTitle : catName,
        subtitle: '₹${amount.toStringAsFixed(2)} • $catName • $date',
        payload: row,
      );
      await docRef.delete();
    }
  }

  Future<void> updateExpense(
    dynamic EXPENSE_ID,
    dynamic AMOUNT,
    dynamic DATE,
    dynamic CATEG_ID, [
    dynamic NOTE = '',
    String TITLE = '',
    int? ACCOUNT_ID,
  ]) async {
    final id = int.tryParse(EXPENSE_ID.toString());
    if (id == null) return;
    final amount = (AMOUNT is num)
        ? AMOUNT.toDouble()
        : (double.tryParse(AMOUNT.toString()) ?? 0.0);
    final categId = (CATEG_ID is num)
        ? CATEG_ID.toInt()
        : (int.tryParse(CATEG_ID.toString()) ?? 0);

    await _db.collection('EXPENSE').doc(id.toString()).update({
      'AMOUNT': amount,
      'DATE': DATE.toString(),
      'CATEG_ID': categId,
      'NOTE': NOTE?.toString() ?? '',
      'TITLE': TITLE,
      'ACCOUNT_ID': ACCOUNT_ID,
    });
  }

  Future<num> monthlyExpense(dynamic Month, dynamic Year) async {
    final m = Month.toString();
    final y = Year.toString();
    final snap = await _db.collection('EXPENSE').get();
    double total = 0.0;
    for (final doc in snap.docs) {
      final dateStr = (doc.data()['DATE'] ?? '').toString();
      if (dateStr.length >= 11 &&
          dateStr.substring(0, 3) == m &&
          dateStr.substring(7, 11) == y) {
        total += (doc.data()['AMOUNT'] as num?)?.toDouble() ?? 0.0;
      }
    }
    return total;
  }

  Future<num> dayExpense(dynamic day) async {
    final snap = await _db
        .collection('EXPENSE')
        .where('DATE', isEqualTo: day.toString())
        .get();
    double total = 0.0;
    for (final doc in snap.docs) {
      total += (doc.data()['AMOUNT'] as num?)?.toDouble() ?? 0.0;
    }
    return total;
  }
}
