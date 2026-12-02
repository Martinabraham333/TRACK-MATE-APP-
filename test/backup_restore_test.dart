import 'dart:convert';
import 'dart:typed_data';
import 'package:archive/archive.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:track_mate/BACKUP/SCREENS/backup_restore_page.dart';
import 'package:track_mate/BACKUP/SCREENS/welcome_restore_page.dart';
import 'package:track_mate/BACKUP/SERVICES/backup_preferences_service.dart';
import 'package:track_mate/BACKUP/SERVICES/database_backup_manager.dart';
import 'package:track_mate/CONSTANTS.dart';
import 'package:track_mate/DIARY/SERVICES/diary_crypto_service.dart';

void main() {
  group('BackupPreferencesService defaults & persistence', () {
    test('defaults and persists local auto-backup and last backup metadata',
        () async {
      SharedPreferences.setMockInitialValues({});

      final initial = await BackupPreferencesService.instance.load();
      expect(initial.autoLocalBackupEnabled, isTrue);
      expect(initial.localBackupFolderUri, isNull);
      expect(initial.lastBackupAt, isNull);
      expect(initial.lastBackupSource, isNull);
      expect(initial.restorePromptHandled, isFalse);

      await BackupPreferencesService.instance.save(
        initial.copyWith(
          autoLocalBackupEnabled: false,
          localBackupFolderUri: 'content://tree/123',
          localBackupFolderLabel: 'Download/TrackMate',
          lastLocalBackupChecksum: 'abc123',
        ),
      );
      await BackupPreferencesService.instance.markLastBackup('Phone Storage');
      await BackupPreferencesService.instance.markRestorePromptHandled();

      final reloaded = await BackupPreferencesService.instance.load();
      expect(reloaded.autoLocalBackupEnabled, isFalse);
      expect(reloaded.localBackupFolderUri, 'content://tree/123');
      expect(reloaded.localBackupFolderLabel, 'Download/TrackMate');
      expect(reloaded.lastLocalBackupChecksum, 'abc123');
      expect(reloaded.lastBackupSource, 'Phone Storage');
      expect(reloaded.lastBackupAt, isNotNull);
      expect(reloaded.restorePromptHandled, isTrue);
    });
  });

  group('DatabaseBackupManager validation', () {
    test('rejects empty, corrupted, and checksum-mismatched backup files',
        () async {
      final emptyRes =
          await DatabaseBackupManager.instance.validateBackupBytes(Uint8List(0));
      expect(emptyRes.isValid, isFalse);

      final invalidRes = await DatabaseBackupManager.instance
          .validateBackupBytes(Uint8List.fromList([1, 2, 3, 4, 5]));
      expect(invalidRes.isValid, isFalse);

      // Build a ZIP with valid SQLite header but wrong SHA-256 checksum
      final fakeDb = Uint8List.fromList([
        ...utf8.encode('SQLite format 3\x00'),
        1,
        2,
        3,
      ]);
      final metaBytes = utf8.encode(jsonEncode({
        'appName': 'Track Mate',
        'schemaVersion': 5,
        'createdAt': '2026-12-02T09:00:00',
        'tableCounts': {'EXPENSE': 1},
        'checksumSha256': '0000badchecksum',
      }));
      final archive = Archive()
        ..addFile(ArchiveFile('metadata.json', metaBytes.length, metaBytes))
        ..addFile(ArchiveFile('trackmate.db', fakeDb.length, fakeDb));
      final zipBytes = Uint8List.fromList(
        ZipEncoder().encode(archive) ?? const <int>[],
      );

      final badChecksumRes =
          await DatabaseBackupManager.instance.validateBackupBytes(zipBytes);
      expect(badChecksumRes.isValid, isFalse);
      expect(badChecksumRes.errorMessage, contains('checksum'));
    });

    test('DiaryCryptoService recovery bundle unlocks restored entries with passcode',
        () async {
      final store1 = InMemoryDiaryKeyStore();
      final crypto1 = DiaryCryptoService(store1);
      await crypto1.setupPasscode('4321');
      final encrypted = await crypto1.encryptText('Secret diary entry');
      final recovery = await crypto1.exportRecoveryBundle();
      expect(recovery, isNotNull);

      // Simulate fresh device / reinstall
      final store2 = InMemoryDiaryKeyStore();
      final crypto2 = DiaryCryptoService(store2);
      await crypto2.importRecoveryBundle(recovery!);
      expect(await crypto2.hasPasscode(), isTrue);
      expect(await crypto2.verifyAndUnlock('0000'), isFalse);
      expect(await crypto2.verifyAndUnlock('4321'), isTrue);

      final decrypted = await crypto2.decryptPayload(encrypted);
      expect(decrypted, 'Secret diary entry');
    });
  });

  group('BackupRestorePage & WelcomeRestorePage UI', () {
    testWidgets('BackupRestorePage renders Phone Storage backup controls',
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
      expect(find.text('Google Drive Backup'), findsNothing);
      expect(find.text('Automatic Local Backup'), findsOneWidget);
      expect(find.text('Auto-Backup on Database Changes'), findsOneWidget);
      expect(find.text('Select Folder'), findsOneWidget);
      expect(find.text('Update Now'), findsOneWidget);
      expect(find.text('Phone Storage Backup'), findsOneWidget);
      expect(find.text('Export to Phone Storage'), findsOneWidget);
      expect(find.text('Restore from Phone Storage'), findsOneWidget);
    });

    testWidgets('WelcomeRestorePage shows Welcome Back and Phone Storage option',
        (tester) async {
      SharedPreferences.setMockInitialValues({});

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          themeMode: ThemeMode.light,
          home: const WelcomeRestorePage(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Welcome Back!'), findsOneWidget);
      expect(
        find.text('Would you like to restore your previous Track Mate data?'),
        findsOneWidget,
      );
      expect(find.text('Restore from Google Drive'), findsNothing);
      expect(find.text('Restore from Phone Storage'), findsOneWidget);
      expect(find.text('Start Fresh'), findsOneWidget);
    });
  });
}
