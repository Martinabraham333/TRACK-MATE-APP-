import 'dart:async';
import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:track_mate/DATABASE.dart';
import 'package:track_mate/PROFILE/MODELS/profile_model.dart';

class ProfileController extends ChangeNotifier {
  UserProfile _profile;
  StreamSubscription<User?>? _authSub;
  String? _loadedUid;

  ProfileController([UserProfile initial = const UserProfile()])
      : _profile = initial {
    _authSub = FirebaseAuth.instance.authStateChanges().listen((user) {
      if (user == null) {
        _loadedUid = null;
        if (_profile.hasCustomName ||
            _profile.setupCompleted ||
            _profile.photoBase64 != null) {
          _profile = const UserProfile();
          notifyListeners();
        }
      } else if (user.uid != _loadedUid) {
        reloadFromStorage();
      }
    });
  }

  UserProfile get profile => _profile;

  @override
  void dispose() {
    _authSub?.cancel();
    super.dispose();
  }

  static Future<ProfileController> load() async {
    final controller = ProfileController();
    await controller.reloadFromStorage();
    return controller;
  }

  Future<void> saveProfile(UserProfile updated) async {
    final completed = updated.copyWith(setupCompleted: true);
    _profile = completed;
    notifyListeners();

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      throw StateError('No authenticated user signed in.');
    }

    final trimmedFull = completed.fullName.trim();
    final trimmedNick = completed.nickname.trim();
    final resolvedDisplay = trimmedFull.isNotEmpty
        ? trimmedFull
        : (trimmedNick.isNotEmpty ? trimmedNick : (user.displayName ?? ''));

    final payload = <String, dynamic>{
      'uid': user.uid,
      'email': user.email ?? '',
      'nickname': trimmedNick,
      'fullName': trimmedFull,
      'displayName': resolvedDisplay,
      'bio': completed.bio.trim(),
      'setupCompleted': true,
      'photoBase64': (completed.photoBase64 != null &&
              completed.photoBase64!.isNotEmpty)
          ? completed.photoBase64
          : FieldValue.delete(),
      'avatarPreset': (completed.avatarPreset != null &&
              completed.avatarPreset!.isNotEmpty)
          ? completed.avatarPreset
          : FieldValue.delete(),
      'updatedAt': DateTime.now().toIso8601String(),
    };

    await FirebaseDatabaseService.instance.firestore
        .collection('users')
        .doc(user.uid)
        .set(payload, SetOptions(merge: true));

    _loadedUid = user.uid;

    if (trimmedFull.isNotEmpty && trimmedFull != (user.displayName ?? '')) {
      try {
        await user.updateDisplayName(trimmedFull);
      } catch (_) {}
    }
  }

  Future<void> reloadFromStorage() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      _loadedUid = null;
      _profile = const UserProfile();
      notifyListeners();
      return;
    }

    _loadedUid = user.uid;
    try {
      final snap = await FirebaseDatabaseService.instance.firestore
          .collection('users')
          .doc(user.uid)
          .get()
          .timeout(const Duration(seconds: 6));

      if (snap.exists && snap.data() != null) {
        var loaded = UserProfile.fromMap(snap.data()!);
        if (loaded.fullName.isEmpty &&
            (user.displayName?.trim().isNotEmpty ?? false)) {
          loaded = loaded.copyWith(fullName: user.displayName!.trim());
        }
        _profile = loaded;
      } else {
        _profile = UserProfile(
          fullName: user.displayName?.trim() ?? '',
        );
      }
    } catch (_) {
      // Keep current profile or fallback to FirebaseAuth displayName if offline.
      if (!_profile.hasCustomName &&
          (user.displayName?.trim().isNotEmpty ?? false)) {
        _profile = UserProfile(fullName: user.displayName!.trim());
      }
    }
    notifyListeners();
  }

  Future<void> markSetupSkipped() async {
    await saveProfile(_profile.copyWith(setupCompleted: true));
  }

  /// Reads the picked image bytes and encodes them as base64 so the photo is
  /// stored directly in Firebase Firestore without local file dependencies.
  Future<String?> encodePickedImage(XFile picked) async {
    final bytes = await picked.readAsBytes();
    if (bytes.isEmpty) return null;
    return base64Encode(bytes);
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
