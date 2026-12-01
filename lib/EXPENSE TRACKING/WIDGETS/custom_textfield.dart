import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:track_mate/CONSTANTS.dart';

class CustomTextField extends StatelessWidget {
  final TextEditingController controller;
  final String? hintText;
  final IconData? icon;
  final double widthSize;
  final bool? readonly;
  final VoidCallback? ontap;
  final VoidCallback? textFieldOnTap;
  final int maxLines;
  final int? minLines;
  final TextInputType? keyboardType;

  const CustomTextField({
    super.key,
    required this.controller,
    required this.hintText,
    required this.widthSize,
    this.icon,
    this.readonly,
    this.ontap,
    this.textFieldOnTap,
    this.maxLines = 1,
    this.minLines,
    this.keyboardType,
  });

  @override
  Widget build(BuildContext context) {
    final bool isMultiLine = maxLines > 1;
    final colors = context.appColors;
    return Container(
      width: widthSize,
      constraints: BoxConstraints(minHeight: isMultiLine ? 92 : 52),
      decoration: BoxDecoration(
        color: colors.surfaceElevated,
        border: Border.all(color: colors.border),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Center(
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: 14,
            vertical: isMultiLine ? 10 : 2,
          ),
          child: TextField(
            onTap: textFieldOnTap ?? ontap,
            readOnly: readonly ?? false,
            cursorColor: colors.accent,
            controller: controller,
            maxLines: maxLines,
            minLines: minLines,
            keyboardType: keyboardType,
            style: TextStyle(
              color: colors.textPrimary,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
            decoration: InputDecoration(
              isDense: true,
              hintStyle: TextStyle(
                color: colors.textMuted,
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
              hintText: hintText,
              border: InputBorder.none,
              suffixIcon: icon == null
                  ? null
                  : GestureDetector(
                      onTap: ontap,
                      child: Icon(
                        icon,
                        color: colors.accent,
                        size: 20,
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class CustomDateTextField extends StatelessWidget {
  final TextEditingController controller;
  final String? hintText;
  final double widthSize;
  final bool? readonly;
  final Function(dynamic) ontap;

  const CustomDateTextField({
    super.key,
    required this.controller,
    required this.hintText,
    required this.widthSize,
    this.readonly,
    required this.ontap,
  });

  Future<void> _pickDate(BuildContext context) async {
    final colors = context.appColors;
    final baseTheme = Theme.of(context);
    DateTime? selectDate = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      builder: (BuildContext context, Widget? child) {
        return Theme(
          data: baseTheme.copyWith(
            colorScheme: baseTheme.colorScheme.copyWith(
              primary: colors.accent,
              onPrimary: colors.onAccent,
              surface: colors.surface,
              onSurface: colors.textPrimary,
            ),
            dialogTheme: DialogThemeData(
              backgroundColor: colors.surface,
            ),
          ),
          child: child!,
        );
      },
    );

    if (selectDate != null) {
      String formattedDate = DateFormat('MMM dd yyyy').format(selectDate);
      await ontap(formattedDate);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Container(
      width: widthSize,
      constraints: const BoxConstraints(minHeight: 52),
      decoration: BoxDecoration(
        color: colors.surfaceElevated,
        border: Border.all(color: colors.border),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
          child: TextField(
            readOnly: readonly ?? false,
            onTap: () => _pickDate(context),
            cursorColor: colors.accent,
            controller: controller,
            style: TextStyle(
              color: colors.textPrimary,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
            decoration: InputDecoration(
              isDense: true,
              hintStyle: TextStyle(
                color: colors.textMuted,
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
              hintText: hintText,
              border: InputBorder.none,
              suffixIcon: GestureDetector(
                onTap: () => _pickDate(context),
                child: Icon(
                  Icons.calendar_month_rounded,
                  color: colors.accent,
                  size: 20,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class expenseFilterTextField extends StatelessWidget {
  final TextEditingController controller;
  final String? hintText;
  final double widthSize;
  final bool? readonly;
  final VoidCallback? ontap;
  final VoidCallback? textFieldOnTap;

  const expenseFilterTextField({
    super.key,
    required this.controller,
    required this.hintText,
    required this.widthSize,
    this.readonly,
    this.ontap,
    this.textFieldOnTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Container(
      width: widthSize,
      height: 44,
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border.all(color: colors.border),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: TextField(
            onTap: textFieldOnTap ?? ontap,
            readOnly: readonly ?? false,
            cursorColor: colors.accent,
            controller: controller,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: colors.textPrimary,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
            decoration: InputDecoration(
              isDense: true,
              hintStyle: TextStyle(
                color: colors.textSecondary,
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
              hintText: hintText,
              border: InputBorder.none,
            ),
          ),
        ),
      ),
    );
  }
}
