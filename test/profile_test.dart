import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:track_mate/CONSTANTS.dart';
import 'package:track_mate/PROFILE/MODELS/profile_model.dart';
import 'package:track_mate/PROFILE/SCREENS/profile_page.dart';
import 'package:track_mate/PROFILE/SERVICES/profile_controller.dart';
import 'package:track_mate/PROFILE/WIDGETS/profile_avatar.dart';

void main() {
  group('UserProfile & ProfileController persistence', () {
    test('provides friendly fallback names when details are empty', () {
      const empty = UserProfile();
      expect(empty.hasCustomName, isFalse);
      expect(empty.displayName, 'Track Mate User');
      expect(empty.greetingName, 'Friend');
      expect(empty.setupCompleted, isFalse);

      const withFullName = UserProfile(fullName: 'Alex Morgan');
      expect(withFullName.hasCustomName, isTrue);
      expect(withFullName.displayName, 'Alex Morgan');

      const withNick = UserProfile(nickname: 'Alex', fullName: 'Alex Morgan');
      expect(withNick.displayName, 'Alex');
      expect(withNick.greetingName, 'Alex');
    });

    test('persists profile fields and skip state across reloads', () async {
      SharedPreferences.setMockInitialValues({});

      final initial = await ProfileController.load();
      expect(initial.profile.setupCompleted, isFalse);
      expect(initial.profile.displayName, 'Track Mate User');

      await initial.markSetupSkipped();
      final afterSkip = await ProfileController.load();
      expect(afterSkip.profile.setupCompleted, isTrue);

      await afterSkip.saveProfile(
        const UserProfile(
          nickname: 'Sam',
          fullName: 'Sam Rivera',
          bio: 'Track daily spending',
          avatarPreset: 'violet',
        ),
      );

      final reloaded = await ProfileController.load();
      expect(reloaded.profile.nickname, 'Sam');
      expect(reloaded.profile.fullName, 'Sam Rivera');
      expect(reloaded.profile.bio, 'Track daily spending');
      expect(reloaded.profile.avatarPreset, 'violet');
      expect(reloaded.profile.setupCompleted, isTrue);
    });
  });

  group('ProfilePage & ProfileAvatar UI', () {
    testWidgets('onboarding mode shows Skip and saves optional nickname',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      final controller = await ProfileController.load();

      await tester.pumpWidget(
        ProfileProvider(
          controller: controller,
          child: MaterialApp(
            theme: AppTheme.light(),
            darkTheme: AppTheme.dark(),
            themeMode: ThemeMode.dark,
            home: const ProfilePage(isOnboarding: true),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Set Up Profile'), findsOneWidget);
      expect(find.text('Skip'), findsOneWidget);
      expect(find.text('Skip for now'), findsOneWidget);
      expect(find.text('Continue to Dashboard'), findsOneWidget);
      expect(find.byType(ProfileAvatar), findsOneWidget);
    });

    testWidgets('edit mode updates nickname and persists locally',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      final controller = await ProfileController.load();

      await tester.pumpWidget(
        ProfileProvider(
          controller: controller,
          child: MaterialApp(
            theme: AppTheme.light(),
            darkTheme: AppTheme.dark(),
            themeMode: ThemeMode.light,
            home: const ProfilePage(isOnboarding: false),
          ),
        ),
      );
      await tester.pump();

      await tester.enterText(find.byType(TextField).first, 'Jordan');
      await tester.ensureVisible(find.text('Save Profile'));
      await tester.pump();
      await tester.tap(find.text('Save Profile'));
      await tester.pump();

      expect(controller.profile.nickname, 'Jordan');
      expect(controller.profile.setupCompleted, isTrue);
    });
  });
}
