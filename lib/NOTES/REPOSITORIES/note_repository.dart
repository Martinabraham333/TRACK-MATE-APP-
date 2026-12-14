import 'package:track_mate/DATABASE.dart';
import 'package:track_mate/NOTES/MODELS/note_model.dart';
import 'package:track_mate/RECYCLE_BIN/MODELS/recycle_bin_model.dart';
import 'package:track_mate/RECYCLE_BIN/REPOSITORIES/recycle_bin_repository.dart';

class NoteRepository {
  final _db = FirebaseDatabaseService.instance;

  Future<int> addNote({
    required String title,
    required String content,
  }) async {
    final now = DateTime.now().toIso8601String();
    final id = await _db.nextId('QUICK_NOTE');
    await _db.collection('QUICK_NOTE').doc(id.toString()).set({
      'NOTE_ID': id,
      'TITLE': title.trim(),
      'CONTENT': content,
      'CREATED_AT': now,
      'UPDATED_AT': now,
    });
    return id;
  }

  Future<List<NoteModel>> fetchNotes() async {
    final snap = await _db
        .collection('QUICK_NOTE')
        .orderBy('UPDATED_AT', descending: true)
        .get();
    return snap.docs.map((doc) => NoteModel.fromMap(doc.data())).toList();
  }

  Future<void> updateNote({
    required int id,
    required String title,
    required String content,
  }) async {
    await _db.collection('QUICK_NOTE').doc(id.toString()).update({
      'TITLE': title.trim(),
      'CONTENT': content,
      'UPDATED_AT': DateTime.now().toIso8601String(),
    });
  }

  Future<void> deleteNote(int id) async {
    final docRef = _db.collection('QUICK_NOTE').doc(id.toString());
    final snap = await docRef.get();
    if (snap.exists && snap.data() != null) {
      final row = Map<String, dynamic>.from(snap.data()!);
      final title = (row['TITLE'] ?? '').toString().trim();
      final content = (row['CONTENT'] ?? '').toString().trim();
      await RecycleBinRepository.archiveRecord(
        type: RecycleBinItemType.note,
        originalId: id,
        title: title.isNotEmpty ? title : 'Untitled Note',
        subtitle:
            content.length > 60 ? '${content.substring(0, 60)}...' : content,
        payload: row,
      );
      await docRef.delete();
    }
  }
}
