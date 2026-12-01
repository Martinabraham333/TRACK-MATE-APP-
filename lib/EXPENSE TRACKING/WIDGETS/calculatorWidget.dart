import 'package:flutter/material.dart';
import 'package:track_mate/CONSTANTS.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/custome_button.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/fintech_ui.dart';

class CalculatorWidget extends StatefulWidget {
  final Function ontap;
  const CalculatorWidget({super.key, required this.ontap});

  @override
  State<CalculatorWidget> createState() => _CalculatorWidgetState();
}

class _CalculatorWidgetState extends State<CalculatorWidget> {
  final TextEditingController _displayController = TextEditingController();
  double resultVar = 0.0;

  @override
  void dispose() {
    _displayController.dispose();
    super.dispose();
  }

  void clear() {
    _displayController.clear();
    setState(() {
      resultVar = 0.0;
    });
  }

  void _appendOperator(String op) {
    final text = _displayController.text;
    if (text.isEmpty || text.endsWith(' ')) return;
    setState(() {
      _displayController.text = "$text $op ";
    });
  }

  void _appendToken(String token) {
    setState(() {
      _displayController.text = "${_displayController.text}$token";
    });
  }

  void _backspace() {
    final text = _displayController.text;
    if (text.isEmpty) return;
    setState(() {
      if (text.endsWith(' + ') ||
          text.endsWith(' - ') ||
          text.endsWith(' * ') ||
          text.endsWith(' / ')) {
        _displayController.text = text.substring(0, text.length - 3);
      } else {
        _displayController.text = text.substring(0, text.length - 1);
      }
    });
  }

  double _evaluateExpression() {
    final text = _displayController.text.trim();
    if (text.isEmpty) return 0.0;
    final tokens = text.split(' ').where((e) => e.isNotEmpty).toList();
    if (tokens.isEmpty) return 0.0;

    final first = double.tryParse(tokens[0]);
    if (first == null) return 0.0;

    double value = first;
    for (int i = 1; i < tokens.length - 1; i += 2) {
      final op = tokens[i];
      final next = double.tryParse(tokens[i + 1]);
      if (next == null) break;
      if (op == '+') {
        value += next;
      } else if (op == '-') {
        value -= next;
      } else if (op == '*') {
        value *= next;
      } else if (op == '/') {
        if (next != 0) value /= next;
      }
    }
    return value;
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final colors = context.appColors;
    return AlertDialog(
      backgroundColor: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: colors.border),
      ),
      contentPadding: const EdgeInsets.all(18),
      content: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: AppResponsive.dialogWidth(width),
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Text(
                    "Amount Calculator",
                    style: TextStyle(
                      color: colors.textPrimary,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: Icon(
                      Icons.close_rounded,
                      color: colors.textSecondary,
                      size: 20,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: colors.background,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: colors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    TextField(
                      maxLines: 2,
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        color: colors.textSecondary,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                      readOnly: true,
                      controller: _displayController,
                      decoration: InputDecoration(
                        isDense: true,
                        hintText: "0",
                        hintStyle: TextStyle(color: colors.textMuted),
                        border: InputBorder.none,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      resultVar == 0.0
                          ? "₹0"
                          : "₹${resultVar.toStringAsFixed(resultVar == resultVar.roundToDouble() ? 0 : 2)}",
                      style: TextStyle(
                        color: colors.accent,
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.5,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  CalButton(title: "+", ontap: () => _appendOperator("+")),
                  CalButton(title: "-", ontap: () => _appendOperator("-")),
                  CalButton(title: "*", ontap: () => _appendOperator("*")),
                  CalButton(title: "/", ontap: () => _appendOperator("/")),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  CalButton(title: "1", ontap: () => _appendToken("1")),
                  CalButton(title: "2", ontap: () => _appendToken("2")),
                  CalButton(title: "3", ontap: () => _appendToken("3")),
                  CalButton(title: "4", ontap: () => _appendToken("4")),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  CalButton(title: "5", ontap: () => _appendToken("5")),
                  CalButton(title: "6", ontap: () => _appendToken("6")),
                  CalButton(title: "7", ontap: () => _appendToken("7")),
                  CalButton(title: "8", ontap: () => _appendToken("8")),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  CalButton(title: "9", ontap: () => _appendToken("9")),
                  CalButton(title: "0", ontap: () => _appendToken("0")),
                  CalButton(title: ".", ontap: () => _appendToken(".")),
                  CalButton(title: "<", ontap: _backspace),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  ClearButton(title: "Clear", ontap: clear),
                  ClearButton(
                    title: "Enter",
                    ontap: () {
                      final evaluated = _evaluateExpression();
                      widget.ontap(evaluated.toString());
                      Navigator.pop(context);
                    },
                  ),
                  ClearButton(
                    title: "=",
                    ontap: () {
                      setState(() {
                        resultVar = _evaluateExpression();
                      });
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class CalText extends StatelessWidget {
  final String text;

  const CalText({
    super.key,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    return Text(
      text,
      style: TextStyle(
        color: context.appColors.textPrimary,
        fontSize: width * 0.05,
        fontWeight: FontWeight.bold,
      ),
    );
  }
}
