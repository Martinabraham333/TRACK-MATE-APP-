import 'dart:async';
import 'package:flutter/material.dart';
import 'package:track_mate/CONSTANTS.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/fintech_ui.dart';

Future<void> showRestTimerSheet(BuildContext context) {
  final colors = context.appColors;
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: colors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => const _RestTimerSheet(),
  );
}

class _RestTimerSheet extends StatefulWidget {
  const _RestTimerSheet();

  @override
  State<_RestTimerSheet> createState() => _RestTimerSheetState();
}

class _RestTimerSheetState extends State<_RestTimerSheet> {
  int _totalSeconds = 60;
  int _remainingSeconds = 60;
  bool _isRunning = false;
  bool _hasStarted = false;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _selectDuration(int seconds) {
    _timer?.cancel();
    setState(() {
      _totalSeconds = seconds;
      _remainingSeconds = seconds;
      _isRunning = false;
      _hasStarted = false;
    });
  }

  void _startOrResume() {
    if (_remainingSeconds <= 0) {
      setState(() => _remainingSeconds = _totalSeconds);
    }
    _timer?.cancel();
    setState(() {
      _isRunning = true;
      _hasStarted = true;
    });
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_remainingSeconds <= 1) {
        t.cancel();
        setState(() {
          _remainingSeconds = 0;
          _isRunning = false;
        });
      } else {
        setState(() {
          _remainingSeconds--;
        });
      }
    });
  }

  void _pause() {
    _timer?.cancel();
    setState(() {
      _isRunning = false;
    });
  }

  void _reset() {
    _timer?.cancel();
    setState(() {
      _remainingSeconds = _totalSeconds;
      _isRunning = false;
      _hasStarted = false;
    });
  }

  Future<void> _pickCustomDuration() async {
    final controller = TextEditingController(text: '$_totalSeconds');
    final custom = await showDialog<int>(
      context: context,
      builder: (dialogCtx) {
        final colors = dialogCtx.appColors;
        return AlertDialog(
          backgroundColor: colors.surface,
          title: Text(
            'Custom Rest Duration',
            style: TextStyle(color: colors.textPrimary, fontSize: 17),
          ),
          content: TextField(
            controller: controller,
            keyboardType: TextInputType.number,
            autofocus: true,
            style: TextStyle(color: colors.textPrimary),
            decoration: InputDecoration(
              labelText: 'Seconds (e.g. 45 or 120)',
              labelStyle: TextStyle(color: colors.textSecondary),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogCtx),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () {
                final val = int.tryParse(controller.text.trim());
                if (val != null && val > 0 && val <= 3600) {
                  Navigator.pop(dialogCtx, val);
                }
              },
              child: const Text('Set'),
            ),
          ],
        );
      },
    );
    if (custom != null && mounted) {
      _selectDuration(custom);
    }
  }

  String _formatTime(int sec) {
    final m = (sec ~/ 60).toString().padLeft(2, '0');
    final s = (sec % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final double progress =
        _totalSeconds > 0 ? (_remainingSeconds / _totalSeconds).clamp(0.0, 1.0) : 0.0;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          12,
          20,
          MediaQuery.of(context).viewInsets.bottom + 24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SheetHeader(
              title: 'Rest Timer',
              subtitle: 'Take a short break between sets',
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: 148,
              height: 148,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  SizedBox(
                    width: 140,
                    height: 140,
                    child: CircularProgressIndicator(
                      value: progress,
                      strokeWidth: 9,
                      backgroundColor: colors.border.withValues(alpha: 0.45),
                      valueColor: AlwaysStoppedAnimation<Color>(
                        _remainingSeconds == 0 ? colors.accent : colors.accentCyan,
                      ),
                    ),
                  ),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _formatTime(_remainingSeconds),
                        style: TextStyle(
                          color: colors.textPrimary,
                          fontSize: 32,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.5,
                        ),
                      ),
                      Text(
                        _remainingSeconds == 0
                            ? 'Rest Done!'
                            : (_isRunning ? 'Resting...' : 'Ready'),
                        style: TextStyle(
                          color: colors.textSecondary,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                for (final sec in [30, 60, 90])
                  ChoiceChip(
                    label: Text('${sec}s'),
                    selected: _totalSeconds == sec,
                    selectedColor: colors.accent.withValues(alpha: 0.18),
                    labelStyle: TextStyle(
                      color: _totalSeconds == sec
                          ? colors.accent
                          : colors.textSecondary,
                      fontWeight: FontWeight.w700,
                    ),
                    onSelected: (_) => _selectDuration(sec),
                  ),
                ActionChip(
                  label: const Text('Custom'),
                  avatar: Icon(Icons.edit_rounded, size: 15, color: colors.accentCyan),
                  onPressed: _pickCustomDuration,
                ),
              ],
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _reset,
                    icon: Icon(Icons.refresh_rounded, color: colors.textSecondary),
                    label: Text(
                      'Reset',
                      style: TextStyle(
                        color: colors.textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      side: BorderSide(color: colors.border),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: ElevatedButton.icon(
                    onPressed: _isRunning ? _pause : _startOrResume,
                    icon: Icon(
                      _isRunning ? Icons.pause_rounded : Icons.play_arrow_rounded,
                      color: colors.onAccent,
                    ),
                    label: Text(
                      _isRunning
                          ? 'Pause'
                          : (_hasStarted && _remainingSeconds > 0
                              ? 'Resume'
                              : 'Start'),
                      style: TextStyle(
                        color: colors.onAccent,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: colors.accent,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
