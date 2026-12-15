import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:track_mate/AUTH/SCREENS/auth_screen.dart';
import 'package:track_mate/AUTH/SERVICES/auth_service.dart';
import 'package:track_mate/BACKUP/SCREENS/backup_restore_page.dart';
import 'package:track_mate/CONSTANTS.dart';
import 'package:track_mate/DATABASE.dart';
import 'package:track_mate/EXPENSE%20TRACKING/BLOC/BUDGET_BLOC/budget_bloc.dart';
import 'package:track_mate/EXPENSE%20TRACKING/BLOC/CATEGORY_BLOC/category_bloc.dart';
import 'package:track_mate/EXPENSE%20TRACKING/BLOC/EXPENSE_BLOC/expense_bloc.dart';
import 'package:track_mate/EXPENSE%20TRACKING/BLOC/INCOME_BLOC/income_bloc.dart';
import 'package:track_mate/EXPENSE%20TRACKING/SCREENS/expense_report.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/custom_alert_box.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/custom_textfield.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/custome_button.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/month_year_selection.dart';
import 'package:track_mate/EXPENSE%20TRACKING/WIDGETS/yes_or_no_widget.dart';
import 'package:track_mate/NOTES/BLOC/note_bloc.dart';
import 'package:track_mate/NOTIFICATIONS/SCREENS/notification_settings_page.dart';
import 'package:track_mate/PROFILE/MODELS/profile_model.dart';
import 'package:track_mate/PROFILE/SCREENS/profile_page.dart';
import 'package:track_mate/PROFILE/SERVICES/profile_controller.dart';
import 'package:track_mate/PROFILE/WIDGETS/profile_avatar.dart';
import 'package:track_mate/RECYCLE_BIN/SCREENS/recycle_bin_page.dart';
import 'package:track_mate/REMINDERS/BLOC/reminder_bloc.dart';
import 'package:track_mate/WORKOUT%20TRACKING/BLOC/workout_bloc.dart';

class DrawerWidget extends StatefulWidget {
  const DrawerWidget({super.key});

  @override
  State<DrawerWidget> createState() => _DrawerWidgetState();
}

class _DrawerWidgetState extends State<DrawerWidget> {
  final TextEditingController _monthController = TextEditingController();
  final TextEditingController _yearController = TextEditingController();
  String monthVar = '';
  dynamic yearVar = '';

  @override
  void dispose() {
    _monthController.dispose();
    _yearController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final themeController = ThemeProvider.of(context);
    final currentMode = themeController.themeMode;
    final profile =
        ProfileProvider.maybeOf(context)?.profile ?? const UserProfile();

    return Drawer(
      backgroundColor: colors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.horizontal(right: Radius.circular(28)),
      ),
      child: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: IntrinsicHeight(
                  child: Column(
                    children: [
            InkWell(
              borderRadius: BorderRadius.circular(22),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const ProfilePage()),
                );
              },
              child: Container(
                width: double.infinity,
                margin: const EdgeInsets.all(16),
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  gradient: colors.heroGradient,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: colors.border),
                ),
                child: Row(
                  children: [
                    ProfileAvatar(profile: profile, size: 48),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            profile.displayName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: colors.textPrimary,
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.3,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            profile.bio.trim().isNotEmpty
                                ? profile.bio.trim()
                                : "Thaalam Life Tracker • Tap to edit profile",
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: colors.textSecondary,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  "APPEARANCE",
                  style: TextStyle(
                    color: colors.textMuted,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.1,
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              child: Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: colors.surfaceElevated,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: colors.border),
                ),
                child: Column(
                  children: [
                    _ThemeOptionTile(
                      icon: Icons.light_mode_rounded,
                      emoji: "☀️",
                      label: "Light Mode",
                      selected: currentMode == ThemeMode.light,
                      onTap: () => themeController.setThemeMode(ThemeMode.light),
                    ),
                    const SizedBox(height: 4),
                    _ThemeOptionTile(
                      icon: Icons.dark_mode_rounded,
                      emoji: "🌙",
                      label: "Dark Mode",
                      selected: currentMode == ThemeMode.dark,
                      onTap: () => themeController.setThemeMode(ThemeMode.dark),
                    ),
                    const SizedBox(height: 4),
                    _ThemeOptionTile(
                      icon: Icons.settings_suggest_rounded,
                      emoji: "⚙️",
                      label: "System Default",
                      selected: currentMode == ThemeMode.system,
                      onTap: () =>
                          themeController.setThemeMode(ThemeMode.system),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  "TOOLS & DATA",
                  style: TextStyle(
                    color: colors.textMuted,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.1,
                  ),
                ),
              ),
            ),
            _DrawerActionTile(
              icon: Icons.person_rounded,
              iconColor: colors.accentSecondary,
              title: "Profile",
              subtitle: "Nickname, avatar & personal details",
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const ProfilePage()),
                );
              },
            ),
            _DrawerActionTile(
              icon: Icons.notifications_active_rounded,
              iconColor: colors.accent,
              title: "Notifications & Reminders",
              subtitle: "Daily smart reminders (9 AM – 9 PM)",
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const NotificationSettingsPage(),
                  ),
                );
              },
            ),
            _DrawerActionTile(
              icon: Icons.backup_rounded,
              iconColor: colors.accentCyan,
              title: "Backup & Restore",
              subtitle: "Phone storage & auto-backup (.tmbk)",
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const BackupRestorePage(),
                  ),
                );
              },
            ),
            _DrawerActionTile(
              icon: Icons.delete_outline_rounded,
              iconColor: colors.warning,
              title: "Recycle Bin",
              subtitle: "Restore deleted expenses, income, notes & reminders",
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const RecycleBinPage(),
                  ),
                );
              },
            ),
            _DrawerActionTile(
              icon: Icons.picture_as_pdf_rounded,
              iconColor: colors.accentCyan,
              title: "Expense Report",
              subtitle: "Export monthly PDF summary",
              onTap: () => _openReportDialog(context),
            ),
            _DrawerActionTile(
              icon: Icons.delete_sweep_rounded,
              iconColor: colors.danger,
              title: "Clear All Data",
              subtitle: "Reset categories, expenses & budgets",
              onTap: () async {
                bool? yesOrNo = await yes_or_no_alert(
                  context,
                  "Reset All Data",
                  "Are you sure you want to clear all expenses, budgets, and custom categories?",
                );
                if (yesOrNo == true) {
                  await resetDatabase();
                  await initDatabase();
                  if (!context.mounted) return;
                  BlocProvider.of<ExpenseBloc>(context).add(
                    ExpenseEvent.fetchExpense(
                      DateFormat('MMM').format(DateTime.now()),
                      DateFormat('yyyy').format(DateTime.now()),
                      DateFormat('MMM dd yyyy').format(DateTime.now()),
                      false,
                    ),
                  );
                  BlocProvider.of<CategoryBloc>(context)
                      .add(const FetchCategory());
                  context.read<IncomeBloc>().add(
                        LoadIncomeEvent(
                          month: DateFormat('MMM').format(DateTime.now()),
                          year: DateFormat('yyyy').format(DateTime.now()),
                        ),
                      );
                  BlocProvider.of<BudgetBloc>(context)
                      .add(const BudgetEvent.fetchBudget());
                  BlocProvider.of<WorkoutBloc>(context)
                      .add(const LoadWorkoutsEvent());
                  BlocProvider.of<NoteBloc>(context)
                      .add(const LoadNotesEvent());
                  BlocProvider.of<ReminderBloc>(context)
                      .add(const LoadRemindersEvent());
                }
              },
            ),
            _DrawerActionTile(
              icon: Icons.logout_rounded,
              iconColor: colors.danger,
              title: "Sign Out",
              subtitle: AuthService.instance.currentUser?.email ??
                  "Switch or sign out of account",
              onTap: () async {
                final confirm = await yes_or_no_alert(
                  context,
                  "Sign Out",
                  "Are you sure you want to sign out of your account?",
                );
                if (confirm == true) {
                  await AuthService.instance.signOut();
                  if (!context.mounted) return;
                  Navigator.of(context).pushAndRemoveUntil(
                    MaterialPageRoute(builder: (_) => const AuthScreen()),
                    (_) => false,
                  );
                }
              },
            ),
            const Spacer(),
                      Padding(
                        padding: const EdgeInsets.all(20),
                        child: Text(
                          "Thaalam Life Tracker • Firebase Cloud Sync",
                          style: TextStyle(
                            color: colors.textMuted,
                            fontSize: 11,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  void _openReportDialog(BuildContext context) {
    _monthController.text = DateFormat('MMMM').format(DateTime.now());
    _yearController.text = DateFormat('yyyy').format(DateTime.now());
    monthVar = DateFormat('MMM').format(DateTime.now());
    yearVar = DateFormat('yyyy').format(DateTime.now());

    showDialog(
      context: context,
      builder: (context) {
        final colors = context.appColors;
        return Dialog(
          backgroundColor: colors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: BorderSide(color: colors.border),
          ),
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: colors.accentCyan.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(
                        Icons.picture_as_pdf_rounded,
                        color: colors.accentCyan,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        "Expense Report",
                        style: TextStyle(
                          color: colors.textPrimary,
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () {
                        _monthController.clear();
                        _yearController.clear();
                        monthVar = '';
                        yearVar = '';
                        Navigator.pop(context);
                      },
                      icon: Icon(
                        Icons.close_rounded,
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                CustomTextField(
                  controller: _monthController,
                  hintText: 'Select Month',
                  widthSize: double.infinity,
                  readonly: true,
                  icon: Icons.calendar_month_rounded,
                  ontap: () {
                    showDialog(
                      context: context,
                      builder: (context) => Monthselection(
                        onTap: (value) {
                          _monthController.text = value[0];
                          monthVar = value[1];
                        },
                      ),
                    );
                  },
                ),
                const SizedBox(height: 14),
                CustomTextField(
                  controller: _yearController,
                  hintText: 'Select Year',
                  widthSize: double.infinity,
                  readonly: true,
                  icon: Icons.event_rounded,
                  ontap: () {
                    showDialog(
                      context: context,
                      builder: (context) => Yearselection(
                        onTap: (value) {
                          _yearController.text = value.toString();
                          yearVar = value;
                        },
                      ),
                    );
                  },
                ),
                const SizedBox(height: 20),
                BlocListener<ExpenseBloc, ExpenseState>(
                  listener: (context, state) async {
                    if (state is ExpenseLoaded && state.pdfLoading == true) {
                      if (state.monthExpense.toString() != "0" &&
                          state.monthExpense.toString() != "0.0") {
                        await GenerateExpenseReport(
                          context,
                          state.ExpenseList,
                          _monthController.text,
                          _yearController.text,
                          state.monthExpense,
                          state.categoryExpense,
                        );
                      } else {
                        BlocProvider.of<ExpenseBloc>(context).add(
                          ExpenseEvent.filterExpense(
                            DateFormat('MMM').format(DateTime.now()),
                            DateFormat('yyyy').format(DateTime.now()),
                            false,
                          ),
                        );
                        alertBoxMessage(context, 'No Data Found');
                      }
                    }
                  },
                  child: BlocBuilder<ExpenseBloc, ExpenseState>(
                    builder: (context, state) {
                      if (state is ExpenseLoaded) {
                        return state.pdfLoading == true
                            ? Center(
                                child: Padding(
                                  padding: const EdgeInsets.all(12),
                                  child: CircularProgressIndicator(
                                    color: colors.accent,
                                  ),
                                ),
                              )
                            : CustomButton(
                                title: "Generate PDF",
                                ontap: () {
                                  BlocProvider.of<ExpenseBloc>(context).add(
                                    ExpenseEvent.filterExpense(
                                      monthVar,
                                      yearVar,
                                      true,
                                    ),
                                  );
                                },
                                width: double.infinity,
                              );
                      } else {
                        return Center(
                          child: CircularProgressIndicator(
                            color: colors.accent,
                          ),
                        );
                      }
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _ThemeOptionTile extends StatelessWidget {
  final IconData icon;
  final String emoji;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _ThemeOptionTile({
    required this.icon,
    required this.emoji,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Material(
      color: selected
          ? colors.accent.withValues(alpha: 0.14)
          : Colors.transparent,
      borderRadius: BorderRadius.circular(13),
      child: InkWell(
        borderRadius: BorderRadius.circular(13),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(13),
            border: selected
                ? Border.all(color: colors.accent.withValues(alpha: 0.45))
                : null,
          ),
          child: Row(
            children: [
              Text(emoji, style: const TextStyle(fontSize: 15)),
              const SizedBox(width: 8),
              Icon(
                icon,
                size: 18,
                color: selected ? colors.accent : colors.textSecondary,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    color: selected ? colors.textPrimary : colors.textSecondary,
                    fontSize: 13.5,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ),
              if (selected)
                Icon(
                  Icons.check_circle_rounded,
                  color: colors.accent,
                  size: 18,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DrawerActionTile extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _DrawerActionTile({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      child: Material(
        color: colors.surfaceElevated,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: colors.border),
            ),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: iconColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: iconColor, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          color: colors.textPrimary,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: TextStyle(
                          color: colors.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  color: colors.textMuted,
                  size: 20,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
