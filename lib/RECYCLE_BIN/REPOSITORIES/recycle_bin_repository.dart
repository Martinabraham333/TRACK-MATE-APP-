import 'dart:convert';

import 'package:sqflite/sqflite.dart';
import 'package:track_mate/BACKUP/SERVICES/local_auto_backup_service.dart';
import 'package:track_mate/DATABASE.dart';
import 'package:track_mate/RECYCLE_BIN/MODELS/recycle_bin_model.dart';

class RecycleBinRepository {
  static Future<void> archiveRecord({
    required DatabaseExecutor executor,
    required RecycleBinItemType type,
    required int originalId,
    required String title,
    required String subtitle,
    required Map<String, dynamic> payload,
  }) async {
    await executor.insert('RECYCLE_BIN', {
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
    final rows = filterType == null
        ? await db.query('RECYCLE_BIN', orderBy: 'BIN_ID DESC')
        : await db.query(
            'RECYCLE_BIN',
            where: 'ITEM_TYPE = ?',
            whereArgs: [filterType.dbValue],
            orderBy: 'BIN_ID DESC',
          );
    return rows.map(RecycleBinItem.fromMap).toList();
  }

  Future<void> restoreItem(RecycleBinItem item) async {
    final Map<String, dynamic> payload =
        jsonDecode(item.payloadJson) as Map<String, dynamic>;

    await db.transaction((txn) async {
      switch (item.type) {
        case RecycleBinItemType.expense:
          int? categId = (payload['CATEG_ID'] as num?)?.toInt();
          if (categId != null) {
            final categExists = await txn.query(
              'CATEGORY',
              columns: ['CATEG_ID'],
              where: 'CATEG_ID = ?',
              whereArgs: [categId],
              limit: 1,
            );
            if (categExists.isEmpty) categId = null;
          }
          if (categId == null) {
            final anyCateg = await txn.query(
              'CATEGORY',
              columns: ['CATEG_ID'],
              limit: 1,
            );
            if (anyCateg.isNotEmpty) {
              categId = (anyCateg.first['CATEG_ID'] as num).toInt();
            } else {
              categId = await txn.insert('CATEGORY', {'CATEG_NAME': 'Others'});
            }
          }

          int? accountId = (payload['ACCOUNT_ID'] as num?)?.toInt();
          if (accountId != null) {
            final accExists = await txn.query(
              'ACCOUNTS',
              columns: ['ACCOUNT_ID'],
              where: 'ACCOUNT_ID = ?',
              whereArgs: [accountId],
              limit: 1,
            );
            if (accExists.isEmpty) accountId = null;
          }

          await txn.insert('EXPENSE', {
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
            final accExists = await txn.query(
              'ACCOUNTS',
              columns: ['ACCOUNT_ID'],
              where: 'ACCOUNT_ID = ?',
              whereArgs: [accountId],
              limit: 1,
            );
            if (accExists.isEmpty) accountId = null;
          }
          await txn.insert('INCOME', {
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
          await txn.insert('QUICK_NOTE', {
            'TITLE': payload['TITLE'] ?? '',
            'CONTENT': payload['CONTENT'] ?? '',
            'CREATED_AT': payload['CREATED_AT'] ?? now,
            'UPDATED_AT': now,
          });
          break;

        case RecycleBinItemType.reminder:
          final now = DateTime.now().toIso8601String();
          await txn.insert('REMINDER', {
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

      await txn.delete(
        'RECYCLE_BIN',
        where: 'BIN_ID = ?',
        whereArgs: [item.binId],
      );
    });

    LocalAutoBackupService.instance.notifyDatabaseChanged();
  }

  Future<void> deletePermanently(int binId) async {
    await db.delete(
      'RECYCLE_BIN',
      where: 'BIN_ID = ?',
      whereArgs: [binId],
    );
    LocalAutoBackupService.instance.notifyDatabaseChanged();
  }

  Future<void> emptyBin({RecycleBinItemType? type}) async {
    if (type == null) {
      await db.delete('RECYCLE_BIN');
    } else {
      await db.delete(
        'RECYCLE_BIN',
        where: 'ITEM_TYPE = ?',
        whereArgs: [type.dbValue],
      );
    }
    LocalAutoBackupService.instance.notifyDatabaseChanged();
  }
}
