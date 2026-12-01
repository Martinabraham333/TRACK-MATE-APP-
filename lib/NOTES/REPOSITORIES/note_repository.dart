import 'package:track_mate/DATABASE.dart';
import 'package:track_mate/NOTES/MODELS/note_model.dart';

class NoteRepository {
  Future<int> addNote({
    required String title,
    required String content,
  }) async {
    final now = DateTime.now().toIso8601String();
    return await db.insert('QUICK_NOTE', {
      'TITLE': title.trim(),
      'CONTENT': content,
      'CREATED_AT': now,
      'UPDATED_AT': now,
    });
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
  }

  Future<void> deleteNote(int id) async {
    await db.delete('QUICK_NOTE', where: 'NOTE_ID = ?', whereArgs: [id]);
  }
}
