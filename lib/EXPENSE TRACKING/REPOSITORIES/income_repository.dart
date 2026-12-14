import 'package:track_mate/DATABASE.dart';
import 'package:track_mate/EXPENSE%20TRACKING/MODELS/income_model.dart';
import 'package:track_mate/RECYCLE_BIN/MODELS/recycle_bin_model.dart';
import 'package:track_mate/RECYCLE_BIN/REPOSITORIES/recycle_bin_repository.dart';

class IncomeRepository {
  final _db = FirebaseDatabaseService.instance;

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
    final id = await _db.nextId('INCOME');
    await _db.collection('INCOME').doc(id.toString()).set({
      'INCOME_ID': id,
      'TITLE': trimmedTitle,
      'AMOUNT': amount,
      'DATE': date.trim(),
      'CATEGORY': category.trim().isEmpty ? 'Other' : category.trim(),
      'DESCRIPTION': description.trim(),
      'ACCOUNT_ID': accountId,
      'CREATED_AT': DateTime.now().toIso8601String(),
    });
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
    await _db.collection('INCOME').doc(id.toString()).update({
      'TITLE': trimmedTitle,
      'AMOUNT': amount,
      'DATE': date.trim(),
      'CATEGORY': category.trim().isEmpty ? 'Other' : category.trim(),
      'DESCRIPTION': description.trim(),
      'ACCOUNT_ID': accountId,
    });
  }

  Future<void> deleteIncome(int id) async {
    final docRef = _db.collection('INCOME').doc(id.toString());
    final snap = await docRef.get();
    if (snap.exists && snap.data() != null) {
      final row = Map<String, dynamic>.from(snap.data()!);
      final amount = (row['AMOUNT'] as num?)?.toDouble() ?? 0.0;
      final category = (row['CATEGORY'] ?? 'Other').toString();
      final date = (row['DATE'] ?? '').toString();
      await RecycleBinRepository.archiveRecord(
        type: RecycleBinItemType.income,
        originalId: id,
        title: (row['TITLE'] ?? 'Income').toString(),
        subtitle: '+₹${amount.toStringAsFixed(2)} • $category • $date',
        payload: row,
      );
      await docRef.delete();
    }
  }

  Future<List<IncomeModel>> fetchAllIncome() async {
    final results = await Future.wait([
      _db.collection('INCOME').orderBy('INCOME_ID', descending: true).get(),
      _db.collection('ACCOUNTS').get(),
    ]);

    final Map<int, String> accountNames = {};
    for (final doc in results[1].docs) {
      final d = doc.data();
      final id = (d['ACCOUNT_ID'] as num?)?.toInt();
      if (id != null) accountNames[id] = (d['NAME'] ?? '').toString();
    }

    return results[0].docs.map((doc) {
      final row = Map<String, dynamic>.from(doc.data());
      final accountId = (row['ACCOUNT_ID'] as num?)?.toInt();
      row['ACCOUNT_NAME'] =
          accountId != null ? (accountNames[accountId] ?? '') : '';
      return IncomeModel.fromMap(row);
    }).toList();
  }

  Future<double> monthlyIncome(String month, String year) async {
    final snap = await _db.collection('INCOME').get();
    double total = 0.0;
    for (final doc in snap.docs) {
      final dateStr = (doc.data()['DATE'] ?? '').toString();
      if (dateStr.length >= 11 &&
          dateStr.substring(0, 3) == month &&
          dateStr.substring(7, 11) == year) {
        total += (doc.data()['AMOUNT'] as num?)?.toDouble() ?? 0.0;
      }
    }
    return total;
  }
}
