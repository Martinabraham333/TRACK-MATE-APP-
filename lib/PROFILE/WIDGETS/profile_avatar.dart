import 'dart:convert';
import 'dart:typed_data';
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

  Uint8List? _decodePhoto(String? base64Str) {
    if (base64Str == null || base64Str.isEmpty) return null;
    try {
      return base64Decode(base64Str);
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final photoBytes = _decodePhoto(profile.photoBase64);

    final preset = kAvatarPresets.firstWhere(
      (p) => p.key == profile.avatarPreset,
      orElse: () => kAvatarPresets.first,
    );
    final accent = profile.avatarPreset != null ? preset.color : colors.accent;

    Widget fallbackAvatar() {
      if (profile.hasCustomName) {
        final initial = profile.displayName[0].toUpperCase();
        return Container(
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
      }
      return Container(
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

    Widget avatarContent;
    if (photoBytes != null) {
      avatarContent = ClipOval(
        child: Image.memory(
          photoBytes,
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => fallbackAvatar(),
        ),
      );
    } else {
      avatarContent = fallbackAvatar();
    }

    if (onTap == null) return avatarContent;
    return InkWell(
      customBorder: const CircleBorder(),
      onTap: onTap,
      child: avatarContent,
    );
  }
}
