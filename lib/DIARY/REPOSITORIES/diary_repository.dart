import 'dart:convert';
import 'package:sqflite/sqflite.dart';
import 'package:track_mate/BACKUP/SERVICES/local_auto_backup_service.dart';
import 'package:track_mate/DATABASE.dart';
import 'package:track_mate/DIARY/MODELS/diary_model.dart';
import 'package:track_mate/DIARY/SERVICES/diary_crypto_service.dart';

class DiaryRepository {
  final DiaryCryptoService crypto;

  DiaryRepository(this.crypto);

  Future<bool> hasEntryForDate(String date) async {
    final rows = await db.rawQuery(
      'SELECT ENTRY_ID FROM DIARY_ENTRY WHERE DATE = ? LIMIT 1',
      [date],
    );
    return rows.isNotEmpty;
  }

  Future<void> saveEntry({
    required String date,
    required String title,
    required String content,
    required String mood,
  }) async {
    final payloadJson = jsonEncode({
      'title': title.trim(),
      'content': content.trim(),
      'mood': mood,
    });
    final encrypted = await crypto.encryptText(payloadJson);
    final nowIso = DateTime.now().toIso8601String();

    await db.insert(
      'DIARY_ENTRY',
      {
        'DATE': date,
        'CIPHERTEXT': encrypted.ciphertext,
        'NONCE': encrypted.nonce,
        'MAC': encrypted.mac,
        'UPDATED_AT': nowIso,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    await crypto.clearDraft(date);
    LocalAutoBackupService.instance.notifyDatabaseChanged();
  }

  Future<List<DiaryEntryModel>> fetchAllEntries() async {
    if (!crypto.isUnlocked) {
      throw StateError('Diary must be unlocked before reading entries.');
    }
    final rows = await db.query('DIARY_ENTRY', orderBy: 'DATE DESC');
    final List<DiaryEntryModel> entries = [];
    for (final row in rows) {
      try {
        final decrypted = await crypto.decryptPayload(
          EncryptedPayload(
            ciphertext: row['CIPHERTEXT'].toString(),
            nonce: row['NONCE'].toString(),
            mac: row['MAC'].toString(),
          ),
        );
        final decoded = jsonDecode(decrypted) as Map<String, dynamic>;
        entries.add(
          DiaryEntryModel(
            entryId: (row['ENTRY_ID'] as num?)?.toInt(),
            date: row['DATE'].toString(),
            title: (decoded['title'] ?? '').toString(),
            content: (decoded['content'] ?? '').toString(),
            mood: (decoded['mood'] ?? 'Calm').toString(),
            updatedAt: row['UPDATED_AT'].toString(),
          ),
        );
      } catch (_) {
        // Skip entries that cannot be decrypted with current key
      }
    }
    return entries;
  }

  Future<void> deleteEntry(String date) async {
    await db.delete('DIARY_ENTRY', where: 'DATE = ?', whereArgs: [date]);
    await crypto.clearDraft(date);
    LocalAutoBackupService.instance.notifyDatabaseChanged();
  }

  Future<void> resetAllDiaryData() async {
    await db.delete('DIARY_ENTRY');
    await crypto.resetAllCredentials();
    LocalAutoBackupService.instance.notifyDatabaseChanged();
  }
}
