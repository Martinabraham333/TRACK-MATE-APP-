import 'package:flutter/material.dart';

class AvatarPresetOption {
  final String key;
  final String label;
  final Color color;
  final IconData icon;

  const AvatarPresetOption({
    required this.key,
    required this.label,
    required this.color,
    required this.icon,
  });
}

const List<AvatarPresetOption> kAvatarPresets = [
  AvatarPresetOption(
    key: 'emerald',
    label: 'Emerald',
    color: Color(0xFF10B981),
    icon: Icons.person_rounded,
  ),
  AvatarPresetOption(
    key: 'blue',
    label: 'Ocean',
    color: Color(0xFF2563EB),
    icon: Icons.bolt_rounded,
  ),
  AvatarPresetOption(
    key: 'violet',
    label: 'Violet',
    color: Color(0xFF7C3AED),
    icon: Icons.auto_awesome_rounded,
  ),
  AvatarPresetOption(
    key: 'amber',
    label: 'Amber',
    color: Color(0xFFD97706),
    icon: Icons.wb_sunny_rounded,
  ),
  AvatarPresetOption(
    key: 'rose',
    label: 'Coral',
    color: Color(0xFFE11D48),
    icon: Icons.favorite_rounded,
  ),
];

class UserProfile {
  final String nickname;
  final String fullName;
  final String bio;
  final String? photoBase64;
  final String? avatarPreset;
  final bool setupCompleted;

  const UserProfile({
    this.nickname = '',
    this.fullName = '',
    this.bio = '',
    this.photoBase64,
    this.avatarPreset,
    this.setupCompleted = false,
  });

  factory UserProfile.fromMap(Map<String, dynamic> map) {
    final rawPhoto = map['photoBase64'] as String?;
    final rawPreset = map['avatarPreset'] as String?;
    final rawFullName = (map['fullName'] as String?) ?? '';
    final rawDisplayName = (map['displayName'] as String?) ?? '';
    return UserProfile(
      nickname: (map['nickname'] as String?) ?? '',
      fullName: rawFullName.isNotEmpty ? rawFullName : rawDisplayName,
      bio: (map['bio'] as String?) ?? '',
      photoBase64:
          (rawPhoto != null && rawPhoto.isNotEmpty) ? rawPhoto : null,
      avatarPreset:
          (rawPreset != null && rawPreset.isNotEmpty) ? rawPreset : null,
      setupCompleted: (map['setupCompleted'] as bool?) ?? false,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'nickname': nickname.trim(),
      'fullName': fullName.trim(),
      'bio': bio.trim(),
      'photoBase64': photoBase64,
      'avatarPreset': avatarPreset,
      'setupCompleted': setupCompleted,
    };
  }

  bool get hasCustomName =>
      nickname.trim().isNotEmpty || fullName.trim().isNotEmpty;

  String get displayName {
    if (nickname.trim().isNotEmpty) return nickname.trim();
    if (fullName.trim().isNotEmpty) return fullName.trim();
    return 'Thaalam Life Tracker User';
  }

  String get greetingName {
    if (nickname.trim().isNotEmpty) return nickname.trim();
    if (fullName.trim().isNotEmpty) return fullName.trim();
    return 'Friend';
  }

  UserProfile copyWith({
    String? nickname,
    String? fullName,
    String? bio,
    String? photoBase64,
    bool clearPhotoBase64 = false,
    String? avatarPreset,
    bool clearAvatarPreset = false,
    bool? setupCompleted,
  }) {
    return UserProfile(
      nickname: nickname ?? this.nickname,
      fullName: fullName ?? this.fullName,
      bio: bio ?? this.bio,
      photoBase64:
          clearPhotoBase64 ? null : (photoBase64 ?? this.photoBase64),
      avatarPreset:
          clearAvatarPreset ? null : (avatarPreset ?? this.avatarPreset),
      setupCompleted: setupCompleted ?? this.setupCompleted,
    );
  }
}
