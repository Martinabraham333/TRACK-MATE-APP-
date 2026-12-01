import 'package:flutter/material.dart';
import 'package:track_mate/CONSTANTS.dart';

class CustomButton extends StatelessWidget {
  final String title;
  final VoidCallback ontap;
  final double width;
  const CustomButton({
    super.key,
    required this.title,
    required this.ontap,
    required this.width,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return SizedBox(
      width: width,
      height: 52,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: colors.accentGradient,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: colors.accent.withValues(alpha: 0.25),
              blurRadius: 14,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: ontap,
            child: Center(
              child: Text(
                title,
                style: TextStyle(
                  color: colors.onAccent,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.2,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class RefreshButton extends StatelessWidget {
  final String title;
  final VoidCallback ontap;

  const RefreshButton({
    super.key,
    required this.title,
    required this.ontap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Material(
      color: colors.surfaceElevated,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: ontap,
        child: Container(
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: colors.accent.withValues(alpha: 0.35),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.refresh_rounded,
                color: colors.accent,
                size: 18,
              ),
              const SizedBox(width: 6),
              Text(
                title,
                style: TextStyle(
                  color: colors.textPrimary,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class CalButton extends StatelessWidget {
  final String title;
  final VoidCallback ontap;

  const CalButton({
    super.key,
    required this.title,
    required this.ontap,
  });

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final colors = context.appColors;
    final bool isOperator = ['+', '-', '*', '/', '<'].contains(title);
    final double btnSize = (width * 0.14).clamp(48.0, 62.0);
    return Material(
      color: isOperator
          ? colors.accent.withValues(alpha: 0.16)
          : colors.surfaceElevated,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: ontap,
        child: Container(
          width: btnSize,
          height: btnSize,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isOperator
                  ? colors.accent.withValues(alpha: 0.35)
                  : colors.border,
            ),
          ),
          child: Center(
            child: Text(
              title,
              style: TextStyle(
                color: isOperator ? colors.accent : colors.textPrimary,
                fontSize: 19,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class ClearButton extends StatelessWidget {
  final String title;
  final VoidCallback ontap;

  const ClearButton({
    super.key,
    required this.title,
    required this.ontap,
  });

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final colors = context.appColors;
    final bool isPrimary = title == 'Enter' || title == '=';
    final bool isClear = title == 'Clear';
    return Material(
      color: title == 'Enter'
          ? colors.accent
          : isClear
              ? colors.danger.withValues(alpha: 0.15)
              : colors.surfaceElevated,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: ontap,
        child: Container(
          width: (width * 0.21).clamp(72.0, 100.0),
          height: 50,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: title == 'Enter'
                  ? colors.accent
                  : isClear
                      ? colors.danger.withValues(alpha: 0.35)
                      : colors.border,
            ),
          ),
          child: Center(
            child: Text(
              title,
              style: TextStyle(
                color: title == 'Enter'
                    ? colors.onAccent
                    : isClear
                        ? colors.danger
                        : isPrimary
                            ? colors.accent
                            : colors.textPrimary,
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
