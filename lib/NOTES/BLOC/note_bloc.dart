import 'package:bloc/bloc.dart';
import 'package:track_mate/NOTES/MODELS/note_model.dart';
import 'package:track_mate/NOTES/REPOSITORIES/note_repository.dart';
import 'package:track_mate/NOTIFICATIONS/MODELS/notification_preferences.dart';
import 'package:track_mate/NOTIFICATIONS/SERVICES/notification_scheduler_logic.dart';
import 'package:track_mate/NOTIFICATIONS/SERVICES/notification_service.dart';

sealed class NoteEvent {
  const NoteEvent();
}

class LoadNotesEvent extends NoteEvent {
  const LoadNotesEvent();
}

class AddNoteEvent extends NoteEvent {
  final String title;
  final String content;
  const AddNoteEvent({required this.title, required this.content});
}

class UpdateNoteEvent extends NoteEvent {
  final int id;
  final String title;
  final String content;
  const UpdateNoteEvent({
    required this.id,
    required this.title,
    required this.content,
  });
}

class DeleteNoteEvent extends NoteEvent {
  final int id;
  const DeleteNoteEvent(this.id);
}

class SearchNotesEvent extends NoteEvent {
  final String query;
  const SearchNotesEvent(this.query);
}

sealed class NoteState {
  const NoteState();
}

class NoteInitial extends NoteState {
  const NoteInitial();
}

class NoteLoading extends NoteState {
  const NoteLoading();
}

class NoteLoaded extends NoteState {
  final List<NoteModel> allNotes;
  final List<NoteModel> filteredNotes;
  final String searchQuery;
  final String message;
  final bool isProcessing;

  const NoteLoaded({
    required this.allNotes,
    required this.filteredNotes,
    this.searchQuery = '',
    this.message = '',
    this.isProcessing = false,
  });

  NoteLoaded copyWith({bool? isProcessing, String? message}) {
    return NoteLoaded(
      allNotes: allNotes,
      filteredNotes: filteredNotes,
      searchQuery: searchQuery,
      message: message ?? this.message,
      isProcessing: isProcessing ?? this.isProcessing,
    );
  }
}

class NoteError extends NoteState {
  final String message;
  const NoteError(this.message);
}

List<NoteModel> filterNotesList(List<NoteModel> notes, String query) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return notes;
  return notes
      .where((n) =>
          n.title.toLowerCase().contains(q) ||
          n.content.toLowerCase().contains(q))
      .toList();
}

class NoteBloc extends Bloc<NoteEvent, NoteState> {
  final NoteRepository repository;
  String _searchQuery = '';

  NoteBloc(this.repository) : super(const NoteInitial()) {
    on<LoadNotesEvent>(_onLoad);
    on<AddNoteEvent>(_onAdd);
    on<UpdateNoteEvent>(_onUpdate);
    on<DeleteNoteEvent>(_onDelete);
    on<SearchNotesEvent>(_onSearch);
  }

  Future<void> _emitLatest(Emitter<NoteState> emit,
      {String message = ''}) async {
    final notes = await repository.fetchNotes();
    emit(NoteLoaded(
      allNotes: notes,
      filteredNotes: filterNotesList(notes, _searchQuery),
      searchQuery: _searchQuery,
      message: message,
    ));
  }

  Future<void> _onLoad(LoadNotesEvent event, Emitter<NoteState> emit) async {
    emit(const NoteLoading());
    try {
      await _emitLatest(emit);
    } catch (e) {
      emit(NoteError('Failed to load notes: $e'));
    }
  }

  void _emitProcessing(Emitter<NoteState> emit) {
    final cur = state;
    if (cur is NoteLoaded) {
      emit(cur.copyWith(isProcessing: true, message: ''));
    }
  }

  Future<void> _onAdd(AddNoteEvent event, Emitter<NoteState> emit) async {
    _emitProcessing(emit);
    try {
      await repository.addNote(title: event.title, content: event.content);
      await _emitLatest(emit, message: 'Note saved');
      await _syncNoteReminders();
    } catch (e) {
      emit(NoteError('Failed to save note: $e'));
    }
  }

  Future<void> _onUpdate(UpdateNoteEvent event, Emitter<NoteState> emit) async {
    _emitProcessing(emit);
    try {
      await repository.updateNote(
        id: event.id,
        title: event.title,
        content: event.content,
      );
      await _emitLatest(emit, message: 'Note updated');
      await _syncNoteReminders();
    } catch (e) {
      emit(NoteError('Failed to update note: $e'));
    }
  }

  Future<void> _onDelete(DeleteNoteEvent event, Emitter<NoteState> emit) async {
    _emitProcessing(emit);
    try {
      await repository.deleteNote(event.id);
      await _emitLatest(emit, message: 'Note deleted');
      await _syncNoteReminders();
    } catch (e) {
      emit(NoteError('Failed to delete note: $e'));
    }
  }

  Future<void> _syncNoteReminders() async {
    final notes = await repository.fetchNotes();
    final completed =
        NotificationPlanner.isNoteCompletedForDate(notes, DateTime.now());
    await NotificationService.instance.syncSingleModule(
      module: NotificationModule.notes,
      isCompletedToday: completed,
    );
  }

  Future<void> _onSearch(
      SearchNotesEvent event, Emitter<NoteState> emit) async {
    _searchQuery = event.query;
    try {
      await _emitLatest(emit);
    } catch (e) {
      emit(NoteError('Failed to search notes: $e'));
    }
  }
}
