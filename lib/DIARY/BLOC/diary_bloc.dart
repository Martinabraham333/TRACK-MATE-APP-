import 'dart:convert';
import 'package:bloc/bloc.dart';
import 'package:intl/intl.dart';
import 'package:track_mate/DIARY/MODELS/diary_model.dart';
import 'package:track_mate/DIARY/REPOSITORIES/diary_repository.dart';
import 'package:track_mate/NOTIFICATIONS/MODELS/notification_preferences.dart';
import 'package:track_mate/NOTIFICATIONS/SERVICES/notification_service.dart';

sealed class DiaryEvent {
  const DiaryEvent();
}

class CheckDiaryLockEvent extends DiaryEvent {
  const CheckDiaryLockEvent();
}

class SetupPasscodeEvent extends DiaryEvent {
  final String passcode;
  const SetupPasscodeEvent(this.passcode);
}

class UnlockDiaryEvent extends DiaryEvent {
  final String passcode;
  const UnlockDiaryEvent(this.passcode);
}

class LockDiaryEvent extends DiaryEvent {
  const LockDiaryEvent();
}

class ResetDiaryEvent extends DiaryEvent {
  const ResetDiaryEvent();
}

class SelectDiaryDateEvent extends DiaryEvent {
  final DateTime date;
  const SelectDiaryDateEvent(this.date);
}

class SaveDiaryEntryEvent extends DiaryEvent {
  final String date;
  final String title;
  final String content;
  final String mood;
  const SaveDiaryEntryEvent({
    required this.date,
    required this.title,
    required this.content,
    required this.mood,
  });
}

class DeleteDiaryEntryEvent extends DiaryEvent {
  final String date;
  const DeleteDiaryEntryEvent(this.date);
}

class SearchDiaryEvent extends DiaryEvent {
  final String query;
  const SearchDiaryEvent(this.query);
}

class SaveDraftEvent extends DiaryEvent {
  final String date;
  final String title;
  final String content;
  final String mood;
  const SaveDraftEvent({
    required this.date,
    required this.title,
    required this.content,
    required this.mood,
  });
}

class UpdateLockPolicyEvent extends DiaryEvent {
  final bool requireOnEveryOpen;
  const UpdateLockPolicyEvent(this.requireOnEveryOpen);
}

sealed class DiaryState {
  const DiaryState();
}

class DiaryInitial extends DiaryState {
  const DiaryInitial();
}

class DiaryLocked extends DiaryState {
  final bool hasPasscode;
  final bool requireOnEveryOpen;
  final String errorMessage;

  const DiaryLocked({
    required this.hasPasscode,
    required this.requireOnEveryOpen,
    this.errorMessage = '',
  });
}

class DiaryUnlocked extends DiaryState {
  final List<DiaryEntryModel> allEntries;
  final List<DiaryEntryModel> filteredEntries;
  final DateTime selectedDate;
  final DiaryEntryModel? selectedEntry;
  final String? draftTitle;
  final String? draftContent;
  final String? draftMood;
  final String searchQuery;
  final bool requireOnEveryOpen;
  final String message;

  const DiaryUnlocked({
    required this.allEntries,
    required this.filteredEntries,
    required this.selectedDate,
    required this.selectedEntry,
    this.draftTitle,
    this.draftContent,
    this.draftMood,
    this.searchQuery = '',
    this.requireOnEveryOpen = true,
    this.message = '',
  });
}

class DiaryError extends DiaryState {
  final String message;
  const DiaryError(this.message);
}

class DiaryBloc extends Bloc<DiaryEvent, DiaryState> {
  final DiaryRepository repository;
  DateTime _selectedDate = DateTime.now();
  String _searchQuery = '';

  DiaryBloc(this.repository) : super(const DiaryInitial()) {
    on<CheckDiaryLockEvent>(_onCheckLock);
    on<SetupPasscodeEvent>(_onSetupPasscode);
    on<UnlockDiaryEvent>(_onUnlock);
    on<LockDiaryEvent>(_onLock);
    on<ResetDiaryEvent>(_onReset);
    on<SelectDiaryDateEvent>(_onSelectDate);
    on<SaveDiaryEntryEvent>(_onSaveEntry);
    on<DeleteDiaryEntryEvent>(_onDeleteEntry);
    on<SearchDiaryEvent>(_onSearch);
    on<SaveDraftEvent>(_onSaveDraft);
    on<UpdateLockPolicyEvent>(_onUpdateLockPolicy);
  }

  static String formatKey(DateTime dt) => DateFormat('yyyy-MM-dd').format(dt);

  Future<void> _emitUnlocked(Emitter<DiaryState> emit,
      {String message = ''}) async {
    final entries = await repository.fetchAllEntries();
    final key = formatKey(_selectedDate);
    DiaryEntryModel? current;
    for (final e in entries) {
      if (e.date == key) {
        current = e;
        break;
      }
    }

    String? draftTitle;
    String? draftContent;
    String? draftMood;
    final rawDraft = await repository.crypto.loadEncryptedDraft(key);
    if (rawDraft != null) {
      try {
        final decoded = jsonDecode(rawDraft) as Map<String, dynamic>;
        draftTitle = decoded['title']?.toString();
        draftContent = decoded['content']?.toString();
        draftMood = decoded['mood']?.toString();
      } catch (_) {}
    }

    final q = _searchQuery.trim().toLowerCase();
    final filtered = q.isEmpty
        ? entries
        : entries
            .where((e) =>
                e.title.toLowerCase().contains(q) ||
                e.content.toLowerCase().contains(q) ||
                e.mood.toLowerCase().contains(q) ||
                e.date.contains(q))
            .toList();

    final requireLock = await repository.crypto.getRequireLockOnOpen();
    emit(DiaryUnlocked(
      allEntries: entries,
      filteredEntries: filtered,
      selectedDate: _selectedDate,
      selectedEntry: current,
      draftTitle: draftTitle,
      draftContent: draftContent,
      draftMood: draftMood,
      searchQuery: _searchQuery,
      requireOnEveryOpen: requireLock,
      message: message,
    ));
  }

  Future<void> _onCheckLock(
      CheckDiaryLockEvent event, Emitter<DiaryState> emit) async {
    final hasPasscode = await repository.crypto.hasPasscode();
    final requireLock = await repository.crypto.getRequireLockOnOpen();
    if (hasPasscode && !requireLock) {
      final unlocked = await repository.crypto.unlockIfPolicyAllows();
      if (unlocked) {
        await _emitUnlocked(emit);
        return;
      }
    }
    if (hasPasscode && requireLock) {
      repository.crypto.lock();
    }
    emit(DiaryLocked(
      hasPasscode: hasPasscode,
      requireOnEveryOpen: requireLock,
    ));
  }

  Future<void> _onSetupPasscode(
      SetupPasscodeEvent event, Emitter<DiaryState> emit) async {
    try {
      await repository.crypto.setupPasscode(event.passcode);
      await _emitUnlocked(emit, message: 'Diary passcode created');
    } catch (e) {
      final requireLock = await repository.crypto.getRequireLockOnOpen();
      emit(DiaryLocked(
        hasPasscode: false,
        requireOnEveryOpen: requireLock,
        errorMessage: 'Passcode must be at least 4 characters.',
      ));
    }
  }

  Future<void> _onUnlock(
      UnlockDiaryEvent event, Emitter<DiaryState> emit) async {
    final ok = await repository.crypto.verifyAndUnlock(event.passcode);
    if (!ok) {
      final requireLock = await repository.crypto.getRequireLockOnOpen();
      emit(DiaryLocked(
        hasPasscode: true,
        requireOnEveryOpen: requireLock,
        errorMessage: 'Incorrect passcode. Please try again.',
      ));
      return;
    }
    await _emitUnlocked(emit);
  }

  Future<void> _onLock(LockDiaryEvent event, Emitter<DiaryState> emit) async {
    repository.crypto.lock();
    _searchQuery = '';
    final hasPasscode = await repository.crypto.hasPasscode();
    final requireLock = await repository.crypto.getRequireLockOnOpen();
    emit(DiaryLocked(
      hasPasscode: hasPasscode,
      requireOnEveryOpen: requireLock,
    ));
  }

  Future<void> _onReset(ResetDiaryEvent event, Emitter<DiaryState> emit) async {
    await repository.resetAllDiaryData();
    _searchQuery = '';
    final requireLock = await repository.crypto.getRequireLockOnOpen();
    emit(DiaryLocked(
      hasPasscode: false,
      requireOnEveryOpen: requireLock,
    ));
  }

  Future<void> _onSelectDate(
      SelectDiaryDateEvent event, Emitter<DiaryState> emit) async {
    _selectedDate = DateTime(event.date.year, event.date.month, event.date.day);
    if (!repository.crypto.isUnlocked) return;
    await _emitUnlocked(emit);
  }

  Future<void> _onSaveEntry(
      SaveDiaryEntryEvent event, Emitter<DiaryState> emit) async {
    if (!repository.crypto.isUnlocked) return;
    await repository.saveEntry(
      date: event.date,
      title: event.title,
      content: event.content,
      mood: event.mood,
    );
    await _emitUnlocked(emit, message: 'Diary entry saved');
    await _syncTodayDiaryReminder(event.date);
  }

  Future<void> _onDeleteEntry(
      DeleteDiaryEntryEvent event, Emitter<DiaryState> emit) async {
    if (!repository.crypto.isUnlocked) return;
    await repository.deleteEntry(event.date);
    await _emitUnlocked(emit, message: 'Diary entry deleted');
    await _syncTodayDiaryReminder(event.date);
  }

  Future<void> _syncTodayDiaryReminder(String date) async {
    final todayIso = DateFormat('yyyy-MM-dd').format(DateTime.now());
    if (date != todayIso) return;
    final hasEntry = await repository.hasEntryForDate(todayIso);
    await NotificationService.instance.syncSingleModule(
      module: NotificationModule.diary,
      isCompletedToday: hasEntry,
    );
  }

  Future<void> _onSearch(
      SearchDiaryEvent event, Emitter<DiaryState> emit) async {
    _searchQuery = event.query;
    if (!repository.crypto.isUnlocked) return;
    await _emitUnlocked(emit);
  }

  Future<void> _onSaveDraft(
      SaveDraftEvent event, Emitter<DiaryState> emit) async {
    if (!repository.crypto.isUnlocked) return;
    await repository.crypto.saveEncryptedDraft(
      event.date,
      jsonEncode({
        'title': event.title,
        'content': event.content,
        'mood': event.mood,
      }),
    );
  }

  Future<void> _onUpdateLockPolicy(
      UpdateLockPolicyEvent event, Emitter<DiaryState> emit) async {
    await repository.crypto.setRequireLockOnOpen(event.requireOnEveryOpen);
    if (repository.crypto.isUnlocked) {
      await _emitUnlocked(emit);
    }
  }
}
