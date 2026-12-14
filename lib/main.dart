import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:track_mate/BACKUP/SERVICES/backup_preferences_service.dart';
import 'package:track_mate/CONSTANTS.dart';
import 'package:track_mate/DATABASE.dart';
import 'package:track_mate/DIARY/BLOC/diary_bloc.dart';
import 'package:track_mate/DIARY/REPOSITORIES/diary_repository.dart';
import 'package:track_mate/DIARY/SERVICES/diary_crypto_service.dart';
import 'package:track_mate/EXPENSE%20TRACKING/BLOC/ACCOUNT_BLOC/account_bloc.dart';
import 'package:track_mate/EXPENSE%20TRACKING/BLOC/BUDGET_BLOC/budget_bloc.dart';
import 'package:track_mate/EXPENSE%20TRACKING/BLOC/CATEGORY_BLOC/category_bloc.dart';
import 'package:track_mate/EXPENSE%20TRACKING/BLOC/EXPENSE_BLOC/expense_bloc.dart';
import 'package:track_mate/EXPENSE%20TRACKING/BLOC/INCOME_BLOC/income_bloc.dart';
import 'package:track_mate/EXPENSE%20TRACKING/REPOSITORIES/account_repository.dart';
import 'package:track_mate/EXPENSE%20TRACKING/REPOSITORIES/budget_repository.dart';
import 'package:track_mate/EXPENSE%20TRACKING/REPOSITORIES/category_repository.dart';
import 'package:track_mate/EXPENSE%20TRACKING/REPOSITORIES/expense_repository.dart';
import 'package:track_mate/EXPENSE%20TRACKING/REPOSITORIES/income_repository.dart';
import 'package:track_mate/EXPENSE%20TRACKING/SCREENS/splash_screen.dart';
import 'package:track_mate/NOTES/BLOC/note_bloc.dart';
import 'package:track_mate/NOTES/REPOSITORIES/note_repository.dart';
import 'package:track_mate/NOTIFICATIONS/SERVICES/notification_service.dart';
import 'package:track_mate/PROFILE/SERVICES/profile_controller.dart';
import 'package:track_mate/RECYCLE_BIN/BLOC/recycle_bin_bloc.dart';
import 'package:track_mate/RECYCLE_BIN/REPOSITORIES/recycle_bin_repository.dart';
import 'package:track_mate/REMINDERS/BLOC/reminder_bloc.dart';
import 'package:track_mate/REMINDERS/REPOSITORIES/reminder_repository.dart';
import 'package:track_mate/WORKOUT%20TRACKING/BLOC/workout_bloc.dart';
import 'package:track_mate/WORKOUT%20TRACKING/REPOSITORIES/workout_repository.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final dbExisted = await checkDatabaseExists();
  await initDatabase();
  await NotificationService.instance.initialize();
  final backupPrefs = await BackupPreferencesService.instance.load();
  final welcomeCompleted = backupPrefs.restorePromptHandled;
  final themeController = await ThemeController.load();
  final profileController = await ProfileController.load();
  runApp(MyApp(
    themeController: themeController,
    profileController: profileController,
    showRestoreWelcome: !dbExisted && !welcomeCompleted,
  ));
}

class MyApp extends StatelessWidget {
  final ThemeController? themeController;
  final ProfileController? profileController;
  final bool showRestoreWelcome;

  const MyApp({
    super.key,
    this.themeController,
    this.profileController,
    this.showRestoreWelcome = false,
  });

  @override
  Widget build(BuildContext context) {
    final controller = themeController ?? ThemeController();
    final profController = profileController ?? ProfileController();
    return ProfileProvider(
      controller: profController,
      child: ThemeProvider(
        controller: controller,
      child: MultiRepositoryProvider(
        providers: [
          RepositoryProvider(create: (context) => CategoryRepository()),
          RepositoryProvider(create: (context) => ExpenseRepository()),
          RepositoryProvider(create: (context) => IncomeRepository()),
          RepositoryProvider(create: (context) => AccountRepository()),
          RepositoryProvider(create: (context) => BudgetRepository()),
          RepositoryProvider(create: (context) => WorkoutRepository()),
          RepositoryProvider(create: (context) => NoteRepository()),
          RepositoryProvider(create: (context) => ReminderRepository()),
          RepositoryProvider(create: (context) => RecycleBinRepository()),
          RepositoryProvider(create: (context) => DiaryCryptoService()),
          RepositoryProvider(
            create: (context) =>
                DiaryRepository(context.read<DiaryCryptoService>()),
          ),
        ],
        child: MultiBlocProvider(
          providers: [
            BlocProvider(
              create: (context) =>
                  CategoryBloc(context.read<CategoryRepository>()),
            ),
            BlocProvider(
              create: (context) =>
                  ExpenseBloc(context.read<ExpenseRepository>()),
            ),
            BlocProvider(
              create: (context) =>
                  IncomeBloc(context.read<IncomeRepository>()),
            ),
            BlocProvider(
              create: (context) =>
                  AccountBloc(context.read<AccountRepository>()),
            ),
            BlocProvider(
              create: (context) =>
                  BudgetBloc(context.read<BudgetRepository>()),
            ),
            BlocProvider(
              create: (context) =>
                  WorkoutBloc(context.read<WorkoutRepository>()),
            ),
            BlocProvider(
              create: (context) => NoteBloc(context.read<NoteRepository>()),
            ),
            BlocProvider(
              create: (context) =>
                  ReminderBloc(context.read<ReminderRepository>()),
            ),
            BlocProvider(
              create: (context) => DiaryBloc(context.read<DiaryRepository>()),
            ),
            BlocProvider(
              create: (context) =>
                  RecycleBinBloc(context.read<RecycleBinRepository>()),
            ),
          ],
          child: AnimatedBuilder(
            animation: controller,
            builder: (context, _) {
              return MaterialApp(
                navigatorKey: NotificationService.instance.navigatorKey,
                debugShowCheckedModeBanner: false,
                title: 'Track Mate',
                theme: AppTheme.light(),
                darkTheme: AppTheme.dark(),
                themeMode: controller.themeMode,
                builder: (context, child) {
                  final brightness = Theme.of(context).brightness;
                  final colors = context.appColors;
                  SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle(
                    statusBarColor: Colors.transparent,
                    statusBarIconBrightness: brightness == Brightness.dark
                        ? Brightness.light
                        : Brightness.dark,
                    systemNavigationBarColor: colors.background,
                    systemNavigationBarIconBrightness:
                        brightness == Brightness.dark
                            ? Brightness.light
                            : Brightness.dark,
                  ));
                  return child ?? const SizedBox.shrink();
                },
                home: SplashScreen(showRestoreWelcome: showRestoreWelcome),
              );
            },
          ),
        ),
      ),
      ),
    );
  }
}
