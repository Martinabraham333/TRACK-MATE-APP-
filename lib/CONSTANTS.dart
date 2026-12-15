import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:track_mate/DATABASE.dart';

// Legacy color globals retained for backward compatibility.
Color PrimaryColor = const Color(0xFF0E0E11);
Color SecondaryColor = const Color(0xFFF5F5F7);
Color TertiaryColor = const Color(0xFF17171C);
Color QuaternaryColor = const Color(0xFFA1A1B2);

Color BlueColor = const Color(0xFFE5B869);
Color warningColor = const Color(0xFFFBBF24);
Color successColor = const Color(0xFF34D399);
Color errorColor = const Color(0xFFF87171);
Color redColor = const Color(0xFFF87171);

bool darkTheme = true;

class AppColors {
  static const Color background = Color(0xFF0E0E11);
  static const Color surface = Color(0xFF17171C);
  static const Color surfaceElevated = Color(0xFF212129);
  static const Color border = Color(0xFF2E2E3A);
  static const Color textPrimary = Color(0xFFF5F5F7);
  static const Color textSecondary = Color(0xFFA1A1B2);
  static const Color textMuted = Color(0xFF6E6E80);
  static const Color accent = Color(0xFFE5B869);
  static const Color accentSecondary = Color(0xFF8B5CF6);
  static const Color accentCyan = Color(0xFF60A5FA);
  static const Color danger = Color(0xFFF87171);
  static const Color warning = Color(0xFFFBBF24);

  static const LinearGradient heroGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFF1F1D26),
      Color(0xFF17171C),
      Color(0xFF241E16),
    ],
  );

  static const LinearGradient accentGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFFE5B869),
      Color(0xFFC8933B),
    ],
  );
}

@immutable
class AppThemeColors extends ThemeExtension<AppThemeColors> {
  final Color background;
  final Color surface;
  final Color surfaceElevated;
  final Color border;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color accent;
  final Color onAccent;
  final Color accentSecondary;
  final Color accentCyan;
  final Color danger;
  final Color warning;
  final Color shadowColor;
  final LinearGradient heroGradient;
  final LinearGradient accentGradient;

  const AppThemeColors({
    required this.background,
    required this.surface,
    required this.surfaceElevated,
    required this.border,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.accent,
    required this.onAccent,
    required this.accentSecondary,
    required this.accentCyan,
    required this.danger,
    required this.warning,
    required this.shadowColor,
    required this.heroGradient,
    required this.accentGradient,
  });

  static const AppThemeColors dark = AppThemeColors(
    background: Color(0xFF0E0E11),
    surface: Color(0xFF17171C),
    surfaceElevated: Color(0xFF212129),
    border: Color(0xFF2E2E3A),
    textPrimary: Color(0xFFF5F5F7),
    textSecondary: Color(0xFFA1A1B2),
    textMuted: Color(0xFF6E6E80),
    accent: Color(0xFFE5B869),
    onAccent: Color(0xFF17130B),
    accentSecondary: Color(0xFF8B5CF6),
    accentCyan: Color(0xFF60A5FA),
    danger: Color(0xFFF87171),
    warning: Color(0xFFFBBF24),
    shadowColor: Color(0x4D000000),
    heroGradient: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        Color(0xFF1F1D26),
        Color(0xFF17171C),
        Color(0xFF241E16),
      ],
    ),
    accentGradient: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        Color(0xFFE5B869),
        Color(0xFFC8933B),
      ],
    ),
  );

  static const AppThemeColors light = AppThemeColors(
    background: Color(0xFFF4F7FB),
    surface: Color(0xFFFFFFFF),
    surfaceElevated: Color(0xFFEEF2F8),
    border: Color(0xFFE2E8F0),
    textPrimary: Color(0xFF0F172A),
    textSecondary: Color(0xFF475569),
    textMuted: Color(0xFF94A3B8),
    accent: Color(0xFF059669),
    onAccent: Color(0xFFFFFFFF),
    accentSecondary: Color(0xFF4F46E5),
    accentCyan: Color(0xFF0284C7),
    danger: Color(0xFFDC2626),
    warning: Color(0xFFD97706),
    shadowColor: Color(0x120F172A),
    heroGradient: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        Color(0xFFFFFFFF),
        Color(0xFFECFDF5),
        Color(0xFFEFF6FF),
      ],
    ),
    accentGradient: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        Color(0xFF059669),
        Color(0xFF0284C7),
      ],
    ),
  );

  @override
  AppThemeColors copyWith({
    Color? background,
    Color? surface,
    Color? surfaceElevated,
    Color? border,
    Color? textPrimary,
    Color? textSecondary,
    Color? textMuted,
    Color? accent,
    Color? onAccent,
    Color? accentSecondary,
    Color? accentCyan,
    Color? danger,
    Color? warning,
    Color? shadowColor,
    LinearGradient? heroGradient,
    LinearGradient? accentGradient,
  }) {
    return AppThemeColors(
      background: background ?? this.background,
      surface: surface ?? this.surface,
      surfaceElevated: surfaceElevated ?? this.surfaceElevated,
      border: border ?? this.border,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textMuted: textMuted ?? this.textMuted,
      accent: accent ?? this.accent,
      onAccent: onAccent ?? this.onAccent,
      accentSecondary: accentSecondary ?? this.accentSecondary,
      accentCyan: accentCyan ?? this.accentCyan,
      danger: danger ?? this.danger,
      warning: warning ?? this.warning,
      shadowColor: shadowColor ?? this.shadowColor,
      heroGradient: heroGradient ?? this.heroGradient,
      accentGradient: accentGradient ?? this.accentGradient,
    );
  }

  @override
  AppThemeColors lerp(ThemeExtension<AppThemeColors>? other, double t) {
    if (other is! AppThemeColors) return this;
    return AppThemeColors(
      background: Color.lerp(background, other.background, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceElevated: Color.lerp(surfaceElevated, other.surfaceElevated, t)!,
      border: Color.lerp(border, other.border, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      onAccent: Color.lerp(onAccent, other.onAccent, t)!,
      accentSecondary: Color.lerp(accentSecondary, other.accentSecondary, t)!,
      accentCyan: Color.lerp(accentCyan, other.accentCyan, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      shadowColor: Color.lerp(shadowColor, other.shadowColor, t)!,
      heroGradient: LinearGradient.lerp(heroGradient, other.heroGradient, t)!,
      accentGradient:
          LinearGradient.lerp(accentGradient, other.accentGradient, t)!,
    );
  }
}

extension AppThemeContext on BuildContext {
  AppThemeColors get appColors =>
      Theme.of(this).extension<AppThemeColors>() ?? AppThemeColors.dark;
}

class AppTheme {
  static ThemeData dark() => _buildTheme(Brightness.dark, AppThemeColors.dark);

  static ThemeData light() =>
      _buildTheme(Brightness.light, AppThemeColors.light);

  static ThemeData _buildTheme(Brightness brightness, AppThemeColors colors) {
    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      scaffoldBackgroundColor: colors.background,
      canvasColor: colors.background,
      colorScheme: ColorScheme(
        brightness: brightness,
        primary: colors.accent,
        onPrimary: colors.onAccent,
        secondary: colors.accentSecondary,
        onSecondary: colors.textPrimary,
        error: colors.danger,
        onError: Colors.white,
        surface: colors.surface,
        onSurface: colors.textPrimary,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: colors.border),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: colors.surface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: colors.accent,
        selectionColor: colors.accent.withValues(alpha: 0.28),
        selectionHandleColor: colors.accent,
      ),
      extensions: [colors],
    );
  }
}

class ThemeController extends ChangeNotifier {
  ThemeMode _themeMode;

  ThemeController([ThemeMode initialMode = ThemeMode.system])
      : _themeMode = initialMode;

  ThemeMode get themeMode => _themeMode;

  static Future<ThemeController> load() async {
    final controller = ThemeController();
    await controller.reloadFromStorage();
    return controller;
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    if (_themeMode == mode) return;
    _themeMode = mode;
    notifyListeners();
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid != null && uid.isNotEmpty) {
      try {
        await FirebaseDatabaseService.instance.firestore
            .collection('users')
            .doc(uid)
            .set(
              {
                'themeMode': _encode(mode),
                'updatedAt': DateTime.now().toIso8601String(),
              },
              SetOptions(merge: true),
            );
      } catch (_) {}
    }
  }

  Future<void> reloadFromStorage() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null || uid.isEmpty) return;
    try {
      final snap = await FirebaseDatabaseService.instance.firestore
          .collection('users')
          .doc(uid)
          .get()
          .timeout(const Duration(seconds: 6));
      final saved = snap.data()?['themeMode'] as String?;
      final next = _decode(saved);
      if (next != _themeMode) {
        _themeMode = next;
        notifyListeners();
      }
    } catch (_) {}
  }

  static String _encode(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.light:
        return 'light';
      case ThemeMode.dark:
        return 'dark';
      case ThemeMode.system:
        return 'system';
    }
  }

  static ThemeMode _decode(String? value) {
    switch (value) {
      case 'light':
        return ThemeMode.light;
      case 'dark':
        return ThemeMode.dark;
      case 'system':
      default:
        return ThemeMode.system;
    }
  }
}

class ThemeProvider extends InheritedNotifier<ThemeController> {
  const ThemeProvider({
    super.key,
    required ThemeController controller,
    required super.child,
  }) : super(notifier: controller);

  static ThemeController of(BuildContext context) {
    final provider =
        context.dependOnInheritedWidgetOfExactType<ThemeProvider>();
    assert(provider != null, 'ThemeProvider not found in widget tree');
    return provider!.notifier!;
  }

  static ThemeController? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<ThemeProvider>()
        ?.notifier;
  }
}
