import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:track_mate/CONSTANTS.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/fintech_ui.dart';

void main() {
  group('ThemeController & dual theme support', () {
    test('defaults to ThemeMode.system and persists changes across restarts',
        () async {
      SharedPreferences.setMockInitialValues({});

      final controller = await ThemeController.load();
      expect(controller.themeMode, ThemeMode.system);

      await controller.setThemeMode(ThemeMode.light);
      expect(controller.themeMode, ThemeMode.light);

      final reloadedLight = await ThemeController.load();
      expect(reloadedLight.themeMode, ThemeMode.light);

      await reloadedLight.setThemeMode(ThemeMode.dark);
      final reloadedDark = await ThemeController.load();
      expect(reloadedDark.themeMode, ThemeMode.dark);

      await reloadedDark.setThemeMode(ThemeMode.system);
      final reloadedSystem = await ThemeController.load();
      expect(reloadedSystem.themeMode, ThemeMode.system);
    });

    testWidgets('ThemeProvider updates FintechCard colors immediately on switch',
        (tester) async {
      final controller = ThemeController(ThemeMode.light);

      await tester.pumpWidget(
        ThemeProvider(
          controller: controller,
          child: AnimatedBuilder(
            animation: controller,
            builder: (context, _) {
              return MaterialApp(
                theme: AppTheme.light(),
                darkTheme: AppTheme.dark(),
                themeMode: controller.themeMode,
                home: const Scaffold(
                  body: FintechCard(child: Text('Theme Test')),
                ),
              );
            },
          ),
        ),
      );

      final lightContext = tester.element(find.text('Theme Test'));
      expect(lightContext.appColors.background, AppThemeColors.light.background);
      expect(lightContext.appColors.surface, AppThemeColors.light.surface);

      await controller.setThemeMode(ThemeMode.dark);
      await tester.pumpAndSettle();

      final darkContext = tester.element(find.text('Theme Test'));
      expect(darkContext.appColors.background, AppThemeColors.dark.background);
      expect(darkContext.appColors.surface, AppThemeColors.dark.surface);
      expect(darkContext.appColors.accent, const Color(0xFFE5B869));
    });

    testWidgets('ThemeMode.system follows device brightness automatically',
        (tester) async {
      final controller = ThemeController(ThemeMode.system);
      addTearDown(tester.binding.platformDispatcher.clearPlatformBrightnessTestValue);

      tester.binding.platformDispatcher.platformBrightnessTestValue =
          Brightness.light;

      await tester.pumpWidget(
        ThemeProvider(
          controller: controller,
          child: AnimatedBuilder(
            animation: controller,
            builder: (context, _) {
              return MaterialApp(
                theme: AppTheme.light(),
                darkTheme: AppTheme.dark(),
                themeMode: controller.themeMode,
                home: const Scaffold(
                  body: FintechCard(child: Text('System Mode')),
                ),
              );
            },
          ),
        ),
      );

      expect(
        tester.element(find.text('System Mode')).appColors.background,
        AppThemeColors.light.background,
      );

      tester.binding.platformDispatcher.platformBrightnessTestValue =
          Brightness.dark;
      await tester.pumpAndSettle();

      expect(
        tester.element(find.text('System Mode')).appColors.background,
        AppThemeColors.dark.background,
      );
      expect(
        tester.element(find.text('System Mode')).appColors.accent,
        const Color(0xFFE5B869),
      );
    });
  });
}
