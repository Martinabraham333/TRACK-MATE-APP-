import 'dart:convert';
import 'package:track_mate/DATABASE.dart';
import 'package:track_mate/DIARY/MODELS/diary_model.dart';
import 'package:track_mate/DIARY/SERVICES/diary_crypto_service.dart';

class DiaryRepository {
  final DiaryCryptoService crypto;
  final _db = FirebaseDatabaseService.instance;

  DiaryRepository(this.crypto);

  Future<bool> hasEntryForDate(String date) async {
    final doc = await _db.collection('DIARY_ENTRY').doc(date).get();
    return doc.exists;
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

    final docRef = _db.collection('DIARY_ENTRY').doc(date);
    final existing = await docRef.get();
    final int entryId = existing.exists
        ? ((existing.data()?['ENTRY_ID'] as num?)?.toInt() ??
            await _db.nextId('DIARY_ENTRY'))
        : await _db.nextId('DIARY_ENTRY');

    await docRef.set({
      'ENTRY_ID': entryId,
      'DATE': date,
      'CIPHERTEXT': encrypted.ciphertext,
      'NONCE': encrypted.nonce,
      'MAC': encrypted.mac,
      'UPDATED_AT': nowIso,
    });
    await crypto.clearDraft(date);
  }

  Future<List<DiaryEntryModel>> fetchAllEntries() async {
    if (!crypto.isUnlocked) {
      throw StateError('Diary must be unlocked before reading entries.');
    }
    final snap = await _db
        .collection('DIARY_ENTRY')
        .orderBy('DATE', descending: true)
        .get();
    final List<DiaryEntryModel> entries = [];
    for (final doc in snap.docs) {
      final row = doc.data();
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
    await _db.collection('DIARY_ENTRY').doc(date).delete();
    await crypto.clearDraft(date);
  }

  Future<void> resetAllDiaryData() async {
    final snap = await _db.collection('DIARY_ENTRY').get();
    if (snap.docs.isNotEmpty) {
      final batch = _db.firestore.batch();
      for (final doc in snap.docs) {
        batch.delete(doc.reference);
      }
      await batch.commit();
    }
    await crypto.resetAllCredentials();
  }
}
