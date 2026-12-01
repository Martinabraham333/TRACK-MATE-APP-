import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:track_mate/BACKUP/MODELS/backup_models.dart';
import 'package:track_mate/BACKUP/SCREENS/backup_restore_page.dart';
import 'package:track_mate/BACKUP/SCREENS/welcome_restore_page.dart';
import 'package:track_mate/BACKUP/SERVICES/backup_service.dart';
import 'package:track_mate/CONSTANTS.dart';
import 'package:track_mate/EXPENSE%20TRACKING/MODELS/category_model.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/custom_alert_box.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/fintech_ui.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('BackupService & BackupPayload', () {
    test('defaults to disconnected Google Drive and auto-backup OFF', () async {
      SharedPreferences.setMockInitialValues({});
      final settings = await BackupService.instance.loadSettings();
      expect(settings.googleConnected, isFalse);
      expect(settings.autoBackupEnabled, isFalse);
      expect(settings.lastBackupAt, isNull);

      final updated = settings.copyWith(
        googleConnected: true,
        googleEmail: 'user@example.com',
        googleDisplayName: 'Test User',
        autoBackupEnabled: true,
        lastBackupAt: DateTime(2026, 12, 1, 22, 0),
        lastBackupSource: 'google_drive',
      );
      await BackupService.instance.saveSettings(updated);

      final reloaded = await BackupService.instance.loadSettings();
      expect(reloaded.googleConnected, isTrue);
      expect(reloaded.googleEmail, 'user@example.com');
      expect(reloaded.autoBackupEnabled, isTrue);
      expect(reloaded.lastBackupAt, DateTime(2026, 12, 1, 22, 0));
      expect(reloaded.lastBackupSource, 'google_drive');
    });

    test('serializes and validates BackupPayload JSON round-trip', () {
      final payload = BackupPayload(
        schemaVersion: BackupPayload.currentSchemaVersion,
        dbVersion: BackupPayload.currentDbVersion,
        exportedAt: DateTime(2026, 12, 1, 10, 30),
        tables: {
          'CATEGORY': [
            {'CATEG_ID': 1, 'CATEG_NAME': 'Food'},
          ],
          'EXPENSE': [
            {
              'EXPENSE_ID': 1,
              'AMOUNT': 250.0,
              'DATE': 'Dec 01 2026',
              'CATEG_ID': 1,
              'NOTE': 'Lunch',
            },
          ],
          'BUDGET': [],
          'WORKOUT': [],
          'WORKOUT_LOG': [],
          'DIARY_ENTRY': [],
          'QUICK_NOTE': [],
          'REMINDER': [],
        },
      );

      final parsed = BackupPayload.fromJsonString(payload.toJsonString());
      expect(parsed.schemaVersion, 1);
      expect(parsed.expenseCount, 1);
      expect(parsed.totalRecords, 2);
      expect(parsed.tables['EXPENSE']!.first['NOTE'], 'Lunch');

      expect(
        () => BackupPayload.fromJsonString('{"schemaVersion": 999}'),
        throwsFormatException,
      );
    });
  });

  group('Backup & Restore UI', () {
    testWidgets('BackupRestorePage shows optional Google Drive & local options',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          themeMode: ThemeMode.dark,
          home: const BackupRestorePage(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Backup & Restore'), findsOneWidget);
      expect(find.text('Last Successful Backup'), findsOneWidget);
      expect(find.text('No successful backup yet'), findsOneWidget);
      expect(find.text('Google Account Not Connected'), findsOneWidget);
      expect(find.text('Connect'), findsOneWidget);
      expect(find.text('Automatic Backup'), findsOneWidget);
      expect(find.text('Backup Now'), findsOneWidget);
      expect(find.text('Restore'), findsOneWidget);
      expect(find.text('Export Local'), findsOneWidget);
      expect(find.text('Import Local'), findsOneWidget);
    });

    testWidgets('WelcomeRestorePage displays all 3 restore/skip options',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          themeMode: ThemeMode.dark,
          home: const WelcomeRestorePage(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Welcome Back!'), findsOneWidget);
      expect(
        find.text('Would you like to restore your previous expenses?'),
        findsOneWidget,
      );
      expect(find.text('Restore from Google Drive'), findsOneWidget);
      expect(find.text('Import from Local Backup'), findsOneWidget);
      expect(find.text('Start Fresh'), findsOneWidget);
    });

    testWidgets('EmptyStateCard and CustomAlertBox render without layout errors',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark(),
          home: Scaffold(
            body: SizedBox(
              height: 220,
              child: const EmptyStateCard(
                icon: Icons.receipt_long_rounded,
                title: 'No Expenses Yet',
                subtitle: 'Add your first expense to get started.',
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('No Expenses Yet'), findsOneWidget);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark(),
          home: Scaffold(
            body: CustomAlertBox(
              title: 'Select Category',
              DataList: [
                CategoryModel(val1: '1', val2: 'Food'),
                CategoryModel(val1: '2', val2: 'Travel'),
              ],
              ontap: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Select Category'), findsOneWidget);
      expect(find.text('Food'), findsOneWidget);
    });
  });
}
