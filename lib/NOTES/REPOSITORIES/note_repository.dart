import 'package:track_mate/BACKUP/SERVICES/local_auto_backup_service.dart';
import 'package:track_mate/DATABASE.dart';
import 'package:track_mate/NOTES/MODELS/note_model.dart';
import 'package:track_mate/RECYCLE_BIN/MODELS/recycle_bin_model.dart';
import 'package:track_mate/RECYCLE_BIN/REPOSITORIES/recycle_bin_repository.dart';

class NoteRepository {
  Future<int> addNote({
    required String title,
    required String content,
  }) async {
    final now = DateTime.now().toIso8601String();
    final id = await db.insert('QUICK_NOTE', {
      'TITLE': title.trim(),
      'CONTENT': content,
      'CREATED_AT': now,
      'UPDATED_AT': now,
    });
    LocalAutoBackupService.instance.notifyDatabaseChanged();
    return id;
  }

  Future<List<NoteModel>> fetchNotes() async {
    final rows = await db.query('QUICK_NOTE', orderBy: 'UPDATED_AT DESC');
    return rows.map((row) => NoteModel.fromMap(row)).toList();
  }

  Future<void> updateNote({
    required int id,
    required String title,
    required String content,
  }) async {
    await db.update(
      'QUICK_NOTE',
      {
        'TITLE': title.trim(),
        'CONTENT': content,
        'UPDATED_AT': DateTime.now().toIso8601String(),
      },
      where: 'NOTE_ID = ?',
      whereArgs: [id],
    );
    LocalAutoBackupService.instance.notifyDatabaseChanged();
  }

  Future<void> deleteNote(int id) async {
    await db.transaction((txn) async {
      final rows = await txn.query(
        'QUICK_NOTE',
        where: 'NOTE_ID = ?',
        whereArgs: [id],
        limit: 1,
      );
      if (rows.isNotEmpty) {
        final row = rows.first;
        final title = (row['TITLE'] ?? '').toString().trim();
        final content = (row['CONTENT'] ?? '').toString().trim();
        await RecycleBinRepository.archiveRecord(
          executor: txn,
          type: RecycleBinItemType.note,
          originalId: id,
          title: title.isNotEmpty ? title : 'Untitled Note',
          subtitle: content.length > 60 ? '${content.substring(0, 60)}...' : content,
          payload: Map<String, dynamic>.from(row),
        );
      }
      await txn.delete('QUICK_NOTE', where: 'NOTE_ID = ?', whereArgs: [id]);
    });
    LocalAutoBackupService.instance.notifyDatabaseChanged();
  }
}
