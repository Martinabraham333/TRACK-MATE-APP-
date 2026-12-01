import 'dart:io';
import 'package:flutter/material.dart';
import 'package:track_mate/CONSTANTS.dart';
import 'package:track_mate/PROFILE/MODELS/profile_model.dart';

class ProfileAvatar extends StatelessWidget {
  final UserProfile profile;
  final double size;
  final VoidCallback? onTap;

  const ProfileAvatar({
    super.key,
    required this.profile,
    this.size = 40,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final path = profile.imagePath;
    final hasFile = path != null && path.isNotEmpty && File(path).existsSync();

    final preset = kAvatarPresets.firstWhere(
      (p) => p.key == profile.avatarPreset,
      orElse: () => kAvatarPresets.first,
    );
    final accent = profile.avatarPreset != null ? preset.color : colors.accent;

    Widget avatarContent;
    if (hasFile) {
      avatarContent = ClipOval(
        child: Image.file(
          File(path),
          width: size,
          height: size,
          fit: BoxFit.cover,
        ),
      );
    } else if (profile.hasCustomName) {
      final initial = profile.displayName[0].toUpperCase();
      avatarContent = Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: accent.withValues(alpha: 0.16),
          border: Border.all(color: accent.withValues(alpha: 0.45), width: 1.4),
        ),
        alignment: Alignment.center,
        child: Text(
          initial,
          style: TextStyle(
            color: accent,
            fontSize: size * 0.42,
            fontWeight: FontWeight.w800,
          ),
        ),
      );
    } else {
      avatarContent = Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: accent.withValues(alpha: 0.14),
          border: Border.all(color: accent.withValues(alpha: 0.35), width: 1.4),
        ),
        alignment: Alignment.center,
        child: Icon(
          preset.icon,
          color: accent,
          size: size * 0.52,
        ),
      );
    }

    if (onTap == null) return avatarContent;
    return InkWell(
      customBorder: const CircleBorder(),
      onTap: onTap,
      child: avatarContent,
    );
  }
}
