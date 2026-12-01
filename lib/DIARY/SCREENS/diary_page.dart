import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:track_mate/CONSTANTS.dart';
import 'package:track_mate/DIARY/BLOC/diary_bloc.dart';
import 'package:track_mate/DIARY/MODELS/diary_model.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/custom_alert_box.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/custome_button.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/fintech_ui.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/yes_or_no_widget.dart';

class DiaryPage extends StatefulWidget {
  const DiaryPage({super.key});

  @override
  State<DiaryPage> createState() => _DiaryPageState();
}

class _DiaryPageState extends State<DiaryPage> {
  final TextEditingController _passcodeController = TextEditingController();
  final TextEditingController _confirmController = TextEditingController();
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _contentController = TextEditingController();
  final TextEditingController _searchController = TextEditingController();

  bool _showSearch = false;
  bool _obscurePasscode = true;
  String _selectedMood = 'Calm';
  String _loadedDateKey = '';

  static const List<String> _moods = [
    'Calm',
    'Happy',
    'Focused',
    'Grateful',
    'Tired',
    'Stressed',
  ];

  @override
  void initState() {
    super.initState();
    context.read<DiaryBloc>().add(const CheckDiaryLockEvent());
  }

  @override
  void dispose() {
    _passcodeController.dispose();
    _confirmController.dispose();
    _titleController.dispose();
    _contentController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _syncEditorFromState(DiaryUnlocked state) {
    final dateKey = DiaryBloc.formatKey(state.selectedDate);
    if (_loadedDateKey != dateKey) {
      _loadedDateKey = dateKey;
      final entry = state.selectedEntry;
      _titleController.text = state.draftTitle ?? entry?.title ?? '';
      _contentController.text = state.draftContent ?? entry?.content ?? '';
      _selectedMood = state.draftMood ?? entry?.mood ?? 'Calm';
    }
  }

  void _openCalendarSheet(DiaryUnlocked state) {
    final entryDates = state.allEntries.map((e) => e.date).toSet();
    DateTime viewMonth =
        DateTime(state.selectedDate.year, state.selectedDate.month);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.appColors.surface,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (sheetContext, setSheetState) {
            final colors = sheetContext.appColors;
            final daysInMonth =
                DateTime(viewMonth.year, viewMonth.month + 1, 0).day;
            final leadingEmpty =
                DateTime(viewMonth.year, viewMonth.month, 1).weekday - 1;

            return Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SheetHeader(
                    title: "Diary Calendar",
                    subtitle: "Highlighted dates contain an encrypted entry",
                  ),
                  Row(
                    children: [
                      IconButton(
                        onPressed: () {
                          setSheetState(() {
                            viewMonth =
                                DateTime(viewMonth.year, viewMonth.month - 1);
                          });
                        },
                        icon: Icon(
                          Icons.chevron_left_rounded,
                          color: colors.textPrimary,
                        ),
                      ),
                      Expanded(
                        child: Center(
                          child: Text(
                            DateFormat('MMMM yyyy').format(viewMonth),
                            style: TextStyle(
                              color: colors.textPrimary,
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () {
                          setSheetState(() {
                            viewMonth =
                                DateTime(viewMonth.year, viewMonth.month + 1);
                          });
                        },
                        icon: Icon(
                          Icons.chevron_right_rounded,
                          color: colors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 7,
                      mainAxisSpacing: 8,
                      crossAxisSpacing: 8,
                    ),
                    itemCount: leadingEmpty + daysInMonth,
                    itemBuilder: (context, index) {
                      if (index < leadingEmpty) return const SizedBox.shrink();
                      final day = index - leadingEmpty + 1;
                      final date = DateTime(viewMonth.year, viewMonth.month, day);
                      final key = DiaryBloc.formatKey(date);
                      final hasEntry = entryDates.contains(key);
                      final isSelected =
                          key == DiaryBloc.formatKey(state.selectedDate);

                      return GestureDetector(
                        onTap: () {
                          _loadedDateKey = '';
                          context
                              .read<DiaryBloc>()
                              .add(SelectDiaryDateEvent(date));
                          Navigator.pop(sheetContext);
                        },
                        child: Container(
                          decoration: BoxDecoration(
                            color: isSelected
                                ? colors.accent
                                : hasEntry
                                    ? colors.accent.withValues(alpha: 0.16)
                                    : colors.surfaceElevated,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: hasEntry || isSelected
                                  ? colors.accent
                                  : colors.border,
                            ),
                          ),
                          child: Center(
                            child: Text(
                              "$day",
                              style: TextStyle(
                                color: isSelected
                                    ? colors.onAccent
                                    : hasEntry
                                        ? colors.accent
                                        : colors.textPrimary,
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _openSecuritySettings(DiaryUnlocked state) {
    showModalBottomSheet(
      context: context,
      backgroundColor: context.appColors.surface,
      builder: (sheetContext) {
        final colors = sheetContext.appColors;
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SheetHeader(
                title: "Diary Security",
                subtitle: "AES-256-GCM encrypted at rest in local storage",
              ),
              SwitchListTile(
                value: state.requireOnEveryOpen,
                activeThumbColor: colors.accent,
                title: Text(
                  "Lock on every open",
                  style: TextStyle(
                    color: colors.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                subtitle: Text(
                  "Require passcode each time you open Personal Diary",
                  style: TextStyle(color: colors.textSecondary, fontSize: 12.5),
                ),
                onChanged: (val) {
                  context.read<DiaryBloc>().add(UpdateLockPolicyEvent(val));
                  Navigator.pop(sheetContext);
                },
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: colors.danger,
                  side: BorderSide(color: colors.danger),
                  minimumSize: const Size(double.infinity, 48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: () {
                  Navigator.pop(sheetContext);
                  _confirmResetDiary();
                },
                icon: const Icon(Icons.lock_reset_rounded),
                label: const Text("Reset Passcode & Diary Key"),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _confirmResetDiary() async {
    final confirm = await yes_or_no_alert(
      context,
      "Reset Diary Passcode?",
      "Resetting your encryption credentials permanently destroys the original encryption key. All previously encrypted diary entries will be unrecoverable and deleted.",
    );
    if (confirm == true && mounted) {
      _passcodeController.clear();
      _confirmController.clear();
      _titleController.clear();
      _contentController.clear();
      _loadedDateKey = '';
      context.read<DiaryBloc>().add(const ResetDiaryEvent());
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return BlocConsumer<DiaryBloc, DiaryState>(
      listener: (context, state) {
        if (state is DiaryUnlocked) {
          _syncEditorFromState(state);
          if (state.message.isNotEmpty) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(state.message),
                backgroundColor: colors.accent,
                behavior: SnackBarBehavior.floating,
              ),
            );
          }
        }
      },
      builder: (context, state) {
        if (state is DiaryInitial) {
          return Scaffold(
            backgroundColor: colors.background,
            body: Center(
              child: CircularProgressIndicator(color: colors.accent),
            ),
          );
        }

        if (state is DiaryLocked) {
          return _buildLockedScreen(context, state);
        }

        if (state is DiaryError) {
          return Scaffold(
            backgroundColor: colors.background,
            appBar: AppBar(backgroundColor: colors.background),
            body: EmptyStateCard(
              icon: Icons.error_outline_rounded,
              title: "Diary Error",
              subtitle: state.message,
            ),
          );
        }

        final unlocked = state as DiaryUnlocked;
        return _buildUnlockedScreen(context, unlocked);
      },
    );
  }

  Widget _buildLockedScreen(BuildContext context, DiaryLocked state) {
    final colors = context.appColors;
    final width = MediaQuery.of(context).size.width;
    final bool isSetup = !state.hasPasscode;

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
          "Personal Diary",
          style: TextStyle(
            color: colors.textPrimary,
            fontSize: 19,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      body: Center(
        child: ResponsiveBody(
          child: SingleChildScrollView(
            padding: EdgeInsets.symmetric(horizontal: width * 0.06, vertical: 20),
          child: FintechCard(
            gradient: colors.heroGradient,
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: colors.accent.withValues(alpha: 0.14),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    isSetup ? Icons.enhanced_encryption_rounded : Icons.lock_rounded,
                    color: colors.accent,
                    size: 30,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  isSetup ? "Create Diary Passcode" : "Private Diary Locked",
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: colors.textPrimary,
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  isSetup
                      ? "Your diary entries are encrypted with AES-256-GCM. Choose a PIN or password (min 4 characters)."
                      : "Enter your passcode to decrypt and view your personal entries.",
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: colors.textSecondary,
                    fontSize: 13,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 22),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: colors.surfaceElevated,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: colors.border),
                  ),
                  child: TextField(
                    controller: _passcodeController,
                    obscureText: _obscurePasscode,
                    style: TextStyle(
                      color: colors.textPrimary,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                    cursorColor: colors.accent,
                    decoration: InputDecoration(
                      hintText: isSetup ? "Enter Passcode" : "Passcode / PIN",
                      hintStyle: TextStyle(color: colors.textMuted),
                      border: InputBorder.none,
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscurePasscode
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                          color: colors.textSecondary,
                        ),
                        onPressed: () => setState(
                            () => _obscurePasscode = !_obscurePasscode),
                      ),
                    ),
                  ),
                ),
                if (isSetup) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: colors.surfaceElevated,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: colors.border),
                    ),
                    child: TextField(
                      controller: _confirmController,
                      obscureText: _obscurePasscode,
                      style: TextStyle(
                        color: colors.textPrimary,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                      cursorColor: colors.accent,
                      decoration: InputDecoration(
                        hintText: "Confirm Passcode",
                        hintStyle: TextStyle(color: colors.textMuted),
                        border: InputBorder.none,
                      ),
                    ),
                  ),
                ],
                if (state.errorMessage.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    state.errorMessage,
                    style: TextStyle(
                      color: colors.danger,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
                const SizedBox(height: 22),
                CustomButton(
                  title: isSetup ? "Set Passcode & Open" : "Unlock Diary",
                  width: double.infinity,
                  ontap: () {
                    final code = _passcodeController.text;
                    if (isSetup) {
                      if (code.trim().length < 4) {
                        alertBoxMessage(context,
                            'Passcode must be at least 4 characters.');
                        return;
                      }
                      if (code != _confirmController.text) {
                        alertBoxMessage(context, 'Passcodes do not match.');
                        return;
                      }
                      context.read<DiaryBloc>().add(SetupPasscodeEvent(code));
                    } else {
                      context.read<DiaryBloc>().add(UnlockDiaryEvent(code));
                    }
                    _passcodeController.clear();
                    _confirmController.clear();
                  },
                ),
                if (!isSetup) ...[
                  const SizedBox(height: 12),
                  TextButton(
                    onPressed: _confirmResetDiary,
                    child: Text(
                      "Forgot Passcode? Reset Diary",
                      style: TextStyle(
                        color: colors.textSecondary,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          ),
        ),
      ),
    );
  }

  Widget _buildUnlockedScreen(BuildContext context, DiaryUnlocked state) {
    final colors = context.appColors;
    final width = MediaQuery.of(context).size.width;
    final dateKey = DiaryBloc.formatKey(state.selectedDate);
    final todayKey = DiaryBloc.formatKey(DateTime.now());
    final bool hasExisting = state.selectedEntry != null;

    return Scaffold(
      backgroundColor: colors.background,
      appBar: AppBar(
        backgroundColor: colors.background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          onPressed: () {
            if (state.requireOnEveryOpen) {
              context.read<DiaryBloc>().add(const LockDiaryEvent());
            }
            Navigator.pop(context);
          },
          icon: Icon(Icons.arrow_back_rounded, color: colors.textPrimary),
        ),
        title: Text(
          "Personal Diary",
          style: TextStyle(
            color: colors.textPrimary,
            fontSize: 19,
            fontWeight: FontWeight.w700,
          ),
        ),
        actions: [
          IconButton(
            tooltip: "Search entries",
            onPressed: () => setState(() => _showSearch = !_showSearch),
            icon: Icon(Icons.search_rounded, color: colors.textPrimary),
          ),
          IconButton(
            tooltip: "Calendar",
            onPressed: () => _openCalendarSheet(state),
            icon: Icon(Icons.calendar_month_rounded, color: colors.accent),
          ),
          IconButton(
            tooltip: "Security",
            onPressed: () => _openSecuritySettings(state),
            icon: Icon(Icons.shield_outlined, color: colors.textSecondary),
          ),
          IconButton(
            tooltip: "Lock",
            onPressed: () =>
                context.read<DiaryBloc>().add(const LockDiaryEvent()),
            icon: Icon(Icons.lock_outline_rounded, color: colors.warning),
          ),
        ],
      ),
      body: ResponsiveBody(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(width * 0.04, 8, width * 0.04, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_showSearch) ...[
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: colors.border),
                ),
                child: TextField(
                  controller: _searchController,
                  onChanged: (val) =>
                      context.read<DiaryBloc>().add(SearchDiaryEvent(val)),
                  style: TextStyle(color: colors.textPrimary, fontSize: 14),
                  cursorColor: colors.accent,
                  decoration: InputDecoration(
                    hintText: "Search encrypted entries...",
                    hintStyle: TextStyle(color: colors.textMuted),
                    prefixIcon:
                        Icon(Icons.search_rounded, color: colors.textSecondary),
                    suffixIcon: _searchController.text.isNotEmpty
                        ? IconButton(
                            icon: Icon(Icons.clear_rounded,
                                color: colors.textSecondary),
                            onPressed: () {
                              _searchController.clear();
                              context
                                  .read<DiaryBloc>()
                                  .add(const SearchDiaryEvent(''));
                            },
                          )
                        : null,
                    border: InputBorder.none,
                  ),
                ),
              ),
            ],

            // Date Selector Strip
            FintechCard(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              borderRadius: 16,
              child: Row(
                children: [
                  IconButton(
                    onPressed: () {
                      _loadedDateKey = '';
                      context.read<DiaryBloc>().add(
                            SelectDiaryDateEvent(
                              state.selectedDate
                                  .subtract(const Duration(days: 1)),
                            ),
                          );
                    },
                    icon: Icon(
                      Icons.chevron_left_rounded,
                      color: colors.textPrimary,
                    ),
                  ),
                  Expanded(
                    child: InkWell(
                      onTap: () => _openCalendarSheet(state),
                      child: Center(
                        child: Text(
                          dateKey == todayKey
                              ? "Today • ${DateFormat('MMM dd, yyyy').format(state.selectedDate)}"
                              : DateFormat('EEEE, MMM dd, yyyy')
                                  .format(state.selectedDate),
                          style: TextStyle(
                            color: colors.textPrimary,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () {
                      _loadedDateKey = '';
                      context.read<DiaryBloc>().add(
                            SelectDiaryDateEvent(
                              state.selectedDate.add(const Duration(days: 1)),
                            ),
                          );
                    },
                    icon: Icon(
                      Icons.chevron_right_rounded,
                      color: colors.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Calm Writing Editor Card
            FintechCard(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        hasExisting ? "Entry Recorded" : "New Daily Entry",
                        style: TextStyle(
                          color: hasExisting
                              ? colors.accent
                              : colors.textSecondary,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const Spacer(),
                      if (hasExisting)
                        IconButton(
                          tooltip: "Delete entry",
                          onPressed: () async {
                            final confirm = await yes_or_no_alert(
                              context,
                              "Delete Entry",
                              "Delete your diary entry for $dateKey?",
                            );
                            if (confirm == true && context.mounted) {
                              _loadedDateKey = '';
                              context
                                  .read<DiaryBloc>()
                                  .add(DeleteDiaryEntryEvent(dateKey));
                            }
                          },
                          icon: Icon(
                            Icons.delete_outline_rounded,
                            color: colors.danger,
                            size: 20,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: _moods.map((mood) {
                        final selected = mood == _selectedMood;
                        return Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(mood),
                            selected: selected,
                            selectedColor: colors.accent.withValues(alpha: 0.2),
                            backgroundColor: colors.surfaceElevated,
                            labelStyle: TextStyle(
                              color: selected
                                  ? colors.accent
                                  : colors.textSecondary,
                              fontSize: 12,
                              fontWeight:
                                  selected ? FontWeight.w700 : FontWeight.w500,
                            ),
                            side: BorderSide(
                              color: selected ? colors.accent : colors.border,
                            ),
                            onSelected: (_) {
                              setState(() => _selectedMood = mood);
                              context.read<DiaryBloc>().add(
                                    SaveDraftEvent(
                                      date: dateKey,
                                      title: _titleController.text,
                                      content: _contentController.text,
                                      mood: mood,
                                    ),
                                  );
                            },
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _titleController,
                    onChanged: (_) {
                      context.read<DiaryBloc>().add(
                            SaveDraftEvent(
                              date: dateKey,
                              title: _titleController.text,
                              content: _contentController.text,
                              mood: _selectedMood,
                            ),
                          );
                    },
                    style: TextStyle(
                      color: colors.textPrimary,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                    cursorColor: colors.accent,
                    decoration: InputDecoration(
                      hintText: "Entry title (optional)...",
                      hintStyle: TextStyle(color: colors.textMuted),
                      border: InputBorder.none,
                    ),
                  ),
                  Divider(color: colors.border, height: 12),
                  TextField(
                    controller: _contentController,
                    minLines: 7,
                    maxLines: 14,
                    onChanged: (_) {
                      context.read<DiaryBloc>().add(
                            SaveDraftEvent(
                              date: dateKey,
                              title: _titleController.text,
                              content: _contentController.text,
                              mood: _selectedMood,
                            ),
                          );
                    },
                    style: TextStyle(
                      color: colors.textPrimary,
                      fontSize: 15,
                      height: 1.55,
                    ),
                    cursorColor: colors.accent,
                    decoration: InputDecoration(
                      hintText: "Write your thoughts for today...",
                      hintStyle: TextStyle(color: colors.textMuted),
                      border: InputBorder.none,
                    ),
                  ),
                  const SizedBox(height: 16),
                  CustomButton(
                    title: hasExisting ? "Update Entry" : "Save Entry",
                    width: double.infinity,
                    ontap: () {
                      final body = _contentController.text.trim();
                      if (body.isEmpty) {
                        alertBoxMessage(
                            context, 'Write something before saving.');
                        return;
                      }
                      context.read<DiaryBloc>().add(
                            SaveDiaryEntryEvent(
                              date: dateKey,
                              title: _titleController.text.trim(),
                              content: body,
                              mood: _selectedMood,
                            ),
                          );
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),

            // Recent Diary Entries
            Text(
              state.searchQuery.isNotEmpty
                  ? "Search Results (${state.filteredEntries.length})"
                  : "Recent Entries (${state.filteredEntries.length})",
              style: TextStyle(
                color: colors.textPrimary,
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
            if (state.filteredEntries.isEmpty)
              EmptyStateCard(
                icon: Icons.menu_book_rounded,
                title: state.searchQuery.isNotEmpty
                    ? "No Matching Entries"
                    : "No Diary Entries Yet",
                subtitle: state.searchQuery.isNotEmpty
                    ? "Try a different keyword."
                    : "Your encrypted daily entries will appear here.",
              )
            else
              for (final entry in state.filteredEntries) ...[
                _DiaryHistoryTile(
                  entry: entry,
                  onTap: () {
                    final dt = DateTime.tryParse(entry.date);
                    if (dt != null) {
                      _loadedDateKey = '';
                      context.read<DiaryBloc>().add(SelectDiaryDateEvent(dt));
                    }
                  },
                ),
                const SizedBox(height: 10),
              ],
          ],
        ),
        ),
      ),
    );
  }
}

class _DiaryHistoryTile extends StatelessWidget {
  final DiaryEntryModel entry;
  final VoidCallback onTap;

  const _DiaryHistoryTile({required this.entry, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final parsed = DateTime.tryParse(entry.date);
    final dateLabel = parsed != null
        ? DateFormat('EEE, MMM dd yyyy').format(parsed)
        : entry.date;

    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: FintechCard(
        padding: const EdgeInsets.all(15),
        borderRadius: 18,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  dateLabel,
                  style: TextStyle(
                    color: colors.accent,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Spacer(),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                  decoration: BoxDecoration(
                    color: colors.accentSecondary.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    entry.mood,
                    style: TextStyle(
                      color: colors.accentSecondary,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            if (entry.title.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                entry.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: colors.textPrimary,
                  fontSize: 15.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
            const SizedBox(height: 4),
            Text(
              entry.content,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: colors.textSecondary,
                fontSize: 13,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
