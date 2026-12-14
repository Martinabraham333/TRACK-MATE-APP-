import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:track_mate/CONSTANTS.dart';
import 'package:track_mate/NOTIFICATIONS/SERVICES/notification_scheduler_logic.dart';
import 'package:track_mate/REMINDERS/BLOC/reminder_bloc.dart';
import 'package:track_mate/REMINDERS/MODELS/reminder_model.dart';
import 'package:track_mate/REMINDERS/REPOSITORIES/reminder_repository.dart';
import 'package:track_mate/REMINDERS/SCREENS/reminder_editor_page.dart';
import 'package:track_mate/REMINDERS/SCREENS/reminders_page.dart';

class _InMemoryReminderRepo extends ReminderRepository {
  final List<ReminderModel> _items = [];
  int _nextId = 1;
  int _tick = 0;

  @override
  Future<int> addReminder({
    required String title,
    required String description,
    required DateTime scheduledAt,
    String soundName = 'reminder_bell',
  }) async {
    final id = _nextId++;
    _tick++;
    final now = DateTime(2026, 12, 1, 10, _tick).toIso8601String();
    _items.add(ReminderModel(
      id: id,
      title: title.trim(),
      description: description.trim(),
      scheduledAt: scheduledAt.toIso8601String(),
      isCompleted: false,
      soundName: soundName,
      createdAt: now,
      updatedAt: now,
    ));
    return id;
  }

  @override
  Future<List<ReminderModel>> fetchReminders() async {
    final copy = List<ReminderModel>.from(_items)
      ..sort((a, b) {
        final byCreated = b.createdAt.compareTo(a.createdAt);
        return byCreated != 0 ? byCreated : b.id.compareTo(a.id);
      });
    return copy;
  }

  @override
  Future<ReminderModel?> fetchReminderById(int id) async {
    for (final item in _items) {
      if (item.id == id) return item;
    }
    return null;
  }

  @override
  Future<void> updateReminder({
    required int id,
    required String title,
    required String description,
    required DateTime scheduledAt,
    required bool isCompleted,
    String soundName = 'reminder_bell',
  }) async {
    final idx = _items.indexWhere((r) => r.id == id);
    if (idx != -1) {
      _items[idx] = _items[idx].copyWith(
        title: title.trim(),
        description: description.trim(),
        scheduledAt: scheduledAt.toIso8601String(),
        isCompleted: isCompleted,
        soundName: soundName,
        updatedAt: DateTime.now().toIso8601String(),
      );
    }
  }

  @override
  Future<void> setCompleted({
    required int id,
    required bool isCompleted,
  }) async {
    final idx = _items.indexWhere((r) => r.id == id);
    if (idx != -1) {
      _items[idx] = _items[idx].copyWith(isCompleted: isCompleted);
    }
  }

  @override
  Future<void> deleteReminder(int id) async {
    _items.removeWhere((r) => r.id == id);
  }
}

void main() {
  group('ReminderModel status & notification IDs', () {
    test('evaluates upcoming, overdue, today, and completed accurately', () {
      final now = DateTime(2026, 12, 1, 14, 0);

      final upcoming = ReminderModel(
        id: 1,
        title: 'Team Meeting',
        description: 'Discuss project updates',
        scheduledAt: DateTime(2026, 12, 2, 14, 0).toIso8601String(),
        isCompleted: false,
        createdAt: now.toIso8601String(),
        updatedAt: now.toIso8601String(),
      );
      expect(upcoming.isUpcoming(now), isTrue);
      expect(upcoming.isOverdue(now), isFalse);
      expect(upcoming.isToday(now), isFalse);

      final overdue = upcoming.copyWith(
        scheduledAt: DateTime(2026, 12, 1, 10, 0).toIso8601String(),
      );
      expect(overdue.isOverdue(now), isTrue);
      expect(overdue.isToday(now), isTrue);
      expect(overdue.isUpcoming(now), isFalse);

      final completed = overdue.copyWith(isCompleted: true);
      expect(completed.isOverdue(now), isFalse);
      expect(completed.isUpcoming(now), isFalse);
    });

    test('personal reminder notification IDs & channel do not collide with daily slots', () {
      final dailyIds = NotificationPlanner.allIds().toSet();
      final personalId = NotificationPlanner.personalReminderNotificationId(1);
      expect(personalId, 10001);
      expect(dailyIds.contains(personalId), isFalse);

      final ch = NotificationPlanner.personalReminderChannelId('reminder_bell');
      expect(ch, 'track_mate_personal_reminder_v2_reminder_bell_sv');
    });

    test('schedules 10 minutes before reminder time or at reminder time if < 10 minutes left',
        () {
      final scheduled = DateTime(2026, 12, 2, 10, 30);

      // 10:00 AM -> schedules at 10:20 AM
      final notifyAt = NotificationPlanner.personalReminderNotifyAt(
        scheduledAt: scheduled,
        now: DateTime(2026, 12, 2, 10, 0),
      );
      expect(notifyAt, DateTime(2026, 12, 2, 10, 20));

      // 10:20 AM or 10:25 AM (< 10 mins before 10:30 AM) -> schedules at 10:30 AM
      expect(
        NotificationPlanner.personalReminderNotifyAt(
          scheduledAt: scheduled,
          now: DateTime(2026, 12, 2, 10, 20),
        ),
        scheduled,
      );
      expect(
        NotificationPlanner.personalReminderNotifyAt(
          scheduledAt: scheduled,
          now: DateTime(2026, 12, 2, 10, 25),
        ),
        scheduled,
      );

      // Past reminder -> null
      expect(
        NotificationPlanner.personalReminderNotifyAt(
          scheduledAt: scheduled,
          now: DateTime(2026, 12, 2, 10, 31),
        ),
        isNull,
      );

      // Completed reminder -> null
      expect(
        NotificationPlanner.personalReminderNotifyAt(
          scheduledAt: scheduled,
          now: DateTime(2026, 12, 2, 10, 0),
          isCompleted: true,
        ),
        isNull,
      );
    });
  });

  group('ReminderBloc CRUD, sorting, search & completion', () {
    test('creates chronologically, updates, searches, completes, and deletes', () async {
      final repo = _InMemoryReminderRepo();
      final bloc = ReminderBloc(repo);

      final later = DateTime(2026, 12, 5, 16, 0);
      final sooner = DateTime(2026, 12, 2, 14, 0);

      bloc.add(AddReminderEvent(
        title: 'Dentist Appointment',
        description: 'Routine checkup',
        scheduledAt: later,
      ));
      await Future<void>.delayed(const Duration(milliseconds: 150));
      bloc.add(AddReminderEvent(
        title: 'Team Meeting',
        description: 'Discuss project updates with the team',
        scheduledAt: sooner,
      ));
      await Future<void>.delayed(const Duration(milliseconds: 150));

      expect(bloc.state, isA<ReminderLoaded>());
      var loaded = bloc.state as ReminderLoaded;
      expect(loaded.allReminders.length, 2);
      // Newest created reminder at top, oldest at bottom
      expect(loaded.allReminders.first.title, 'Team Meeting');
      expect(loaded.allReminders.last.title, 'Dentist Appointment');

      bloc.add(const SearchRemindersEvent('Meeting'));
      await Future<void>.delayed(const Duration(milliseconds: 150));
      loaded = bloc.state as ReminderLoaded;
      expect(loaded.filteredReminders.length, 1);
      expect(loaded.filteredReminders.first.title, 'Team Meeting');

      bloc.add(const SearchRemindersEvent(''));
      bloc.add(ToggleReminderCompleteEvent(
        id: loaded.filteredReminders.first.id,
        isCompleted: true,
      ));
      await Future<void>.delayed(const Duration(milliseconds: 150));
      loaded = bloc.state as ReminderLoaded;
      expect(loaded.completedReminders.length, 1);

      bloc.add(DeleteReminderEvent(loaded.allReminders.last.id));
      await Future<void>.delayed(const Duration(milliseconds: 150));
      loaded = bloc.state as ReminderLoaded;
      expect(loaded.allReminders.length, 1);

      await bloc.close();
    });
  });

  group('Reminders UI widgets', () {
    testWidgets('RemindersPage shows empty state and ReminderEditorPage renders fields',
        (tester) async {
      final repo = _InMemoryReminderRepo();
      await tester.pumpWidget(
        BlocProvider(
          create: (_) => ReminderBloc(repo),
          child: MaterialApp(
            theme: AppTheme.light(),
            darkTheme: AppTheme.dark(),
            themeMode: ThemeMode.dark,
            home: const RemindersPage(),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Calendar & Reminders'), findsOneWidget);
      expect(find.text('Calendar'), findsOneWidget);
      expect(find.text('List'), findsOneWidget);
      expect(find.text('Add Reminder'), findsOneWidget);

      await tester.tap(find.text('List'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('No Reminders Here'), findsOneWidget);

      await tester.tap(find.text('Add Reminder'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byType(ReminderEditorPage), findsOneWidget);
      expect(find.text('New Reminder'), findsOneWidget);
      expect(find.text('Save Reminder'), findsOneWidget);
      expect(find.text('Reminder Bell (Default)'), findsOneWidget);
      expect(find.text('Soft Chime'), findsOneWidget);
    });
  });
}
