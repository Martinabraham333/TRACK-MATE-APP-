import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:track_mate/CONSTANTS.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/custom_alert_box.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/custome_button.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/fintech_ui.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/yes_or_no_widget.dart';
import 'package:track_mate/NOTIFICATIONS/SERVICES/notification_service.dart';
import 'package:track_mate/REMINDERS/BLOC/reminder_bloc.dart';
import 'package:track_mate/REMINDERS/MODELS/reminder_model.dart';

class ReminderEditorPage extends StatefulWidget {
  final ReminderModel? existing;
  final DateTime? initialDate;

  const ReminderEditorPage({super.key, this.existing, this.initialDate});

  @override
  State<ReminderEditorPage> createState() => _ReminderEditorPageState();
}

class _ReminderEditorPageState extends State<ReminderEditorPage> {
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _descController = TextEditingController();

  late DateTime _selectedDate;
  late TimeOfDay _selectedTime;
  late String _soundName;
  late bool _isCompleted;

  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    if (existing != null) {
      _titleController.text = existing.title;
      _descController.text = existing.description;
      final dt = existing.scheduledDateTime;
      _selectedDate = DateTime(dt.year, dt.month, dt.day);
      _selectedTime = TimeOfDay(hour: dt.hour, minute: dt.minute);
      _soundName = existing.soundName;
      _isCompleted = existing.isCompleted;
    } else {
      final now = DateTime.now();
      final defaultTime = now.add(const Duration(minutes: 10));
      final baseDate = widget.initialDate ?? defaultTime;
      _selectedDate = DateTime(baseDate.year, baseDate.month, baseDate.day);
      final isToday = _selectedDate.year == now.year &&
          _selectedDate.month == now.month &&
          _selectedDate.day == now.day;
      _selectedTime = isToday
          ? TimeOfDay(hour: defaultTime.hour, minute: defaultTime.minute)
          : const TimeOfDay(hour: 9, minute: 0);
      _soundName = kReminderSounds.first.resourceName;
      _isCompleted = false;
      _loadDefaultSound();
    }
  }

  Future<void> _loadDefaultSound() async {
    final prefs = await NotificationService.instance.loadPreferences();
    if (!mounted) return;
    setState(() => _soundName = prefs.personalReminderSound);
  }

  Future<void> _onSoundTapped(String soundName) async {
    setState(() => _soundName = soundName);
    await NotificationService.instance.previewReminderSound(soundName);
    final prefs = await NotificationService.instance.loadPreferences();
    if (prefs.personalReminderSound != soundName) {
      await NotificationService.instance.savePreferences(
        prefs.copyWith(personalReminderSound: soundName),
      );
    }
  }

  @override
  void dispose() {
    NotificationService.instance.stopReminderSoundPreview();
    _titleController.dispose();
    _descController.dispose();
    super.dispose();
  }

  DateTime get _combinedDateTime => DateTime(
        _selectedDate.year,
        _selectedDate.month,
        _selectedDate.day,
        _selectedTime.hour,
        _selectedTime.minute,
      );

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final initial = _selectedDate.isBefore(today) ? today : _selectedDate;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: today,
      lastDate: DateTime(now.year + 10, 12, 31),
    );
    if (picked != null && mounted) {
      setState(() => _selectedDate = picked);
    }
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _selectedTime,
    );
    if (picked != null && mounted) {
      setState(() => _selectedTime = picked);
    }
  }

  Future<void> _save() async {
    final title = _titleController.text.trim();
    if (title.isEmpty) {
      alertBoxMessage(context, 'Please enter a reminder title.');
      return;
    }

    final scheduled = _combinedDateTime;
    if (!_isCompleted && scheduled.isBefore(DateTime.now())) {
      alertBoxMessage(
        context,
        'Please select a future date and time for this reminder.',
      );
      return;
    }

    if (!_isCompleted) {
      await NotificationService.instance
          .requestPermissions(requestExactAlarms: true);
      if (!mounted) return;
    }

    if (_isEdit) {
      context.read<ReminderBloc>().add(
            UpdateReminderEvent(
              id: widget.existing!.id,
              title: title,
              description: _descController.text.trim(),
              scheduledAt: scheduled,
              isCompleted: _isCompleted,
              soundName: _soundName,
            ),
          );
    } else {
      context.read<ReminderBloc>().add(
            AddReminderEvent(
              title: title,
              description: _descController.text.trim(),
              scheduledAt: scheduled,
              soundName: _soundName,
            ),
          );
    }
    Navigator.pop(context);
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
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: Icon(Icons.arrow_back_rounded, color: colors.textPrimary),
        ),
        title: Text(
          _isEdit ? 'Edit Reminder' : 'New Reminder',
          style: TextStyle(
            color: colors.textPrimary,
            fontSize: 19,
            fontWeight: FontWeight.w700,
          ),
        ),
        actions: [
          if (_isEdit)
            IconButton(
              tooltip: 'Delete Reminder',
              onPressed: () async {
                final confirm = await yes_or_no_alert(
                  context,
                  'Delete Reminder',
                  "Are you sure you want to delete '${widget.existing!.title}'?",
                );
                if (confirm == true && context.mounted) {
                  context
                      .read<ReminderBloc>()
                      .add(DeleteReminderEvent(widget.existing!.id));
                  Navigator.pop(context);
                }
              },
              icon: Icon(
                Icons.delete_outline_rounded,
                color: colors.danger,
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
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Reminder Title *',
                      style: TextStyle(
                        color: colors.textSecondary,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    TextField(
                      controller: _titleController,
                      style: TextStyle(
                        color: colors.textPrimary,
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                      cursorColor: colors.accent,
                      decoration: InputDecoration(
                        hintText: 'e.g., Team Meeting',
                        hintStyle: TextStyle(color: colors.textMuted),
                        border: InputBorder.none,
                      ),
                    ),
                    Divider(color: colors.border),
                    const SizedBox(height: 6),
                    Text(
                      'Description (Optional)',
                      style: TextStyle(
                        color: colors.textSecondary,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    TextField(
                      controller: _descController,
                      minLines: 3,
                      maxLines: 5,
                      style: TextStyle(
                        color: colors.textPrimary,
                        fontSize: 14.5,
                        height: 1.4,
                      ),
                      cursorColor: colors.accent,
                      decoration: InputDecoration(
                        hintText: 'Discuss the new project requirements...',
                        hintStyle: TextStyle(color: colors.textMuted),
                        border: InputBorder.none,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: _PickerTile(
                      icon: Icons.calendar_today_rounded,
                      label: 'Date *',
                      value: DateFormat('MMM dd, yyyy').format(_selectedDate),
                      color: colors.accent,
                      onTap: _pickDate,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _PickerTile(
                      icon: Icons.access_time_rounded,
                      label: 'Time *',
                      value: DateFormat('hh:mm a').format(_combinedDateTime),
                      color: colors.accentCyan,
                      onTap: _pickTime,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              FintechCard(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Notification Sound',
                      style: TextStyle(
                        color: colors.textPrimary,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: kReminderSounds.map((sound) {
                        final selected = _soundName == sound.resourceName;
                        return ChoiceChip(
                          label: Text(sound.label),
                          selected: selected,
                          selectedColor: colors.accent.withValues(alpha: 0.18),
                          backgroundColor: colors.surfaceElevated,
                          labelStyle: TextStyle(
                            color: selected
                                ? colors.accent
                                : colors.textSecondary,
                            fontWeight:
                                selected ? FontWeight.w700 : FontWeight.w500,
                            fontSize: 12.5,
                          ),
                          side: BorderSide(
                            color: selected ? colors.accent : colors.border,
                          ),
                          onSelected: (_) => _onSoundTapped(sound.resourceName),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
              if (_isEdit) ...[
                const SizedBox(height: 14),
                FintechCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 6,
                  ),
                  child: SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    value: _isCompleted,
                    activeTrackColor: colors.accent,
                    title: Text(
                      'Mark as Completed',
                      style: TextStyle(
                        color: colors.textPrimary,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    subtitle: Text(
                      'Stops any pending notification for this reminder',
                      style: TextStyle(
                        color: colors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                    onChanged: (v) => setState(() => _isCompleted = v),
                  ),
                ),
              ],
              const SizedBox(height: 22),
              CustomButton(
                title: _isEdit ? 'Update Reminder' : 'Save Reminder',
                width: double.infinity,
                ontap: _save,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PickerTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color color;
  final VoidCallback onTap;

  const _PickerTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: FintechCard(
        padding: const EdgeInsets.all(14),
        borderRadius: 18,
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: color, size: 18),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      color: colors.textSecondary,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: colors.textPrimary,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
