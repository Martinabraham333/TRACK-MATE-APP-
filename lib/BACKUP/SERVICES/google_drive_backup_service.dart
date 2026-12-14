import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:googleapis/drive/v3.dart' as drive;
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:track_mate/BACKUP/MODELS/backup_models.dart';
import 'package:track_mate/BACKUP/SERVICES/backup_preferences_service.dart';
import 'package:track_mate/BACKUP/SERVICES/database_backup_manager.dart';

class GoogleAuthClient extends http.BaseClient {
  final Map<String, String> _headers;
  final http.Client _client = http.Client();

  GoogleAuthClient(this._headers);

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    request.headers.addAll(_headers);
    return _client.send(request);
  }
}

class GoogleDriveBackupFile {
  final String id;
  final String name;
  final DateTime? modifiedTime;
  final int sizeBytes;

  const GoogleDriveBackupFile({
    required this.id,
    required this.name,
    this.modifiedTime,
    this.sizeBytes = 0,
  });
}

class GoogleDriveBackupService {
  GoogleDriveBackupService._();
  static final GoogleDriveBackupService instance =
      GoogleDriveBackupService._();

  static const String _backupFolderName = 'Track Mate Backups';

  final GoogleSignIn _googleSignIn = GoogleSignIn(
    scopes: <String>[drive.DriveApi.driveFileScope],
  );

  GoogleSignInAccount? get currentUser => _googleSignIn.currentUser;
  String? get currentUserEmail => _googleSignIn.currentUser?.email;

  Future<GoogleSignInAccount?> restorePreviousSignIn() async {
    try {
      return await _googleSignIn.signInSilently();
    } catch (_) {
      return null;
    }
  }

  Future<GoogleSignInAccount> signIn() async {
    try {
      final existing =
          _googleSignIn.currentUser ?? await _googleSignIn.signIn();
      if (existing == null) {
        throw const BackupException('Google Sign-In was cancelled.');
      }
      return existing;
    } on PlatformException catch (e, st) {
      debugPrint('GoogleDriveBackupService.signIn error: $e\n$st');
      if (e.code == 'channel-error') {
        throw const BackupException(
          'Google Sign-In plugin is not linked in this build. Please stop the app, run "flutter clean && flutter pub get", and rebuild.',
        );
      }
      rethrow;
    } catch (e, st) {
      debugPrint('GoogleDriveBackupService.signIn error: $e\n$st');
      rethrow;
    }
  }

  Future<void> signOut() async {
    try {
      await _googleSignIn.disconnect();
    } catch (_) {
      await _googleSignIn.signOut();
    }
  }

  Future<drive.DriveApi> _getDriveApi() async {
    final account = await signIn();
    final headers = await account.authHeaders;
    return drive.DriveApi(GoogleAuthClient(headers));
  }

  Future<String> _getOrCreateBackupFolderId(drive.DriveApi api) async {
    final found = await api.files.list(
      q: "mimeType = 'application/vnd.google-apps.folder' and name = '$_backupFolderName' and trashed = false",
      spaces: 'drive',
      $fields: 'files(id, name)',
      pageSize: 1,
    );
    final existing = found.files;
    if (existing != null && existing.isNotEmpty && existing.first.id != null) {
      return existing.first.id!;
    }

    final folder = drive.File()
      ..name = _backupFolderName
      ..mimeType = 'application/vnd.google-apps.folder';
    final created = await api.files.create(folder, $fields: 'id');
    if (created.id == null) {
      throw const BackupException('Unable to create Track Mate folder on Google Drive.');
    }
    return created.id!;
  }

  Future<GoogleDriveBackupFile> uploadBackupToDrive({
    String? customFileName,
  }) async {
    try {
      final api = await _getDriveApi();
      final folderId = await _getOrCreateBackupFolderId(api);
      final bundle =
          await DatabaseBackupManager.instance.createPortableBackupBundle();

      final timestamp = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
      final fileName =
          (customFileName != null && customFileName.trim().isNotEmpty)
              ? customFileName.trim()
              : 'track_mate_backup_$timestamp.${DatabaseBackupManager.backupFileExtension}';

      final driveFile = drive.File()
        ..name = fileName
        ..parents = <String>[folderId];

      final media = drive.Media(
        Stream<List<int>>.value(bundle.bytes),
        bundle.bytes.length,
      );

      final uploaded = await api.files.create(
        driveFile,
        uploadMedia: media,
        $fields: 'id, name, modifiedTime, size',
      );

      await BackupPreferencesService.instance.markLastBackup('Google Drive');

      return GoogleDriveBackupFile(
        id: uploaded.id ?? '',
        name: uploaded.name ?? fileName,
        modifiedTime: uploaded.modifiedTime,
        sizeBytes: int.tryParse(uploaded.size ?? '') ?? bundle.bytes.length,
      );
    } catch (e, st) {
      debugPrint('GoogleDriveBackupService.uploadBackupToDrive error: $e\n$st');
      rethrow;
    }
  }

  Future<List<GoogleDriveBackupFile>> listBackupFiles() async {
    final api = await _getDriveApi();
    final res = await api.files.list(
      q: "trashed = false and (name contains '.tmbk' or name contains '.db')",
      orderBy: 'modifiedTime desc',
      spaces: 'drive',
      $fields: 'files(id, name, modifiedTime, size)',
      pageSize: 50,
    );

    final files = res.files ?? const <drive.File>[];
    return files
        .where((f) => f.id != null && f.name != null)
        .map(
          (f) => GoogleDriveBackupFile(
            id: f.id!,
            name: f.name!,
            modifiedTime: f.modifiedTime,
            sizeBytes: int.tryParse(f.size ?? '') ?? 0,
          ),
        )
        .toList();
  }

  Future<Uint8List> downloadBackupBytes(String fileId) async {
    final api = await _getDriveApi();
    final response = await api.files.get(
      fileId,
      downloadOptions: drive.DownloadOptions.fullMedia,
    );
    if (response is! drive.Media) {
      throw const BackupException('Unable to download selected Google Drive file.');
    }
    final builder = BytesBuilder(copy: false);
    await for (final chunk in response.stream) {
      builder.add(chunk);
    }
    return builder.takeBytes();
  }
}
