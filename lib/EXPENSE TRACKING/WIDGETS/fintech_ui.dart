import 'package:flutter/material.dart';
import 'package:track_mate/CONSTANTS.dart';

class AppResponsive {
  static bool isSmallPhone(double width) => width < 360;
  static bool isTablet(double width) => width >= 600;

  static double horizontalPadding(double width) {
    if (isTablet(width)) return 24.0;
    if (isSmallPhone(width)) return 12.0;
    return 16.0;
  }

  static double contentMaxWidth(double width) =>
      isTablet(width) ? 760.0 : double.infinity;

  static double dialogWidth(double width) =>
      (width * 0.88).clamp(272.0, 440.0);
}

class ResponsiveBody extends StatelessWidget {
  final Widget child;
  const ResponsiveBody({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: AppResponsive.contentMaxWidth(width),
        ),
        child: child,
      ),
    );
  }
}

class FintechCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final Gradient? gradient;
  final Color? backgroundColor;
  final Color? borderColor;
  final double borderRadius;

  const FintechCard({
    super.key,
    required this.child,
    this.padding,
    this.margin,
    this.gradient,
    this.backgroundColor,
    this.borderColor,
    this.borderRadius = 20,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Container(
      margin: margin,
      padding: padding ?? const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: gradient == null ? (backgroundColor ?? colors.surface) : null,
        gradient: gradient,
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(
          color: borderColor ?? colors.border,
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: colors.shadowColor,
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: child,
    );
  }
}

class CategoryVisual {
  static IconData iconFor(String name) {
    final lower = name.toLowerCase();
    if (lower.contains('food') ||
        lower.contains('dining') ||
        lower.contains('eat')) {
      return Icons.restaurant_rounded;
    }
    if (lower.contains('transport') ||
        lower.contains('fuel') ||
        lower.contains('car')) {
      return Icons.directions_car_rounded;
    }
    if (lower.contains('entertain') ||
        lower.contains('movie') ||
        lower.contains('game')) {
      return Icons.movie_rounded;
    }
    if (lower.contains('shop')) {
      return Icons.shopping_bag_rounded;
    }
    if (lower.contains('health') || lower.contains('med')) {
      return Icons.medical_services_rounded;
    }
    if (lower.contains('edu') ||
        lower.contains('school') ||
        lower.contains('book')) {
      return Icons.school_rounded;
    }
    if (lower.contains('bill') ||
        lower.contains('util') ||
        lower.contains('electric')) {
      return Icons.receipt_long_rounded;
    }
    if (lower.contains('rent') ||
        lower.contains('home') ||
        lower.contains('house')) {
      return Icons.home_rounded;
    }
    if (lower.contains('invest') || lower.contains('stock')) {
      return Icons.trending_up_rounded;
    }
    if (lower.contains('travel') ||
        lower.contains('flight') ||
        lower.contains('trip')) {
      return Icons.flight_takeoff_rounded;
    }
    if (lower.contains('care') ||
        lower.contains('salon') ||
        lower.contains('gym')) {
      return Icons.spa_rounded;
    }
    if (lower.contains('sub')) {
      return Icons.subscriptions_rounded;
    }
    if (lower.contains('sav')) {
      return Icons.savings_rounded;
    }
    return Icons.category_rounded;
  }

  static Color colorFor(String name) {
    const palette = [
      Color(0xFF00C896),
      Color(0xFF0284C7),
      Color(0xFF6366F1),
      Color(0xFFD97706),
      Color(0xFFEC4899),
      Color(0xFFA855F7),
      Color(0xFF0D9488),
      Color(0xFFEA580C),
    ];
    final hash = name.codeUnits.fold<int>(0, (acc, c) => acc + c);
    return palette[hash % palette.length];
  }
}

class CategoryAvatar extends StatelessWidget {
  final String name;
  final Color? color;
  final double size;

  const CategoryAvatar({
    super.key,
    required this.name,
    this.color,
    this.size = 40,
  });

  @override
  Widget build(BuildContext context) {
    final tint = color ?? CategoryVisual.colorFor(name);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: tint.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(size * 0.32),
        border: Border.all(color: tint.withValues(alpha: 0.32)),
      ),
      child: Icon(
        CategoryVisual.iconFor(name),
        color: tint,
        size: size * 0.52,
      ),
    );
  }
}

class SheetHeader extends StatelessWidget {
  final String title;
  final String? subtitle;

  const SheetHeader({
    super.key,
    required this.title,
    this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Column(
      children: [
        Container(
          width: 42,
          height: 4,
          margin: const EdgeInsets.only(bottom: 16),
          decoration: BoxDecoration(
            color: colors.border,
            borderRadius: BorderRadius.circular(4),
          ),
        ),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: colors.textPrimary,
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.3,
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      style: TextStyle(
                        color: colors.textSecondary,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            IconButton(
              onPressed: () => Navigator.pop(context),
              icon: Icon(Icons.close_rounded, color: colors.textSecondary),
              style: IconButton.styleFrom(
                backgroundColor: colors.surfaceElevated,
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
      ],
    );
  }
}

class EmptyStateCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;

  const EmptyStateCard({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Center(
      child: SingleChildScrollView(
        physics: const ClampingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
        child: FintechCard(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: colors.accent.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: colors.accent, size: 28),
              ),
              const SizedBox(height: 14),
              Text(
                title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: colors.textPrimary,
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: colors.textSecondary,
                  fontSize: 13,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class AppShimmer extends StatefulWidget {
  final Widget child;

  const AppShimmer({super.key, required this.child});

  @override
  State<AppShimmer> createState() => _AppShimmerState();
}

class _AppShimmerState extends State<AppShimmer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1250),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final baseColor = colors.surfaceElevated;
    final highlightColor = colors.border.withValues(alpha: 0.7);

    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (context, child) {
        final slide = _controller.value * 2.0 - 1.0;
        return ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (bounds) {
            return LinearGradient(
              begin: Alignment(-1.0 + slide, -0.2),
              end: Alignment(1.0 + slide, 0.2),
              colors: [baseColor, highlightColor, baseColor],
              stops: const [0.15, 0.5, 0.85],
            ).createShader(bounds);
          },
          child: child,
        );
      },
    );
  }
}

class AppShimmerBox extends StatelessWidget {
  final double? width;
  final double height;
  final double borderRadius;

  const AppShimmerBox({
    super.key,
    this.width,
    this.height = 16,
    this.borderRadius = 10,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: context.appColors.surfaceElevated,
        borderRadius: BorderRadius.circular(borderRadius),
      ),
    );
  }
}

class AppShimmerList extends StatelessWidget {
  final int itemCount;
  final bool showHeaderCard;
  final EdgeInsetsGeometry? padding;

  const AppShimmerList({
    super.key,
    this.itemCount = 5,
    this.showHeaderCard = true,
    this.padding,
  });

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final hPad = AppResponsive.horizontalPadding(width);

    return AppShimmer(
      child: ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: padding ?? EdgeInsets.fromLTRB(hPad, 12, hPad, 24),
        children: [
          if (showHeaderCard) ...[
            const AppShimmerBox(
              width: double.infinity,
              height: 112,
              borderRadius: 18,
            ),
            const SizedBox(height: 16),
          ],
          for (int i = 0; i < itemCount; i++) ...[
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: context.appColors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: context.appColors.border.withValues(alpha: 0.4),
                ),
              ),
              child: const Row(
                children: [
                  AppShimmerBox(width: 42, height: 42, borderRadius: 12),
                  SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AppShimmerBox(width: 140, height: 14),
                        SizedBox(height: 8),
                        AppShimmerBox(width: 92, height: 11),
                      ],
                    ),
                  ),
                  SizedBox(width: 12),
                  AppShimmerBox(width: 56, height: 16),
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }
}

void showActionSnackBar(
  BuildContext context,
  String message, {
  bool isError = false,
}) {
  final trimmed = message.trim();
  if (trimmed.isEmpty) return;
  final colors = context.appColors;
  final badgeColor = isError ? colors.danger : colors.accent;

  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: colors.surfaceElevated,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: badgeColor.withValues(alpha: 0.5)),
        ),
        duration: const Duration(seconds: 2),
        content: Row(
          children: [
            Icon(
              isError ? Icons.error_outline_rounded : Icons.check_circle_rounded,
              color: badgeColor,
              size: 19,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                trimmed,
                style: TextStyle(
                  color: colors.textPrimary,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
}

class AppProcessingBar extends StatelessWidget {
  final bool isProcessing;

  const AppProcessingBar({super.key, required this.isProcessing});

  @override
  Widget build(BuildContext context) {
    if (!isProcessing) return const SizedBox.shrink();
    final colors = context.appColors;
    return LinearProgressIndicator(
      minHeight: 3,
      color: colors.accent,
      backgroundColor: colors.accent.withValues(alpha: 0.16),
    );
  }
}
