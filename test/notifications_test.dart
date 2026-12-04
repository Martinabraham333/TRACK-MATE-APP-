import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:track_mate/CONSTANTS.dart';
import 'package:track_mate/DIARY/REPOSITORIES/diary_repository.dart';
import 'package:track_mate/DIARY/SERVICES/diary_crypto_service.dart';
import 'package:track_mate/EXPENSE%20TRACKING/MODELS/expense_model.dart';
import 'package:track_mate/EXPENSE%20TRACKING/REPOSITORIES/expense_repository.dart';
import 'package:track_mate/NOTES/MODELS/note_model.dart';
import 'package:track_mate/NOTES/REPOSITORIES/note_repository.dart';
import 'package:track_mate/NOTIFICATIONS/MODELS/notification_preferences.dart';
import 'package:track_mate/NOTIFICATIONS/SCREENS/notification_settings_page.dart';
import 'package:track_mate/NOTIFICATIONS/SERVICES/notification_scheduler_logic.dart';
import 'package:track_mate/NOTIFICATIONS/SERVICES/notification_service.dart';
import 'package:track_mate/WORKOUT%20TRACKING/MODELS/workout_model.dart';
import 'package:track_mate/WORKOUT%20TRACKING/REPOSITORIES/workout_repository.dart';

class _StubExpenseRepo extends ExpenseRepository {
  @override
  Future<List<ExpenseModel>> fetchExpenseByDate(date) async => [];
}

class _StubWorkoutRepo extends WorkoutRepository {
  @override
  Future<List<WorkoutModel>> fetchWorkouts() async => [];

  @override
  Future<List<WorkoutLogModel>> fetchAllLogs() async => [];
}

class _StubDiaryRepo extends DiaryRepository {
  _StubDiaryRepo() : super(DiaryCryptoService());

  @override
  Future<bool> hasEntryForDate(String date) async => false;
}

class _StubNoteRepo extends NoteRepository {
  @override
  Future<List<NoteModel>> fetchNotes() async => [];
}

void main() {
  group('NotificationPlanner scheduling & completion rules', () {
    test('generates 40 unique deterministic IDs across 4 modules and 2 days',
        () {
      final ids = NotificationPlanner.allIds();
      expect(ids.length, 40);
      expect(ids.toSet().length, 40);

      final today = DateTime(2026, 12, 1);
      final tomorrow = DateTime(2026, 12, 2);
      final todayIds =
          NotificationPlanner.idsForDate(NotificationModule.expense, today);
      final tomorrowIds =
          NotificationPlanner.idsForDate(NotificationModule.expense, tomorrow);
      expect(todayIds.toSet().intersection(tomorrowIds.toSet()), isEmpty);
    });

    test('schedules 4 modules in separate 1-hour slots with personalized messages',
        () {
      final now = DateTime(2026, 12, 1, 8, 0);
      const prefs = NotificationPreferences();
      const noneDone = NotificationCompletionStatus(
        expenseCompleted: false,
        workoutCompleted: false,
        diaryCompleted: false,
        notesCompleted: false,
      );

      final plan = NotificationPlanner.buildSchedulePlan(
        now: now,
        prefs: prefs,
        completion: noneDone,
        nickname: 'Martin',
      );

      final todayItems = plan
          .where((p) =>
              p.scheduledLocal.year == 2026 &&
              p.scheduledLocal.month == 12 &&
              p.scheduledLocal.day == 1)
          .toList();
      expect(todayItems.length, 4);
      expect(todayItems.map((e) => e.scheduledLocal.hour).toList(),
          [9, 10, 11, 12]);
      expect(todayItems.map((e) => e.scheduledLocal).toSet().length, 4);

      expect(
        todayItems[0].body,
        "Good morning, Martin! Have you recorded today's expenses?",
      );
      expect(
        todayItems[1].body,
        'Good morning, Martin! Ready to complete your daily workout?',
      );
      expect(
        todayItems[2].body,
        'Good morning, Martin! Take a moment to write about your day.',
      );
      expect(
        todayItems[3].body,
        'Good afternoon, Martin! Anything important to note today?',
      );
    });

    test('skips past slots on reopen and skips completed modules only for today',
        () {
      final now = DateTime(2026, 12, 1, 10, 30); // 10:30 AM -> 11 AM & 12 PM left
      const prefs = NotificationPreferences();
      const completion = NotificationCompletionStatus(
        expenseCompleted: true,
        workoutCompleted: false,
        diaryCompleted: false,
        notesCompleted: false,
      );

      final plan = NotificationPlanner.buildSchedulePlan(
        now: now,
        prefs: prefs,
        completion: completion,
        nickname: 'Martin',
      );

      // Today: only diary (11 AM) + notes (12 PM) = 2
      final todayItems = plan.where(
        (p) =>
            p.scheduledLocal.year == 2026 &&
            p.scheduledLocal.month == 12 &&
            p.scheduledLocal.day == 1,
      );
      expect(todayItems.length, 2);
      expect(
        todayItems.every((p) =>
            p.module == NotificationModule.diary ||
            p.module == NotificationModule.notes),
        isTrue,
      );
      expect(todayItems.every((p) => p.scheduledLocal.isAfter(now)), isTrue);

      // Tomorrow: all 4 modules * 1 hourly slot = 4
      final tomorrowItems = plan.where(
        (p) =>
            p.scheduledLocal.year == 2026 &&
            p.scheduledLocal.month == 12 &&
            p.scheduledLocal.day == 2,
      );
      expect(tomorrowItems.length, 4);
    });

    test('skips entire day when all 4 modules are completed and respects master switch',
        () {
      final now = DateTime(2026, 12, 1, 8, 0);
      const allDone = NotificationCompletionStatus(
        expenseCompleted: true,
        workoutCompleted: true,
        diaryCompleted: true,
        notesCompleted: true,
      );

      final planAllDone = NotificationPlanner.buildSchedulePlan(
        now: now,
        prefs: const NotificationPreferences(),
        completion: allDone,
      );
      expect(
        planAllDone.where((p) => p.scheduledLocal.day == 1),
        isEmpty,
      );
      expect(
        planAllDone.where((p) => p.scheduledLocal.day == 2).length,
        4,
      );

      final planMasterOff = NotificationPlanner.buildSchedulePlan(
        now: now,
        prefs: const NotificationPreferences(masterEnabled: false),
        completion: const NotificationCompletionStatus(
          expenseCompleted: false,
          workoutCompleted: false,
          diaryCompleted: false,
          notesCompleted: false,
        ),
      );
      expect(planMasterOff, isEmpty);
    });

    test('evaluates expense, workout, and note completion accurately', () {
      final today = DateTime(2026, 12, 1);

      expect(
        NotificationPlanner.isExpenseCompletedForDate([
          ExpenseModel(
            val1: '1',
            val2: '50',
            val3: 'Dec 01 2026',
            val4: '1',
            val5: 'Food',
          ),
        ], today),
        isTrue,
      );
      expect(NotificationPlanner.isExpenseCompletedForDate([], today), isFalse);

      final workouts = [
        WorkoutModel(
          id: 1,
          name: 'Push-ups',
          description: '',
          type: 'Strength',
          targetDuration: 15,
          createdAt: '2026-12-01T08:00:00',
        ),
      ];
      final logs = [
        WorkoutLogModel(
          logId: 1,
          workoutId: 1,
          workoutName: 'Push-ups',
          workoutType: 'Strength',
          date: '2026-12-01',
          completedAt: '2026-12-01T10:00:00',
          durationMinutes: 15,
          sessionsCount: 1,
          notes: '',
        ),
      ];
      expect(
        NotificationPlanner.isWorkoutCompletedForDate(workouts, logs, today),
        isTrue,
      );
      expect(
        NotificationPlanner.isWorkoutCompletedForDate(workouts, [], today),
        isFalse,
      );

      expect(
        NotificationPlanner.isNoteCompletedForDate([
          NoteModel(
            id: 1,
            title: 'Secret Diary/Note Title',
            content: 'Private secret content',
            createdAt: '2026-12-01T09:00:00',
            updatedAt: '2026-12-01T09:00:00',
          ),
        ], today),
        isTrue,
      );
    });
    test('provides distinct channels and raw sounds for each module', () {
      final channels = NotificationModule.values
          .map((m) => NotificationPlanner.channelIdForModule(m))
          .toSet();
      final sounds = NotificationModule.values
          .map(NotificationPlanner.rawSoundNameForModule)
          .toSet();
      expect(channels.length, 4);
      expect(sounds.length, 4);
      expect(
        NotificationPlanner.channelIdForModule(
          NotificationModule.expense,
          soundEnabled: false,
          vibrationEnabled: true,
        ),
        'track_mate_expense_v2_mv',
      );
    });
  });

  group('Notification preferences & settings UI', () {
    test('persists preferences including sound & vibration across reloads',
        () async {
      SharedPreferences.setMockInitialValues({});
      final initial = await NotificationService.instance.loadPreferences();
      expect(initial.masterEnabled, isTrue);
      expect(initial.soundEnabled, isTrue);
      expect(initial.vibrationEnabled, isTrue);

      await NotificationService.instance.savePreferences(
        initial.copyWith(
          diaryEnabled: false,
          notesEnabled: false,
          soundEnabled: false,
          vibrationEnabled: false,
          personalReminderSound: 'reminder_chime',
        ),
      );

      final reloaded = await NotificationService.instance.loadPreferences();
      expect(reloaded.masterEnabled, isTrue);
      expect(reloaded.expenseEnabled, isTrue);
      expect(reloaded.workoutEnabled, isTrue);
      expect(reloaded.diaryEnabled, isFalse);
      expect(reloaded.notesEnabled, isFalse);
      expect(reloaded.soundEnabled, isFalse);
      expect(reloaded.vibrationEnabled, isFalse);
      expect(reloaded.personalReminderSound, 'reminder_chime');
    });

    testWidgets(
        'NotificationSettingsPage renders switches, test buttons & troubleshooting',
        (tester) async {
      SharedPreferences.setMockInitialValues({});

      await tester.pumpWidget(
        MultiRepositoryProvider(
          providers: [
            RepositoryProvider<ExpenseRepository>.value(
              value: _StubExpenseRepo(),
            ),
            RepositoryProvider<WorkoutRepository>.value(
              value: _StubWorkoutRepo(),
            ),
            RepositoryProvider<DiaryRepository>.value(
              value: _StubDiaryRepo(),
            ),
            RepositoryProvider<NoteRepository>.value(
              value: _StubNoteRepo(),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            darkTheme: AppTheme.dark(),
            themeMode: ThemeMode.dark,
            home: const NotificationSettingsPage(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Daily Smart Reminders'), findsOneWidget);
      expect(find.text('Expense Tracker'), findsOneWidget);
      expect(find.text('Workout Tracker'), findsOneWidget);
      expect(find.text('Personal Diary'), findsOneWidget);
      expect(find.text('Quick Notes'), findsOneWidget);
      expect(find.text('Notification Sound'), findsOneWidget);
      expect(find.text('Vibration'), findsOneWidget);
      expect(find.text('Personal Reminder Sound'), findsOneWidget);
      expect(find.text('Reminder Bell (Default)'), findsOneWidget);
      expect(find.text('Soft Chime'), findsOneWidget);
      expect(find.text('Expense Tracker • 9:00 AM'), findsOneWidget);
      expect(find.text('Workout Tracker • 10:00 AM'), findsOneWidget);
      expect(find.text('Personal Diary • 11:00 AM'), findsOneWidget);
      expect(find.text('Quick Notes • 12:00 PM'), findsOneWidget);
      expect(find.text('Test Expense'), findsOneWidget);
      expect(find.text('Test Workout'), findsOneWidget);
      expect(find.text('Test Diary'), findsOneWidget);
      expect(find.text('Test Notes'), findsOneWidget);
      expect(find.text('Device & Battery Troubleshooting'), findsOneWidget);
    });

    test('personalReminderNotifyAt schedules 10 min before or at reminder time when <10 min away',
        () {
      final scheduled = DateTime(2026, 12, 2, 10, 30);
      final moreThanTenMinBefore = DateTime(2026, 12, 2, 10, 15);
      final lessThanTenMinBefore = DateTime(2026, 12, 2, 10, 22);
      final afterScheduled = DateTime(2026, 12, 2, 10, 31);

      expect(
        NotificationPlanner.personalReminderNotifyAt(
          scheduledAt: scheduled,
          now: moreThanTenMinBefore,
        ),
        DateTime(2026, 12, 2, 10, 20),
      );

      expect(
        NotificationPlanner.personalReminderNotifyAt(
          scheduledAt: scheduled,
          now: lessThanTenMinBefore,
        ),
        DateTime(2026, 12, 2, 10, 30),
      );

      expect(
        NotificationPlanner.personalReminderNotifyAt(
          scheduledAt: DateTime(2026, 12, 2, 9, 57),
          now: DateTime(2026, 12, 2, 9, 56),
        ),
        DateTime(2026, 12, 2, 9, 57),
      );

      expect(
        NotificationPlanner.personalReminderNotifyAt(
          scheduledAt: scheduled,
          now: afterScheduled,
        ),
        isNull,
      );
      expect(
        NotificationPlanner.personalReminderNotifyAt(
          scheduledAt: scheduled,
          now: moreThanTenMinBefore,
          isCompleted: true,
        ),
        isNull,
      );
    });
  });
}
