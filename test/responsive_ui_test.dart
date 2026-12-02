import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:track_mate/CONSTANTS.dart';
import 'package:track_mate/DASHBOARD/main_dashboard.dart';
import 'package:track_mate/DIARY/REPOSITORIES/diary_repository.dart';
import 'package:track_mate/DIARY/SERVICES/diary_crypto_service.dart';
import 'package:track_mate/EXPENSE%20TRACKING/BLOC/EXPENSE_BLOC/expense_bloc.dart';
import 'package:track_mate/EXPENSE%20TRACKING/MODELS/expense_model.dart';
import 'package:track_mate/EXPENSE%20TRACKING/REPOSITORIES/expense_repository.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/fintech_ui.dart';
import 'package:track_mate/NOTES/BLOC/note_bloc.dart';
import 'package:track_mate/NOTES/MODELS/note_model.dart';
import 'package:track_mate/NOTES/REPOSITORIES/note_repository.dart';
import 'package:track_mate/REMINDERS/BLOC/reminder_bloc.dart';
import 'package:track_mate/REMINDERS/MODELS/reminder_model.dart';
import 'package:track_mate/REMINDERS/REPOSITORIES/reminder_repository.dart';
import 'package:track_mate/WORKOUT%20TRACKING/BLOC/workout_bloc.dart';
import 'package:track_mate/WORKOUT%20TRACKING/MODELS/workout_model.dart';
import 'package:track_mate/WORKOUT%20TRACKING/REPOSITORIES/workout_repository.dart';

class _FakeExpenseRepository extends ExpenseRepository {
  @override
  Future<List<ExpenseModel>> fetchExpense() async => [];

  @override
  Future<double> monthlyExpense(Month, Year) async => 0.0;

  @override
  Future<double> dayExpense(day) async => 250.0;
}

class _FakeWorkoutRepository extends WorkoutRepository {
  @override
  Future<List<WorkoutModel>> fetchWorkouts() async => [];

  @override
  Future<List<WorkoutLogModel>> fetchAllLogs() async => [];
}

class _FakeDiaryRepository extends DiaryRepository {
  _FakeDiaryRepository() : super(DiaryCryptoService());

  @override
  Future<bool> hasEntryForDate(String date) async => false;
}

class _FakeNoteRepository extends NoteRepository {
  @override
  Future<List<NoteModel>> fetchNotes() async => [];
}

class _FakeReminderRepository extends ReminderRepository {
  @override
  Future<List<ReminderModel>> fetchReminders() async => [];
}

Widget _buildTestApp({
  required ExpenseRepository expenseRepo,
  required WorkoutRepository workoutRepo,
  required DiaryRepository diaryRepo,
  required NoteRepository noteRepo,
  required ReminderRepository reminderRepo,
}) {
  return MultiRepositoryProvider(
    providers: [
      RepositoryProvider<ExpenseRepository>.value(value: expenseRepo),
      RepositoryProvider<WorkoutRepository>.value(value: workoutRepo),
      RepositoryProvider<DiaryRepository>.value(value: diaryRepo),
      RepositoryProvider<NoteRepository>.value(value: noteRepo),
      RepositoryProvider<ReminderRepository>.value(value: reminderRepo),
    ],
    child: MultiBlocProvider(
      providers: [
        BlocProvider(create: (_) => ExpenseBloc(expenseRepo)),
        BlocProvider(create: (_) => WorkoutBloc(workoutRepo)),
        BlocProvider(create: (_) => NoteBloc(noteRepo)),
        BlocProvider(create: (_) => ReminderBloc(reminderRepo)),
      ],
      child: ThemeProvider(
        controller: ThemeController(ThemeMode.light),
        child: MaterialApp(
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          themeMode: ThemeMode.light,
          home: const MainDashboard(),
        ),
      ),
    ),
  );
}

void main() {
  group('AppResponsive breakpoints', () {
    test('classifies small phone, standard phone, and tablet widths', () {
      expect(AppResponsive.isSmallPhone(320), isTrue);
      expect(AppResponsive.isSmallPhone(390), isFalse);
      expect(AppResponsive.isTablet(390), isFalse);
      expect(AppResponsive.isTablet(800), isTrue);
      expect(AppResponsive.contentMaxWidth(800), 760);
      expect(AppResponsive.dialogWidth(320), closeTo(281.6, 0.1));
      expect(AppResponsive.dialogWidth(800), 440.0);
    });
  });

  group('MainDashboard multi-viewport responsiveness', () {
    for (final entry in <String, Size>{
      'small phone (320x568)': const Size(320, 568),
      'standard phone (390x844)': const Size(390, 844),
      'tablet (800x1280)': const Size(800, 1280),
    }.entries) {
      testWidgets('renders all 4 tracker cards without overflow on ${entry.key}',
          (tester) async {
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = entry.value;

        await tester.pumpWidget(
          _buildTestApp(
            expenseRepo: _FakeExpenseRepository(),
            workoutRepo: _FakeWorkoutRepository(),
            diaryRepo: _FakeDiaryRepository(),
            noteRepo: _FakeNoteRepository(),
            reminderRepo: _FakeReminderRepository(),
          ),
        );
        await tester.pump(const Duration(seconds: 4));
        await tester.pump(const Duration(seconds: 4));
        await tester.pump(const Duration(seconds: 4));
        await tester.pumpAndSettle();

        expect(find.text("Today's Snapshot"), findsOneWidget);
        expect(find.text('Your Trackers'), findsOneWidget);
        expect(find.text('Expense Tracker'), findsOneWidget);
        expect(find.text('Workout Tracker'), findsOneWidget);
        expect(find.text('Personal Diary'), findsOneWidget);
        expect(find.text('Quick Notes'), findsOneWidget);
        expect(find.text('Reminders'), findsOneWidget);
        expect(find.text('Add'), findsNWidgets(2));

        // Open drawer and verify no RenderFlex overflow inside DrawerWidget
        await tester.tap(find.byIcon(Icons.menu_rounded));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));
        expect(find.text('Profile'), findsOneWidget);
        expect(find.text('Notifications & Reminders'), findsOneWidget);
      });
    }
  });
}
