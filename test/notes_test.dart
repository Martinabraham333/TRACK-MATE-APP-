import 'package:flutter_test/flutter_test.dart';
import 'package:track_mate/NOTES/BLOC/note_bloc.dart';
import 'package:track_mate/NOTES/MODELS/note_model.dart';
import 'package:track_mate/NOTES/REPOSITORIES/note_repository.dart';

class _InMemoryNoteRepository extends NoteRepository {
  final List<NoteModel> _items = [];
  int _nextId = 1;
  int _tick = 0;

  String _nextIso() {
    _tick++;
    return DateTime(2026, 12, 1, 10, _tick).toIso8601String();
  }

  @override
  Future<int> addNote({required String title, required String content}) async {
    final ts = _nextIso();
    final id = _nextId++;
    _items.add(NoteModel(
      id: id,
      title: title.trim(),
      content: content,
      createdAt: ts,
      updatedAt: ts,
    ));
    return id;
  }

  @override
  Future<List<NoteModel>> fetchNotes() async {
    final copy = List<NoteModel>.from(_items)
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return copy;
  }

  @override
  Future<void> updateNote({
    required int id,
    required String title,
    required String content,
  }) async {
    final idx = _items.indexWhere((n) => n.id == id);
    if (idx != -1) {
      final old = _items[idx];
      _items[idx] = NoteModel(
        id: old.id,
        title: title.trim(),
        content: content,
        createdAt: old.createdAt,
        updatedAt: _nextIso(),
      );
    }
  }

  @override
  Future<void> deleteNote(int id) async {
    _items.removeWhere((n) => n.id == id);
  }
}

void main() {
  group('NoteBloc create, update, search, delete & persistence order', () {
    test('creates, sorts by updatedAt desc, updates, searches, and deletes',
        () async {
      final repo = _InMemoryNoteRepository();
      final bloc = NoteBloc(repo);

      bloc.add(const AddNoteEvent(title: 'Groceries', content: 'Milk, Eggs'));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      bloc.add(AddNoteEvent(
        title: 'Project Ideas',
        content: 'Long text ' * 100,
      ));
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(bloc.state, isA<NoteLoaded>());
      var loaded = bloc.state as NoteLoaded;
      expect(loaded.allNotes.length, 2);
      // Most recently added/updated first
      expect(loaded.allNotes.first.title, 'Project Ideas');
      // Long text preserved without truncation
      expect(loaded.allNotes.first.content.length, 1000);

      // Update first note -> moves to top
      final groceries = loaded.allNotes.last;
      bloc.add(UpdateNoteEvent(
        id: groceries.id,
        title: 'Groceries Updated',
        content: 'Milk, Eggs, Bread',
      ));
      await Future<void>.delayed(const Duration(milliseconds: 20));

      loaded = bloc.state as NoteLoaded;
      expect(loaded.allNotes.first.title, 'Groceries Updated');

      // Search by content
      bloc.add(const SearchNotesEvent('bread'));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      loaded = bloc.state as NoteLoaded;
      expect(loaded.filteredNotes.length, 1);
      expect(loaded.filteredNotes.first.title, 'Groceries Updated');

      // Clear search & delete
      bloc.add(const SearchNotesEvent(''));
      bloc.add(DeleteNoteEvent(groceries.id));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      loaded = bloc.state as NoteLoaded;
      expect(loaded.allNotes.length, 1);
      expect(loaded.allNotes.first.title, 'Project Ideas');

      await bloc.close();
    });
  });
}
