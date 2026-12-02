import 'dart:io';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';
import 'package:track_mate/BACKUP/SERVICES/local_auto_backup_service.dart';
import 'package:track_mate/PROFILE/MODELS/profile_model.dart';

class ProfileController extends ChangeNotifier {
  static const _keyNickname = 'profile_nickname';
  static const _keyFullName = 'profile_full_name';
  static const _keyBio = 'profile_bio';
  static const _keyImagePath = 'profile_image_path';
  static const _keyAvatarPreset = 'profile_avatar_preset';
  static const _keySetupCompleted = 'profile_setup_completed';

  UserProfile _profile;

  ProfileController([UserProfile initial = const UserProfile()])
      : _profile = initial;

  UserProfile get profile => _profile;

  static Future<ProfileController> load() async {
    final prefs = await SharedPreferences.getInstance();
    final imagePath = prefs.getString(_keyImagePath);
    return ProfileController(
      UserProfile(
        nickname: prefs.getString(_keyNickname) ?? '',
        fullName: prefs.getString(_keyFullName) ?? '',
        bio: prefs.getString(_keyBio) ?? '',
        imagePath:
            (imagePath != null && imagePath.isNotEmpty) ? imagePath : null,
        avatarPreset: prefs.getString(_keyAvatarPreset),
        setupCompleted: prefs.getBool(_keySetupCompleted) ?? false,
      ),
    );
  }

  Future<void> saveProfile(UserProfile updated) async {
    _profile = updated.copyWith(setupCompleted: true);
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyNickname, _profile.nickname.trim());
    await prefs.setString(_keyFullName, _profile.fullName.trim());
    await prefs.setString(_keyBio, _profile.bio.trim());
    await prefs.setBool(_keySetupCompleted, true);

    if (_profile.imagePath != null && _profile.imagePath!.isNotEmpty) {
      await prefs.setString(_keyImagePath, _profile.imagePath!);
    } else {
      await prefs.remove(_keyImagePath);
    }

    if (_profile.avatarPreset != null && _profile.avatarPreset!.isNotEmpty) {
      await prefs.setString(_keyAvatarPreset, _profile.avatarPreset!);
    } else {
      await prefs.remove(_keyAvatarPreset);
    }
    LocalAutoBackupService.instance.notifyDatabaseChanged();
  }

  Future<void> reloadFromStorage() async {
    final prefs = await SharedPreferences.getInstance();
    final imagePath = prefs.getString(_keyImagePath);
    _profile = UserProfile(
      nickname: prefs.getString(_keyNickname) ?? '',
      fullName: prefs.getString(_keyFullName) ?? '',
      bio: prefs.getString(_keyBio) ?? '',
      imagePath: (imagePath != null && imagePath.isNotEmpty) ? imagePath : null,
      avatarPreset: prefs.getString(_keyAvatarPreset),
      setupCompleted: prefs.getBool(_keySetupCompleted) ?? false,
    );
    notifyListeners();
  }

  Future<void> markSetupSkipped() async {
    await saveProfile(_profile.copyWith(setupCompleted: true));
  }

  /// Copies a picked image into the app's persistent data directory so it
  /// survives OS temp cache cleanups and app restarts.
  Future<String> persistPickedImage(String sourcePath) async {
    final sourceFile = File(sourcePath);
    if (!await sourceFile.exists()) return sourcePath;

    final dbDir = await getDatabasesPath();
    final appDir = Directory(dbDir).parent;
    final ext = sourcePath.contains('.')
        ? sourcePath.split('.').last.toLowerCase()
        : 'jpg';
    final destPath =
        '${appDir.path}${Platform.pathSeparator}profile_avatar_${DateTime.now().millisecondsSinceEpoch}.$ext';

    // Remove previous copied avatar if present
    final oldPath = _profile.imagePath;
    if (oldPath != null && oldPath.isNotEmpty && oldPath != sourcePath) {
      try {
        final oldFile = File(oldPath);
        if (await oldFile.exists()) await oldFile.delete();
      } catch (_) {}
    }

    final copied = await sourceFile.copy(destPath);
    return copied.path;
  }
}

class ProfileProvider extends InheritedNotifier<ProfileController> {
  const ProfileProvider({
    super.key,
    required ProfileController controller,
    required super.child,
  }) : super(notifier: controller);

  static ProfileController of(BuildContext context) {
    final provider =
        context.dependOnInheritedWidgetOfExactType<ProfileProvider>();
    assert(provider != null, 'ProfileProvider not found in widget tree');
    return provider!.notifier!;
  }

  static ProfileController? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<ProfileProvider>()
        ?.notifier;
  }
}
