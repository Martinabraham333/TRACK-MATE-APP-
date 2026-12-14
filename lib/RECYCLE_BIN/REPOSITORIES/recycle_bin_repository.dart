import 'dart:convert';

import 'package:track_mate/DATABASE.dart';
import 'package:track_mate/RECYCLE_BIN/MODELS/recycle_bin_model.dart';

class RecycleBinRepository {
  static final _db = FirebaseDatabaseService.instance;

  static Future<void> archiveRecord({
    required RecycleBinItemType type,
    required int originalId,
    required String title,
    required String subtitle,
    required Map<String, dynamic> payload,
  }) async {
    final binId = await _db.nextId('RECYCLE_BIN');
    await _db.collection('RECYCLE_BIN').doc(binId.toString()).set({
      'BIN_ID': binId,
      'ITEM_TYPE': type.dbValue,
      'ORIGINAL_ID': originalId,
      'TITLE': title.trim().isEmpty ? type.label : title.trim(),
      'SUBTITLE': subtitle.trim(),
      'PAYLOAD_JSON': jsonEncode(payload),
      'DELETED_AT': DateTime.now().toIso8601String(),
    });
  }

  Future<List<RecycleBinItem>> fetchItems({
    RecycleBinItemType? filterType,
  }) async {
    final snap = await _db
        .collection('RECYCLE_BIN')
        .orderBy('BIN_ID', descending: true)
        .get();
    final all =
        snap.docs.map((doc) => RecycleBinItem.fromMap(doc.data())).toList();
    if (filterType == null) return all;
    return all.where((item) => item.type == filterType).toList();
  }

  Future<void> restoreItem(RecycleBinItem item) async {
    final Map<String, dynamic> payload =
        jsonDecode(item.payloadJson) as Map<String, dynamic>;

    switch (item.type) {
      case RecycleBinItemType.expense:
        int? categId = (payload['CATEG_ID'] as num?)?.toInt();
        if (categId != null) {
          final categDoc =
              await _db.collection('CATEGORY').doc(categId.toString()).get();
          if (!categDoc.exists) categId = null;
        }
        if (categId == null) {
          final anyCateg = await _db.collection('CATEGORY').limit(1).get();
          if (anyCateg.docs.isNotEmpty) {
            categId = (anyCateg.docs.first.data()['CATEG_ID'] as num).toInt();
          } else {
            categId = await _db.nextId('CATEGORY');
            await _db.collection('CATEGORY').doc(categId.toString()).set({
              'CATEG_ID': categId,
              'CATEG_NAME': 'Others',
            });
          }
        }

        int? accountId = (payload['ACCOUNT_ID'] as num?)?.toInt();
        if (accountId != null) {
          final accDoc =
              await _db.collection('ACCOUNTS').doc(accountId.toString()).get();
          if (!accDoc.exists) accountId = null;
        }

        final expId = await _db.nextId('EXPENSE');
        await _db.collection('EXPENSE').doc(expId.toString()).set({
          'EXPENSE_ID': expId,
          'AMOUNT': payload['AMOUNT'],
          'DATE': payload['DATE'],
          'CATEG_ID': categId,
          'NOTE': payload['NOTE'] ?? '',
          'TITLE': payload['TITLE'] ?? '',
          'ACCOUNT_ID': accountId,
        });
        break;

      case RecycleBinItemType.income:
        int? accountId = (payload['ACCOUNT_ID'] as num?)?.toInt();
        if (accountId != null) {
          final accDoc =
              await _db.collection('ACCOUNTS').doc(accountId.toString()).get();
          if (!accDoc.exists) accountId = null;
        }
        final incId = await _db.nextId('INCOME');
        await _db.collection('INCOME').doc(incId.toString()).set({
          'INCOME_ID': incId,
          'TITLE': payload['TITLE'] ?? 'Income',
          'AMOUNT': payload['AMOUNT'] ?? 0.0,
          'DATE': payload['DATE'] ?? '',
          'CATEGORY': payload['CATEGORY'] ?? 'Other',
          'DESCRIPTION': payload['DESCRIPTION'] ?? '',
          'ACCOUNT_ID': accountId,
          'CREATED_AT':
              payload['CREATED_AT'] ?? DateTime.now().toIso8601String(),
        });
        break;

      case RecycleBinItemType.note:
        final now = DateTime.now().toIso8601String();
        final noteId = await _db.nextId('QUICK_NOTE');
        await _db.collection('QUICK_NOTE').doc(noteId.toString()).set({
          'NOTE_ID': noteId,
          'TITLE': payload['TITLE'] ?? '',
          'CONTENT': payload['CONTENT'] ?? '',
          'CREATED_AT': payload['CREATED_AT'] ?? now,
          'UPDATED_AT': now,
        });
        break;

      case RecycleBinItemType.reminder:
        final now = DateTime.now().toIso8601String();
        final remId = await _db.nextId('REMINDER');
        await _db.collection('REMINDER').doc(remId.toString()).set({
          'REMINDER_ID': remId,
          'TITLE': payload['TITLE'] ?? 'Reminder',
          'DESCRIPTION': payload['DESCRIPTION'] ?? '',
          'SCHEDULED_AT': payload['SCHEDULED_AT'] ?? now,
          'IS_COMPLETED': payload['IS_COMPLETED'] ?? 0,
          'SOUND_NAME': payload['SOUND_NAME'] ?? 'reminder_bell',
          'CREATED_AT': payload['CREATED_AT'] ?? now,
          'UPDATED_AT': now,
        });
        break;
    }

    await _db.collection('RECYCLE_BIN').doc(item.binId.toString()).delete();
  }

  Future<void> deletePermanently(int binId) async {
    await _db.collection('RECYCLE_BIN').doc(binId.toString()).delete();
  }

  Future<void> emptyBin({RecycleBinItemType? type}) async {
    final snap = type == null
        ? await _db.collection('RECYCLE_BIN').get()
        : await _db
            .collection('RECYCLE_BIN')
            .where('ITEM_TYPE', isEqualTo: type.dbValue)
            .get();
    if (snap.docs.isEmpty) return;
    final batch = _db.firestore.batch();
    for (final doc in snap.docs) {
      batch.delete(doc.reference);
    }
    await batch.commit();
  }
}
