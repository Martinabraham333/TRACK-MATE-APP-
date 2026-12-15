import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:track_mate/CONSTANTS.dart';
import 'package:track_mate/DASHBOARD/main_dashboard.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/custome_button.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/fintech_ui.dart';
import 'package:track_mate/PROFILE/MODELS/profile_model.dart';
import 'package:track_mate/PROFILE/SERVICES/profile_controller.dart';
import 'package:track_mate/PROFILE/WIDGETS/profile_avatar.dart';

class ProfilePage extends StatefulWidget {
  final bool isOnboarding;

  const ProfilePage({super.key, this.isOnboarding = false});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final TextEditingController _nicknameController = TextEditingController();
  final TextEditingController _fullNameController = TextEditingController();
  final TextEditingController _bioController = TextEditingController();
  final ImagePicker _picker = ImagePicker();

  String? _photoBase64;
  String? _avatarPreset;
  bool _loaded = false;
  bool _saving = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_loaded) {
      final profile = ProfileProvider.of(context).profile;
      _nicknameController.text = profile.nickname;
      _fullNameController.text = profile.fullName;
      _bioController.text = profile.bio;
      _photoBase64 = profile.photoBase64;
      _avatarPreset = profile.avatarPreset ?? kAvatarPresets.first.key;
      _loaded = true;
    }
  }

  @override
  void dispose() {
    _nicknameController.dispose();
    _fullNameController.dispose();
    _bioController.dispose();
    super.dispose();
  }

  UserProfile get _previewProfile => UserProfile(
        nickname: _nicknameController.text,
        fullName: _fullNameController.text,
        bio: _bioController.text,
        photoBase64: _photoBase64,
        avatarPreset: _avatarPreset,
        setupCompleted: true,
      );

  Future<void> _pickImage(ImageSource source) async {
    try {
      final picked = await _picker.pickImage(
        source: source,
        maxWidth: 400,
        maxHeight: 400,
        imageQuality: 75,
      );
      if (picked == null || !mounted) return;
      final controller = ProfileProvider.of(context);
      final encoded = await controller.encodePickedImage(picked);
      if (!mounted) return;
      setState(() {
        _photoBase64 = encoded;
      });
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unable to pick image on this device')),
      );
    }
  }

  void _showPhotoOptions() {
    final colors = context.appColors;
    showModalBottomSheet(
      context: context,
      backgroundColor: colors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetCtx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SheetHeader(
                  title: 'Profile Photo',
                  subtitle: 'Choose a photo or remove your current picture',
                ),
                ListTile(
                  leading: Icon(Icons.photo_library_rounded, color: colors.accent),
                  title: Text(
                    'Choose from Gallery',
                    style: TextStyle(color: colors.textPrimary),
                  ),
                  onTap: () {
                    Navigator.pop(sheetCtx);
                    _pickImage(ImageSource.gallery);
                  },
                ),
                ListTile(
                  leading: Icon(Icons.camera_alt_rounded, color: colors.accentCyan),
                  title: Text(
                    'Take a Photo',
                    style: TextStyle(color: colors.textPrimary),
                  ),
                  onTap: () {
                    Navigator.pop(sheetCtx);
                    _pickImage(ImageSource.camera);
                  },
                ),
                if (_photoBase64 != null && _photoBase64!.isNotEmpty)
                  ListTile(
                    leading: Icon(Icons.delete_outline_rounded, color: colors.danger),
                    title: Text(
                      'Remove Photo',
                      style: TextStyle(color: colors.danger),
                    ),
                    onTap: () {
                      Navigator.pop(sheetCtx);
                      setState(() => _photoBase64 = null);
                    },
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _saveAndContinue() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final controller = ProfileProvider.of(context);
      await controller.saveProfile(_previewProfile);
      if (!mounted) return;

      if (widget.isOnboarding) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const MainDashboard()),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Profile saved'),
            duration: Duration(seconds: 2),
          ),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to save profile: $e')),
      );
    }
  }

  Future<void> _skipOnboarding() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await ProfileProvider.of(context).markSetupSkipped();
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const MainDashboard()),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to skip setup: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final width = MediaQuery.sizeOf(context).width;
    final hPad = AppResponsive.horizontalPadding(width);

    return Scaffold(
      backgroundColor: colors.background,
      appBar: AppBar(
        backgroundColor: colors.background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        automaticallyImplyLeading: !widget.isOnboarding,
        leading: widget.isOnboarding
            ? null
            : IconButton(
                onPressed: () => Navigator.pop(context),
                icon: Icon(Icons.arrow_back_rounded, color: colors.textPrimary),
              ),
        title: Text(
          widget.isOnboarding ? 'Set Up Profile' : 'Profile',
          style: TextStyle(
            color: colors.textPrimary,
            fontSize: 19,
            fontWeight: FontWeight.w700,
          ),
        ),
        actions: [
          if (widget.isOnboarding)
            TextButton(
              onPressed: _skipOnboarding,
              child: Text(
                'Skip',
                style: TextStyle(
                  color: colors.accent,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
        ],
      ),
      body: SafeArea(
        child: ResponsiveBody(
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: EdgeInsets.fromLTRB(hPad, 12, hPad, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FintechCard(
                  gradient: colors.heroGradient,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 22,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Stack(
                        clipBehavior: Clip.none,
                        alignment: Alignment.bottomRight,
                        children: [
                          ProfileAvatar(
                            profile: _previewProfile,
                            size: AppResponsive.isSmallPhone(width) ? 80 : 92,
                            onTap: _showPhotoOptions,
                          ),
                          Positioned(
                            right: -2,
                            bottom: -2,
                            child: Material(
                              color: colors.accent,
                              shape: CircleBorder(
                                side: BorderSide(
                                  color: colors.surface,
                                  width: 2.5,
                                ),
                              ),
                              elevation: 2,
                              child: InkWell(
                                customBorder: const CircleBorder(),
                                onTap: _showPhotoOptions,
                                child: Padding(
                                  padding: const EdgeInsets.all(7),
                                  child: Icon(
                                    Icons.camera_alt_rounded,
                                    size: 15,
                                    color: colors.onAccent,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Text(
                        _previewProfile.displayName,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: colors.textPrimary,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        widget.isOnboarding
                            ? 'Personalize your Thaalam Life Tracker experience (optional)'
                            : 'Tap your avatar to update your profile photo',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: colors.textSecondary,
                          fontSize: 12.5,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                Padding(
                  padding: const EdgeInsets.only(left: 4),
                  child: Text(
                    'Avatar Style',
                    style: TextStyle(
                      color: colors.textPrimary,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                FintechCard(
                  padding: const EdgeInsets.all(14),
                  child: Wrap(
                    alignment: WrapAlignment.start,
                    spacing: 8,
                    runSpacing: 8,
                    children: kAvatarPresets.map((preset) {
                      final selected = _avatarPreset == preset.key;
                      return ChoiceChip(
                        showCheckmark: false,
                        avatar: Icon(preset.icon, size: 16, color: preset.color),
                        label: Text(preset.label),
                        selected: selected,
                        selectedColor: preset.color.withValues(alpha: 0.16),
                        backgroundColor: colors.surfaceElevated,
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 6,
                        ),
                        labelStyle: TextStyle(
                          color: selected ? preset.color : colors.textSecondary,
                          fontWeight:
                              selected ? FontWeight.w700 : FontWeight.w500,
                          fontSize: 12.5,
                        ),
                        side: BorderSide(
                          color: selected ? preset.color : colors.border,
                        ),
                        onSelected: (_) => setState(() {
                          _avatarPreset = preset.key;
                        }),
                      );
                    }).toList(),
                  ),
                ),
                const SizedBox(height: 20),
                Padding(
                  padding: const EdgeInsets.only(left: 4),
                  child: Text(
                    'Profile Details',
                    style: TextStyle(
                      color: colors.textPrimary,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                FintechCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _ProfileField(
                        label: 'Nickname (Optional)',
                        hint: 'e.g., Alex',
                        icon: Icons.badge_outlined,
                        controller: _nicknameController,
                        onChanged: (_) => setState(() {}),
                      ),
                      Divider(color: colors.border, height: 22),
                      _ProfileField(
                        label: 'Full Name (Optional)',
                        hint: 'e.g., Alex Morgan',
                        icon: Icons.person_outline_rounded,
                        controller: _fullNameController,
                        onChanged: (_) => setState(() {}),
                      ),
                      Divider(color: colors.border, height: 22),
                      _ProfileField(
                        label: 'Personal Goal / Bio (Optional)',
                        hint: 'e.g., Track daily spending & stay consistent',
                        icon: Icons.flag_outlined,
                        controller: _bioController,
                        maxLines: 3,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                CustomButton(
                  title: widget.isOnboarding
                      ? 'Continue to Dashboard'
                      : 'Save Profile',
                  width: double.infinity,
                  ontap: _saveAndContinue,
                ),
                if (widget.isOnboarding) ...[
                  const SizedBox(height: 10),
                  Center(
                    child: TextButton(
                      onPressed: _skipOnboarding,
                      child: Text(
                        'Skip for now',
                        style: TextStyle(
                          color: colors.textSecondary,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ProfileField extends StatelessWidget {
  final String label;
  final String hint;
  final IconData icon;
  final TextEditingController controller;
  final int maxLines;
  final ValueChanged<String>? onChanged;

  const _ProfileField({
    required this.label,
    required this.hint,
    required this.icon,
    required this.controller,
    this.maxLines = 1,
    this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 15, color: colors.accent),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                color: colors.textSecondary,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        TextField(
          controller: controller,
          minLines: 1,
          maxLines: maxLines,
          onChanged: onChanged,
          style: TextStyle(
            color: colors.textPrimary,
            fontSize: 15,
            fontWeight: FontWeight.w600,
            height: 1.35,
          ),
          cursorColor: colors.accent,
          decoration: InputDecoration(
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(vertical: 6),
            hintText: hint,
            hintStyle: TextStyle(
              color: colors.textMuted,
              fontWeight: FontWeight.w400,
            ),
            border: InputBorder.none,
          ),
        ),
      ],
    );
  }
}
