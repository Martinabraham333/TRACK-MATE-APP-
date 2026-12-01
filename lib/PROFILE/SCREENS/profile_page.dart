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

  String? _imagePath;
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
      _imagePath = profile.imagePath;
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
        imagePath: _imagePath,
        avatarPreset: _avatarPreset,
        setupCompleted: true,
      );

  Future<void> _pickImage(ImageSource source) async {
    try {
      final picked = await _picker.pickImage(
        source: source,
        maxWidth: 600,
        maxHeight: 600,
        imageQuality: 85,
      );
      if (picked == null || !mounted) return;
      final controller = ProfileProvider.of(context);
      final savedPath = await controller.persistPickedImage(picked.path);
      if (!mounted) return;
      setState(() {
        _imagePath = savedPath;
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
                if (_imagePath != null && _imagePath!.isNotEmpty)
                  ListTile(
                    leading: Icon(Icons.delete_outline_rounded, color: colors.danger),
                    title: Text(
                      'Remove Photo',
                      style: TextStyle(color: colors.danger),
                    ),
                    onTap: () {
                      Navigator.pop(sheetCtx);
                      setState(() => _imagePath = null);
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
  }

  Future<void> _skipOnboarding() async {
    if (_saving) return;
    setState(() => _saving = true);
    await ProfileProvider.of(context).markSetupSkipped();
    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => const MainDashboard()),
    );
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
      body: ResponsiveBody(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(hPad, 8, hPad, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FintechCard(
                gradient: colors.heroGradient,
                padding: const EdgeInsets.all(18),
                child: Column(
                  children: [
                    Stack(
                      alignment: Alignment.bottomRight,
                      children: [
                        ProfileAvatar(
                          profile: _previewProfile,
                          size: 86,
                          onTap: _showPhotoOptions,
                        ),
                        Material(
                          color: colors.accent,
                          shape: const CircleBorder(),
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
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      _previewProfile.displayName,
                      style: TextStyle(
                        color: colors.textPrimary,
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      widget.isOnboarding
                          ? 'Personalize your Track Mate experience (optional)'
                          : 'Tap your avatar to update your profile photo',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: colors.textSecondary,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Avatar Style',
                style: TextStyle(
                  color: colors.textPrimary,
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              FintechCard(
                padding: const EdgeInsets.all(12),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: kAvatarPresets.map((preset) {
                    final selected = _avatarPreset == preset.key;
                    return ChoiceChip(
                      avatar: Icon(preset.icon, size: 16, color: preset.color),
                      label: Text(preset.label),
                      selected: selected,
                      selectedColor: preset.color.withValues(alpha: 0.16),
                      backgroundColor: colors.surfaceElevated,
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
              const SizedBox(height: 16),
              FintechCard(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _ProfileField(
                      label: 'Nickname (Optional)',
                      hint: 'e.g., Alex',
                      controller: _nicknameController,
                      onChanged: (_) => setState(() {}),
                    ),
                    Divider(color: colors.border),
                    const SizedBox(height: 6),
                    _ProfileField(
                      label: 'Full Name (Optional)',
                      hint: 'e.g., Alex Morgan',
                      controller: _fullNameController,
                      onChanged: (_) => setState(() {}),
                    ),
                    Divider(color: colors.border),
                    const SizedBox(height: 6),
                    _ProfileField(
                      label: 'Personal Goal / Bio (Optional)',
                      hint: 'e.g., Track daily spending & stay consistent',
                      controller: _bioController,
                      maxLines: 3,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 22),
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
    );
  }
}

class _ProfileField extends StatelessWidget {
  final String label;
  final String hint;
  final TextEditingController controller;
  final int maxLines;
  final ValueChanged<String>? onChanged;

  const _ProfileField({
    required this.label,
    required this.hint,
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
        Text(
          label,
          style: TextStyle(
            color: colors.textSecondary,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
        TextField(
          controller: controller,
          maxLines: maxLines,
          onChanged: onChanged,
          style: TextStyle(
            color: colors.textPrimary,
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
          cursorColor: colors.accent,
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(color: colors.textMuted),
            border: InputBorder.none,
          ),
        ),
      ],
    );
  }
}
