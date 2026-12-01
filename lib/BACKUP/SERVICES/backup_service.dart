import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:googleapis/drive/v3.dart' as drive;
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';
import 'package:track_mate/BACKUP/MODELS/backup_models.dart';
import 'package:track_mate/DATABASE.dart';

class _GoogleAuthClient extends http.BaseClient {
  final Map<String, String> _headers;
  final http.Client _inner = http.Client();

  _GoogleAuthClient(this._headers);

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    request.headers.addAll(_headers);
    return _inner.send(request);
  }

  @override
  void close() {
    _inner.close();
    super.close();
  }
}

class GoogleDriveBackupInfo {
  final BackupPayload payload;
  final DateTime? modifiedTime;

  const GoogleDriveBackupInfo({
    required this.payload,
    this.modifiedTime,
  });
}

class BackupService {
  BackupService._();

  static final BackupService instance = BackupService._();

  static const _keyGoogleConnected = 'backup_google_connected';
  static const _keyGoogleEmail = 'backup_google_email';
  static const _keyGoogleName = 'backup_google_name';
  static const _keyAutoBackup = 'backup_auto_enabled';
  static const _keyLastBackupAt = 'backup_last_at';
  static const _keyLastBackupSource = 'backup_last_source';
  static const _keyWelcomeCompleted = 'backup_welcome_completed';

  static const String driveBackupFileName = 'track_mate_backup.json';
  static const String _googleServerClientId = String.fromEnvironment(
    'GOOGLE_SERVER_CLIENT_ID',
    defaultValue:
        '1041056356389-afqlskbt3ffrgaoff04p9sfvf9ugce99.apps.googleusercontent.com',
  );

  bool _googleSignInInitialized = false;
  bool _autoBackupInProgress = false;

  Future<BackupSettings> loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    final lastIso = prefs.getString(_keyLastBackupAt);
    return BackupSettings(
      googleConnected: prefs.getBool(_keyGoogleConnected) ?? false,
      googleEmail: prefs.getString(_keyGoogleEmail),
      googleDisplayName: prefs.getString(_keyGoogleName),
      autoBackupEnabled: prefs.getBool(_keyAutoBackup) ?? false,
      lastBackupAt: lastIso != null ? DateTime.tryParse(lastIso) : null,
      lastBackupSource: prefs.getString(_keyLastBackupSource),
    );
  }

  Future<void> saveSettings(BackupSettings settings) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyGoogleConnected, settings.googleConnected);
    if (settings.googleEmail != null) {
      await prefs.setString(_keyGoogleEmail, settings.googleEmail!);
    } else {
      await prefs.remove(_keyGoogleEmail);
    }
    if (settings.googleDisplayName != null) {
      await prefs.setString(_keyGoogleName, settings.googleDisplayName!);
    } else {
      await prefs.remove(_keyGoogleName);
    }
    await prefs.setBool(_keyAutoBackup, settings.autoBackupEnabled);
    if (settings.lastBackupAt != null) {
      await prefs.setString(
        _keyLastBackupAt,
        settings.lastBackupAt!.toIso8601String(),
      );
    } else {
      await prefs.remove(_keyLastBackupAt);
    }
    if (settings.lastBackupSource != null) {
      await prefs.setString(_keyLastBackupSource, settings.lastBackupSource!);
    } else {
      await prefs.remove(_keyLastBackupSource);
    }
  }

  Future<bool> isWelcomeRestoreCompleted() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_keyWelcomeCompleted) ?? false;
  }

  Future<void> markWelcomeRestoreCompleted() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyWelcomeCompleted, true);
  }

  Future<BackupPayload> exportDatabasePayload({Database? database}) async {
    final targetDb = database ?? db;
    final tables = <String, List<Map<String, dynamic>>>{};
    for (final table in BackupPayload.tableOrder) {
      final rows = await targetDb.query(table);
      tables[table] = rows.map((r) => Map<String, dynamic>.from(r)).toList();
    }
    return BackupPayload(
      schemaVersion: BackupPayload.currentSchemaVersion,
      dbVersion: BackupPayload.currentDbVersion,
      exportedAt: DateTime.now(),
      tables: tables,
    );
  }

  /// Atomically replaces all table contents with [payload] inside a single
  /// SQLite transaction. Existing data is never modified if validation fails.
  Future<void> restoreDatabasePayload(
    BackupPayload payload, {
    Database? database,
  }) async {
    final targetDb = database ?? db;
    await targetDb.transaction((txn) async {
      await txn.execute('PRAGMA foreign_keys = OFF');
      try {
        for (final table in BackupPayload.tableOrder.reversed) {
          await txn.delete(table);
        }
        for (final table in BackupPayload.tableOrder) {
          final rows = payload.tables[table] ?? const [];
          for (final row in rows) {
            await txn.insert(
              table,
              row,
              conflictAlgorithm: ConflictAlgorithm.replace,
            );
          }
        }
      } finally {
        await txn.execute('PRAGMA foreign_keys = ON');
      }
    });
  }

  Future<String?> exportLocalBackup() async {
    final payload = await exportDatabasePayload();
    final bytes = Uint8List.fromList(utf8.encode(payload.toJsonString()));
    final stamp = DateFormat('yyyy-MM-dd_HH-mm').format(DateTime.now());
    final savedUri = await FilePicker.saveFile(
      dialogTitle: 'Export Track Mate Backup',
      fileName: 'track_mate_backup_$stamp.json',
      type: FileType.custom,
      allowedExtensions: const ['json'],
      bytes: bytes,
    );
    if (savedUri == null) {
      return null;
    }

    final current = await loadSettings();
    await saveSettings(
      current.copyWith(
        lastBackupAt: DateTime.now(),
        lastBackupSource: 'local',
      ),
    );
    return savedUri.toString();
  }

  Future<BackupPayload?> pickLocalBackup() async {
    final files = await FilePicker.pickFiles(
      dialogTitle: 'Select Track Mate Backup File',
      type: FileType.custom,
      allowedExtensions: const ['json'],
    );
    if (files.isEmpty) {
      return null;
    }

    final file = files.first;
    final bytes = await file.readAsBytes();
    if (bytes.isEmpty) {
      throw const FormatException('Selected backup file is empty.');
    }
    return BackupPayload.fromJsonString(utf8.decode(bytes));
  }

  Future<void> _ensureGoogleSignInInitialized() async {
    if (_googleSignInInitialized) return;
    try {
      await GoogleSignIn.instance.initialize(
        serverClientId:
            _googleServerClientId.isEmpty ? null : _googleServerClientId,
      );
      _googleSignInInitialized = true;
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.clientConfigurationError) {
        throw StateError(
          'Google Drive Sign-In is not configured yet for this app. '
          'Add your Google Cloud Web OAuth Client ID (GOOGLE_SERVER_CLIENT_ID) '
          'and register package com.example.track_mate with your SHA-1 in Google Cloud Console. '
          'You can use Export Local / Import Local in the meantime.',
        );
      }
      rethrow;
    }
  }

  Future<BackupSettings> connectGoogleAccount() async {
    await _ensureGoogleSignInInitialized();
    final account = await GoogleSignIn.instance.authenticate(
      scopeHint: const [drive.DriveApi.driveAppdataScope],
    );
    await account.authorizationClient.authorizeScopes(
      const [drive.DriveApi.driveAppdataScope],
    );

    final current = await loadSettings();
    final updated = current.copyWith(
      googleConnected: true,
      googleEmail: account.email,
      googleDisplayName: account.displayName ?? account.email,
    );
    await saveSettings(updated);
    return updated;
  }

  Future<BackupSettings> disconnectGoogleAccount() async {
    try {
      await _ensureGoogleSignInInitialized();
      await GoogleSignIn.instance.disconnect();
    } catch (_) {}

    final current = await loadSettings();
    final updated = current.copyWith(
      googleConnected: false,
      clearGoogleAccount: true,
      autoBackupEnabled: false,
    );
    await saveSettings(updated);
    return updated;
  }

  Future<drive.DriveApi> _getDriveApi({required bool interactive}) async {
    await _ensureGoogleSignInInitialized();
    GoogleSignInAccount? account =
        await GoogleSignIn.instance.attemptLightweightAuthentication();
    if (account == null && interactive) {
      account = await GoogleSignIn.instance.authenticate(
        scopeHint: const [drive.DriveApi.driveAppdataScope],
      );
    }
    if (account == null) {
      throw StateError('Google account is not signed in.');
    }

    Map<String, String>? headers = await account.authorizationClient
        .authorizationHeaders(const [drive.DriveApi.driveAppdataScope]);
    if (headers == null && interactive) {
      await account.authorizationClient.authorizeScopes(
        const [drive.DriveApi.driveAppdataScope],
      );
      headers = await account.authorizationClient
          .authorizationHeaders(const [drive.DriveApi.driveAppdataScope]);
    }
    if (headers == null) {
      throw StateError('Google Drive permission was not granted.');
    }

    return drive.DriveApi(_GoogleAuthClient(headers));
  }

  Future<DateTime> backupNowToGoogleDrive({bool interactive = true}) async {
    final settings = await loadSettings();
    if (!settings.googleConnected && !interactive) {
      throw StateError('Google account is not connected.');
    }

    final driveApi = await _getDriveApi(interactive: interactive);
    final payload = await exportDatabasePayload();
    final bytes = utf8.encode(payload.toJsonString());
    final media = drive.Media(Stream.value(bytes), bytes.length);

    final existing = await driveApi.files.list(
      spaces: 'appDataFolder',
      q: "name = '$driveBackupFileName' and trashed = false",
      $fields: 'files(id, name, modifiedTime)',
    );

    final fileId = existing.files?.isNotEmpty == true
        ? existing.files!.first.id
        : null;

    if (fileId != null) {
      await driveApi.files.update(
        drive.File()..name = driveBackupFileName,
        fileId,
        uploadMedia: media,
      );
    } else {
      await driveApi.files.create(
        drive.File()
          ..name = driveBackupFileName
          ..parents = ['appDataFolder'],
        uploadMedia: media,
      );
    }

    final now = DateTime.now();
    await saveSettings(
      settings.copyWith(
        googleConnected: true,
        lastBackupAt: now,
        lastBackupSource: 'google_drive',
      ),
    );
    return now;
  }

  Future<GoogleDriveBackupInfo?> fetchGoogleDriveBackup({
    bool interactive = true,
  }) async {
    final driveApi = await _getDriveApi(interactive: interactive);
    final list = await driveApi.files.list(
      spaces: 'appDataFolder',
      q: "name = '$driveBackupFileName' and trashed = false",
      $fields: 'files(id, name, modifiedTime)',
    );

    if (list.files == null || list.files!.isEmpty) {
      return null;
    }

    final targetFile = list.files!.first;
    final fileId = targetFile.id;
    if (fileId == null) return null;

    final media = await driveApi.files.get(
      fileId,
      downloadOptions: drive.DownloadOptions.fullMedia,
    ) as drive.Media;

    final chunks = <int>[];
    await for (final chunk in media.stream) {
      chunks.addAll(chunk);
    }

    final payload = BackupPayload.fromJsonString(utf8.decode(chunks));
    return GoogleDriveBackupInfo(
      payload: payload,
      modifiedTime: targetFile.modifiedTime?.toLocal(),
    );
  }

  /// Runs a quiet automatic backup ONLY when the user has explicitly connected
  /// Google Drive AND enabled the Automatic Backup toggle.
  Future<void> maybeRunAutoBackup() async {
    if (_autoBackupInProgress) return;
    _autoBackupInProgress = true;
    try {
      final settings = await loadSettings();
      if (!settings.googleConnected || !settings.autoBackupEnabled) {
        return;
      }
      if (settings.lastBackupAt != null &&
          DateTime.now().difference(settings.lastBackupAt!) <
              const Duration(hours: 12)) {
        return;
      }
      await backupNowToGoogleDrive(interactive: false);
    } catch (e) {
      debugPrint('Auto backup skipped: $e');
    } finally {
      _autoBackupInProgress = false;
    }
  }
}
