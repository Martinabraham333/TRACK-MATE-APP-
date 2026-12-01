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
  final String? imagePath;
  final String? avatarPreset;
  final bool setupCompleted;

  const UserProfile({
    this.nickname = '',
    this.fullName = '',
    this.bio = '',
    this.imagePath,
    this.avatarPreset,
    this.setupCompleted = false,
  });

  bool get hasCustomName =>
      nickname.trim().isNotEmpty || fullName.trim().isNotEmpty;

  String get displayName {
    if (nickname.trim().isNotEmpty) return nickname.trim();
    if (fullName.trim().isNotEmpty) return fullName.trim();
    return 'Track Mate User';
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
    String? imagePath,
    bool clearImagePath = false,
    String? avatarPreset,
    bool clearAvatarPreset = false,
    bool? setupCompleted,
  }) {
    return UserProfile(
      nickname: nickname ?? this.nickname,
      fullName: fullName ?? this.fullName,
      bio: bio ?? this.bio,
      imagePath: clearImagePath ? null : (imagePath ?? this.imagePath),
      avatarPreset:
          clearAvatarPreset ? null : (avatarPreset ?? this.avatarPreset),
      setupCompleted: setupCompleted ?? this.setupCompleted,
    );
  }
}
