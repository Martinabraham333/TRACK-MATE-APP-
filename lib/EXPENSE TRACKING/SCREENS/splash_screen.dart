import 'package:animated_text_kit/animated_text_kit.dart';
import 'package:flutter/material.dart';
import 'package:track_mate/AUTH/SCREENS/auth_screen.dart';
import 'package:track_mate/AUTH/SERVICES/auth_service.dart';
import 'package:track_mate/CONSTANTS.dart';
import 'package:track_mate/DASHBOARD/main_dashboard.dart';
import 'package:track_mate/PROFILE/SCREENS/profile_page.dart';
import 'package:track_mate/PROFILE/SERVICES/profile_controller.dart';

class SplashScreen extends StatefulWidget {
  final bool showRestoreWelcome;

  const SplashScreen({super.key, this.showRestoreWelcome = false});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _navigateToHome();
  }

  Future<void> _navigateToHome() async {
    await Future.delayed(const Duration(seconds: 3));
    if (!mounted) return;
    final user = AuthService.instance.currentUser;
    final setupDone =
        ProfileProvider.maybeOf(context)?.profile.setupCompleted ?? true;
    final Widget destination = user == null
        ? const AuthScreen()
        : (setupDone
            ? const MainDashboard()
            : const ProfilePage(isOnboarding: true));
    Navigator.pushReplacement(
      context,
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) => destination,
        transitionDuration: Duration.zero,
        reverseTransitionDuration: Duration.zero,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Scaffold(
      backgroundColor: colors.background,
      body: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          gradient: colors.heroGradient,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: BorderRadius.circular(28),
                border: Border.all(
                  color: colors.accent.withValues(alpha: 0.35),
                ),
                boxShadow: [
                  BoxShadow(
                    color: colors.accent.withValues(alpha: 0.16),
                    blurRadius: 32,
                    offset: const Offset(0, 12),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: FadeInImage(
                  placeholder: const AssetImage('assets/images/black.jpg'),
                  image: const AssetImage('assets/images/logo.png'),
                  width: 92,
                  height: 92,
                  fit: BoxFit.cover,
                  fadeInDuration: const Duration(milliseconds: 900),
                ),
              ),
            ),
            const SizedBox(height: 24),
            AnimatedTextKit(
              isRepeatingAnimation: false,
              animatedTexts: [
                ColorizeAnimatedText(
                  "Thaalam Life Tracker",
                  textStyle: const TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.6,
                  ),
                  colors: [
                    colors.textPrimary,
                    colors.accent,
                    colors.accentCyan,
                    colors.textPrimary,
                  ],
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              "Your All-in-One Personal Tracking App",
              style: TextStyle(
                color: colors.textSecondary,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
