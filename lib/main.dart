import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:track_mate/CONSTANTS.dart';
import 'package:track_mate/DATABASE.dart';
import 'package:track_mate/EXPENSE%20TRACKING/BLOC/BUDGET_BLOC/budget_bloc.dart';
import 'package:track_mate/EXPENSE%20TRACKING/BLOC/CATEGORY_BLOC/category_bloc.dart';
import 'package:track_mate/EXPENSE%20TRACKING/BLOC/EXPENSE_BLOC/expense_bloc.dart';
import 'package:track_mate/EXPENSE%20TRACKING/REPOSITORIES/budget_repository.dart';
import 'package:track_mate/EXPENSE%20TRACKING/REPOSITORIES/category_repository.dart';
import 'package:track_mate/EXPENSE%20TRACKING/REPOSITORIES/expense_repository.dart';
import 'package:track_mate/EXPENSE%20TRACKING/SCREENS/splash_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initDatabase();
  final themeController = await ThemeController.load();
  runApp(MyApp(themeController: themeController));
}

class MyApp extends StatelessWidget {
  final ThemeController? themeController;

  const MyApp({super.key, this.themeController});

  @override
  Widget build(BuildContext context) {
    final controller = themeController ?? ThemeController();
    return ThemeProvider(
      controller: controller,
      child: MultiBlocProvider(
        providers: [
          RepositoryProvider(create: (context) => CategoryRepository()),
          BlocProvider(
            create: (context) =>
                CategoryBloc(context.read<CategoryRepository>()),
          ),
          RepositoryProvider(create: (context) => ExpenseRepository()),
          BlocProvider(
            create: (context) =>
                ExpenseBloc(context.read<ExpenseRepository>()),
          ),
          RepositoryProvider(create: (context) => BudgetRepository()),
          BlocProvider(
            create: (context) => BudgetBloc(context.read<BudgetRepository>()),
          ),
        ],
        child: AnimatedBuilder(
          animation: controller,
          builder: (context, _) {
            return MaterialApp(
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
              home: const SplashScreen(),
            );
          },
        ),
      ),
    );
  }
}
