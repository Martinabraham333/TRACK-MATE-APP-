import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;
import 'package:track_mate/BACKUP/SERVICES/local_auto_backup_service.dart';
import 'package:track_mate/DATABASE.dart';
import 'package:track_mate/DIARY/REPOSITORIES/diary_repository.dart';
import 'package:track_mate/DIARY/SCREENS/diary_page.dart';
import 'package:track_mate/EXPENSE%20TRACKING/REPOSITORIES/expense_repository.dart';
import 'package:track_mate/EXPENSE%20TRACKING/SCREENS/home_page.dart';
import 'package:track_mate/NOTES/REPOSITORIES/note_repository.dart';
import 'package:track_mate/NOTES/SCREENS/notes_page.dart';
import 'package:track_mate/NOTIFICATIONS/MODELS/notification_preferences.dart';
import 'package:track_mate/NOTIFICATIONS/SERVICES/notification_scheduler_logic.dart';
import 'package:track_mate/REMINDERS/BLOC/reminder_bloc.dart';
import 'package:track_mate/REMINDERS/MODELS/reminder_model.dart';
import 'package:track_mate/REMINDERS/REPOSITORIES/reminder_repository.dart';
import 'package:track_mate/REMINDERS/SCREENS/reminder_editor_page.dart';
import 'package:track_mate/REMINDERS/SCREENS/reminders_page.dart';
import 'package:track_mate/WORKOUT%20TRACKING/REPOSITORIES/workout_repository.dart';
import 'package:track_mate/WORKOUT%20TRACKING/SCREENS/workout_page.dart';

@pragma('vm:entry-point')
Future<void> notificationTapBackground(NotificationResponse response) async {
  WidgetsFlutterBinding.ensureInitialized();
  final payload = response.payload ?? '';
  if (response.actionId == 'mark_complete' && payload.startsWith('reminder:')) {
    final id = int.tryParse(payload.substring('reminder:'.length));
    if (id != null) {
      try {
        await initDatabase();
        await ReminderRepository().setCompleted(id: id, isCompleted: true);
        await NotificationService.instance.cancelPersonalReminder(id);
      } catch (e) {
        debugPrint('Background mark_complete failed: $e');
      }
    }
  }
}

class NotificationService {
  NotificationService._();

  static final NotificationService instance = NotificationService._();

  /// Global navigator key used to route notification taps in foreground,
  /// background, and terminated launch states.
  final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

  static const _keyMaster = 'notif_master_enabled';
  static const _keyExpense = 'notif_expense_enabled';
  static const _keyWorkout = 'notif_workout_enabled';
  static const _keyDiary = 'notif_diary_enabled';
  static const _keyNotes = 'notif_notes_enabled';
  static const _keySound = 'notif_sound_enabled';
  static const _keyVibration = 'notif_vibration_enabled';
  static const _keyPersonalReminderSound = 'notif_personal_reminder_sound';
  static const _keyLastSyncedDate = 'notif_last_synced_date';
  static const _keyProfileNickname = 'profile_nickname';
  static const _keyProfileFullName = 'profile_full_name';

  static const MethodChannel _soundPreviewChannel =
      MethodChannel('com.example.track_mate/sound_preview');

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;
  bool _tzInitialized = false;
  String? _activeTimezoneName;
  Future<void>? _syncQueue;
  final Map<int, Future<void>> _personalReminderQueues = {};
  String? _pendingLaunchPayload;

  Future<void> initialize() async {
    if (_initialized) return;

    await refreshLocalTimezone();

    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const darwinInit = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );
    const initSettings = InitializationSettings(
      android: androidInit,
      iOS: darwinInit,
      macOS: darwinInit,
    );

    try {
      await _plugin
          .initialize(
            initSettings,
            onDidReceiveNotificationResponse: _onNotificationTapped,
            onDidReceiveBackgroundNotificationResponse:
                notificationTapBackground,
          )
          .timeout(const Duration(seconds: 5));
      _initialized = true;
      try {
        final launchDetails = await _plugin
            .getNotificationAppLaunchDetails()
            .timeout(const Duration(seconds: 3));
        if (launchDetails?.didNotificationLaunchApp == true) {
          _pendingLaunchPayload = launchDetails?.notificationResponse?.payload;
        }
      } catch (e) {
        debugPrint('getNotificationAppLaunchDetails skipped: $e');
      }
      final prefs = await loadPreferences();
      await ensureNotificationChannels(prefs);
    } catch (e) {
      debugPrint('NotificationService.initialize skipped: $e');
    }
  }

  void _onNotificationTapped(NotificationResponse response) {
    final payload = response.payload;
    if (payload == null || payload.isEmpty) return;
    if (response.actionId == 'mark_complete' &&
        payload.startsWith('reminder:')) {
      final id = int.tryParse(payload.substring('reminder:'.length));
      if (id != null) {
        _handleMarkCompleteFromTap(id);
      }
      return;
    }
    navigateToModulePayload(payload);
  }

  Future<void> _handleMarkCompleteFromTap(int reminderId) async {
    try {
      await ReminderRepository().setCompleted(id: reminderId, isCompleted: true);
      await cancelPersonalReminder(reminderId);
      final ctx = navigatorKey.currentContext;
      if (ctx != null && ctx.mounted) {
        ctx.read<ReminderBloc>().add(const LoadRemindersEvent());
      }
    } catch (e) {
      debugPrint('_handleMarkCompleteFromTap error: $e');
    }
  }

  /// Call once the dashboard is mounted to handle cold-start notification taps.
  void consumePendingLaunchNavigation() {
    final payload = _pendingLaunchPayload;
    if (payload == null || payload.isEmpty) return;
    _pendingLaunchPayload = null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      navigateToModulePayload(payload);
    });
  }

  Future<void> navigateToModulePayload(String payload) async {
    final nav = navigatorKey.currentState;
    if (nav == null) {
      _pendingLaunchPayload = payload;
      return;
    }

    if (payload.startsWith('reminder:')) {
      final id = int.tryParse(payload.substring('reminder:'.length));
      ReminderModel? targetReminder;
      if (id != null) {
        try {
          targetReminder = await ReminderRepository().fetchReminderById(id);
        } catch (_) {}
      }
      nav.push(MaterialPageRoute(builder: (_) => const RemindersPage()));
      if (targetReminder != null) {
        nav.push(
          MaterialPageRoute(
            builder: (_) => ReminderEditorPage(existing: targetReminder),
          ),
        );
      }
      return;
    }

    Widget? target;
    switch (payload) {
      case 'expense':
        target = const Home_Page();
      case 'workout':
        target = const WorkoutPage();
      case 'diary':
        target = const DiaryPage();
      case 'notes':
        target = const NotesPage();
      case 'reminders':
        target = const RemindersPage();
    }
    if (target != null) {
      nav.push(MaterialPageRoute(builder: (_) => target!));
    }
  }

  Future<void> refreshLocalTimezone() async {
    if (!_tzInitialized) {
      tz_data.initializeTimeZones();
      _tzInitialized = true;
    }
    try {
      final info = await FlutterTimezone.getLocalTimezone()
          .timeout(const Duration(seconds: 3));
      if (info.identifier.isNotEmpty && info.identifier != _activeTimezoneName) {
        tz.setLocalLocation(tz.getLocation(info.identifier));
        _activeTimezoneName = info.identifier;
      }
    } catch (e) {
      debugPrint('Timezone lookup fallback: $e');
      _applyOffsetFallbackTimezone();
    }
  }

  void _applyOffsetFallbackTimezone() {
    try {
      final targetOffsetMs = DateTime.now().timeZoneOffset.inMilliseconds;
      for (final loc in tz.timeZoneDatabase.locations.values) {
        if (loc.currentTimeZone.offset == targetOffsetMs) {
          tz.setLocalLocation(loc);
          _activeTimezoneName = loc.name;
          return;
        }
      }
    } catch (_) {}
  }

  /// Creates the 4 feature-specific Android notification channels upfront and
  /// removes legacy v1 channels so custom sounds take effect cleanly.
  Future<void> ensureNotificationChannels(
    NotificationPreferences prefs,
  ) async {
    try {
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      if (android == null) return;

      for (final legacyId in NotificationPlanner.legacyChannelIds()) {
        try {
          await android.deleteNotificationChannel(legacyId);
        } catch (_) {}
      }

      for (final module in NotificationModule.values) {
        final activeId = NotificationPlanner.channelIdForModule(
          module,
          soundEnabled: prefs.soundEnabled,
          vibrationEnabled: prefs.vibrationEnabled,
        );
        final channel = AndroidNotificationChannel(
          activeId,
          '${NotificationPlanner.titleForModule(module)} Reminders',
          description:
              'Daily smart reminders for ${NotificationPlanner.titleForModule(module)}',
          importance: Importance.max,
          playSound: prefs.soundEnabled,
          sound: prefs.soundEnabled
              ? RawResourceAndroidNotificationSound(
                  NotificationPlanner.rawSoundNameForModule(module),
                )
              : null,
          enableVibration: prefs.vibrationEnabled,
          showBadge: true,
        );
        await android.createNotificationChannel(channel);
      }

      for (final soundOpt in kReminderSounds) {
        final channelId = NotificationPlanner.personalReminderChannelId(
          soundOpt.resourceName,
          soundEnabled: prefs.soundEnabled,
          vibrationEnabled: prefs.vibrationEnabled,
        );
        final reminderChannel = AndroidNotificationChannel(
          channelId,
          'Personal Reminders (${soundOpt.label})',
          description: 'Scheduled alerts for personal meetings, tasks & events',
          importance: Importance.max,
          playSound: prefs.soundEnabled,
          sound: prefs.soundEnabled
              ? RawResourceAndroidNotificationSound(soundOpt.resourceName)
              : null,
          enableVibration: prefs.vibrationEnabled,
          showBadge: true,
        );
        await android.createNotificationChannel(reminderChannel);
      }
    } catch (e) {
      debugPrint('ensureNotificationChannels error: $e');
    }
  }

  Future<NotificationPermissionStatus> checkPermissionStatus() async {
    await initialize();
    if (!_initialized) {
      return const NotificationPermissionStatus(
        notificationsEnabled: false,
        exactAlarmsEnabled: false,
      );
    }

    bool notifEnabled = true;
    bool exactEnabled = true;

    try {
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      if (android != null) {
        notifEnabled = await android.areNotificationsEnabled() ?? true;
        exactEnabled = await android.canScheduleExactNotifications() ?? true;
      }
    } catch (e) {
      debugPrint('checkPermissionStatus error: $e');
    }

    return NotificationPermissionStatus(
      notificationsEnabled: notifEnabled,
      exactAlarmsEnabled: exactEnabled,
    );
  }

  Future<bool> requestPermissions({bool requestExactAlarms = false}) async {
    await initialize();
    if (!_initialized) return false;

    bool granted = true;
    try {
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      if (android != null) {
        final notifGranted = await android.requestNotificationsPermission();
        if (notifGranted == false) granted = false;
        if (requestExactAlarms) {
          await android.requestExactAlarmsPermission();
        }
      }

      final ios = _plugin.resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin>();
      if (ios != null) {
        final iosGranted = await ios.requestPermissions(
          alert: true,
          badge: true,
          sound: true,
        );
        if (iosGranted == false) granted = false;
      }
    } catch (e) {
      debugPrint('NotificationService.requestPermissions error: $e');
    }
    return granted;
  }

  Future<void> requestExactAlarmPermission() async {
    await initialize();
    if (!_initialized) return;
    try {
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      await android?.requestExactAlarmsPermission();
    } catch (e) {
      debugPrint('requestExactAlarmPermission error: $e');
    }
  }

  Future<NotificationPreferences> loadPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    final savedSound =
        prefs.getString(_keyPersonalReminderSound) ?? 'reminder_bell';
    final validSound = kReminderSounds.any((s) => s.resourceName == savedSound)
        ? savedSound
        : 'reminder_bell';
    return NotificationPreferences(
      masterEnabled: prefs.getBool(_keyMaster) ?? true,
      expenseEnabled: prefs.getBool(_keyExpense) ?? true,
      workoutEnabled: prefs.getBool(_keyWorkout) ?? true,
      diaryEnabled: prefs.getBool(_keyDiary) ?? true,
      notesEnabled: prefs.getBool(_keyNotes) ?? true,
      soundEnabled: prefs.getBool(_keySound) ?? true,
      vibrationEnabled: prefs.getBool(_keyVibration) ?? true,
      personalReminderSound: validSound,
    );
  }

  Future<void> savePreferences(NotificationPreferences value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyMaster, value.masterEnabled);
    await prefs.setBool(_keyExpense, value.expenseEnabled);
    await prefs.setBool(_keyWorkout, value.workoutEnabled);
    await prefs.setBool(_keyDiary, value.diaryEnabled);
    await prefs.setBool(_keyNotes, value.notesEnabled);
    await prefs.setBool(_keySound, value.soundEnabled);
    await prefs.setBool(_keyVibration, value.vibrationEnabled);
    await prefs.setString(_keyPersonalReminderSound, value.personalReminderSound);
    await ensureNotificationChannels(value);
    LocalAutoBackupService.instance.notifyDatabaseChanged();
  }

  /// Plays an immediate audio preview of a Personal Reminder raw sound
  /// (`reminder_bell` or `reminder_chime`), stopping any active preview first.
  Future<void> previewReminderSound(String soundName) async {
    try {
      await _soundPreviewChannel.invokeMethod<bool>(
        'playPreview',
        {'soundName': soundName},
      );
    } catch (e) {
      debugPrint('previewReminderSound($soundName) skipped: $e');
    }
  }

  /// Stops any currently playing Personal Reminder sound preview.
  Future<void> stopReminderSoundPreview() async {
    try {
      await _soundPreviewChannel.invokeMethod<bool>('stopPreview');
    } catch (_) {}
  }

  Future<NotificationCompletionStatus> evaluateTodayCompletion({
    required ExpenseRepository expenseRepo,
    required WorkoutRepository workoutRepo,
    required DiaryRepository diaryRepo,
    required NoteRepository noteRepo,
    DateTime? now,
  }) async {
    final current = now ?? DateTime.now();
    final todayExpenseKey = DateFormat('MMM dd yyyy').format(current);
    final todayIso = DateFormat('yyyy-MM-dd').format(current);

    final dayExpenses = await expenseRepo.fetchExpenseByDate(todayExpenseKey);
    final expenseDone = dayExpenses is List && dayExpenses.isNotEmpty;

    final workouts = await workoutRepo.fetchWorkouts();
    final logs = await workoutRepo.fetchAllLogs();
    final workoutDone =
        NotificationPlanner.isWorkoutCompletedForDate(workouts, logs, current);

    final diaryDone = await diaryRepo.hasEntryForDate(todayIso);

    final notes = await noteRepo.fetchNotes();
    final notesDone = NotificationPlanner.isNoteCompletedForDate(notes, current);

    return NotificationCompletionStatus(
      expenseCompleted: expenseDone,
      workoutCompleted: workoutDone,
      diaryCompleted: diaryDone,
      notesCompleted: notesDone,
    );
  }

  /// Synchronizes all scheduled reminders against current preferences,
  /// today's local calendar date, and module completion status.
  Future<void> syncAllReminders({
    required ExpenseRepository expenseRepo,
    required WorkoutRepository workoutRepo,
    required DiaryRepository diaryRepo,
    required NoteRepository noteRepo,
  }) {
    final previous = _syncQueue ?? Future<void>.value();
    final next = previous.catchError((_) {}).then((_) => _performSync(
          expenseRepo: expenseRepo,
          workoutRepo: workoutRepo,
          diaryRepo: diaryRepo,
          noteRepo: noteRepo,
        ));
    _syncQueue = next;
    return next;
  }

  Future<String> _loadSavedNickname([SharedPreferences? shared]) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      try {
        final snap = await FirebaseDatabaseService.instance.firestore
            .collection('users')
            .doc(user.uid)
            .get()
            .timeout(const Duration(seconds: 3));
        final data = snap.data();
        if (data != null) {
          final nick = (data['nickname'] as String? ?? '').trim();
          if (nick.isNotEmpty) return nick;
          final full = (data['fullName'] as String? ?? '').trim();
          if (full.isNotEmpty) return full.split(RegExp(r'\s+')).first;
        }
      } catch (_) {}
      final disp = (user.displayName ?? '').trim();
      if (disp.isNotEmpty) return disp.split(RegExp(r'\s+')).first;
    }
    return '';
  }

  Future<void> _performSync({
    required ExpenseRepository expenseRepo,
    required WorkoutRepository workoutRepo,
    required DiaryRepository diaryRepo,
    required NoteRepository noteRepo,
  }) async {
    await initialize();
    await refreshLocalTimezone();

    final prefs = await loadPreferences();
    final now = DateTime.now();
    final todayIso = DateFormat('yyyy-MM-dd').format(now);
    final shared = await SharedPreferences.getInstance();
    await shared.setString(_keyLastSyncedDate, todayIso);
    final nickname = await _loadSavedNickname(shared);

    if (!_initialized) return;

    await ensureNotificationChannels(prefs);

    final completion = await evaluateTodayCompletion(
      expenseRepo: expenseRepo,
      workoutRepo: workoutRepo,
      diaryRepo: diaryRepo,
      noteRepo: noteRepo,
      now: now,
    );

    final plan = NotificationPlanner.buildSchedulePlan(
      now: now,
      prefs: prefs,
      completion: completion,
      nickname: nickname,
    );
    final plannedIds = plan.map((p) => p.id).toSet();

    for (final id in NotificationPlanner.allIds()) {
      if (!plannedIds.contains(id)) {
        try {
          await _plugin.cancel(id);
        } catch (_) {}
      }
    }

    if (plan.isEmpty) return;

    final scheduleMode = await _resolveAndroidScheduleMode();
    for (final item in plan) {
      await _scheduleItem(item, prefs, scheduleMode);
    }
  }

  Future<void> _scheduleItem(
    ScheduledReminderPlan item,
    NotificationPreferences prefs,
    AndroidScheduleMode scheduleMode,
  ) async {
    final tzDate = tz.TZDateTime.fromMillisecondsSinceEpoch(
      tz.local,
      item.scheduledLocal.millisecondsSinceEpoch,
    );
    final details = _notificationDetailsForModule(item.module, prefs);
    try {
      await _plugin.cancel(item.id);
      await _plugin.zonedSchedule(
        item.id,
        item.title,
        item.body,
        tzDate,
        details,
        androidScheduleMode: scheduleMode,
        payload: item.payload,
      );
    } catch (e) {
      debugPrint('Failed to schedule notification ${item.id}: $e');
    }
  }

  /// Immediately fires a test notification using [module]'s dedicated channel,
  /// sound, and vibration preferences.
  Future<void> showTestNotification(NotificationModule module) async {
    await initialize();
    if (!_initialized) return;
    final prefs = await loadPreferences();
    await ensureNotificationChannels(prefs);
    final nickname = await _loadSavedNickname();

    final details = _notificationDetailsForModule(module, prefs);
    final id = 900 + module.index + 1;
    final title = NotificationPlanner.titleForModule(module);
    final body = NotificationPlanner.personalizedMessage(
      module: module,
      hour: DateTime.now().hour,
      nickname: nickname,
    );

    await _plugin.show(
      id,
      title,
      body,
      details,
      payload: module.name,
    );
  }

  Future<void> schedulePersonalReminder(ReminderModel reminder) {
    final prev = _personalReminderQueues[reminder.id] ?? Future<void>.value();
    final next = prev
        .catchError((_) {})
        .then((_) => _performSchedulePersonalReminder(reminder));
    _personalReminderQueues[reminder.id] = next;
    return next;
  }

  Future<void> _zonedScheduleWithFallback({
    required int id,
    required String title,
    required String body,
    required tz.TZDateTime scheduledDate,
    required NotificationDetails details,
    required AndroidScheduleMode preferredMode,
    String? payload,
  }) async {
    try {
      await _plugin.zonedSchedule(
        id,
        title,
        body,
        scheduledDate,
        details,
        androidScheduleMode: preferredMode,
        payload: payload,
      );
    } on PlatformException catch (e) {
      if (preferredMode != AndroidScheduleMode.inexactAllowWhileIdle) {
        debugPrint(
          'zonedSchedule($id) fallback to inexactAllowWhileIdle after $e',
        );
        await _plugin.zonedSchedule(
          id,
          title,
          body,
          scheduledDate,
          details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          payload: payload,
        );
      } else {
        rethrow;
      }
    }
  }

  Future<void> _performSchedulePersonalReminder(ReminderModel reminder) async {
    try {
      await initialize();
      await refreshLocalTimezone();
      if (!_initialized) return;

      final mainNotifId =
          NotificationPlanner.personalReminderNotificationId(reminder.id);
      final preNotifId =
          NotificationPlanner.personalReminderPreNotificationId(reminder.id);
      await _plugin.cancel(mainNotifId);
      await _plugin.cancel(preNotifId);

      final now = DateTime.now();
      final scheduled = reminder.scheduledDateTime;
      if (reminder.isCompleted || !scheduled.isAfter(now)) {
        return;
      }

      final prefs = await loadPreferences();
      await ensureNotificationChannels(prefs);

      final scheduleMode = await _resolveAndroidScheduleMode();
      final timeLabel = DateFormat('MMM dd, hh:mm a').format(scheduled);
      final desc = reminder.description.trim();
      final mainBody = desc.isEmpty ? 'Scheduled for $timeLabel' : '$timeLabel • $desc';

      final reminderSound = reminder.soundName.trim();
      final prefSound = prefs.personalReminderSound.trim();
      final selectedSound = reminderSound.isNotEmpty
          ? reminderSound
          : (prefSound.isNotEmpty ? prefSound : 'reminder_bell');
      final channelId = NotificationPlanner.personalReminderChannelId(
        selectedSound,
        soundEnabled: prefs.soundEnabled,
        vibrationEnabled: prefs.vibrationEnabled,
      );
      final androidDetails = AndroidNotificationDetails(
        channelId,
        'Personal Reminders',
        channelDescription:
            'Scheduled alerts for personal meetings, tasks & events',
        importance: Importance.max,
        priority: Priority.max,
        icon: '@mipmap/ic_launcher',
        playSound: prefs.soundEnabled,
        sound: prefs.soundEnabled
            ? RawResourceAndroidNotificationSound(selectedSound)
            : null,
        enableVibration: prefs.vibrationEnabled,
        channelShowBadge: true,
        actions: const [
          AndroidNotificationAction(
            'mark_complete',
            'Mark as Completed',
            showsUserInterface: false,
            cancelNotification: true,
          ),
          AndroidNotificationAction(
            'open_reminder',
            'Open Reminder',
            showsUserInterface: true,
          ),
        ],
      );
      final darwinDetails = DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: prefs.soundEnabled,
      );
      final details = NotificationDetails(
        android: androidDetails,
        iOS: darwinDetails,
        macOS: darwinDetails,
      );

      final mainTzDate = tz.TZDateTime.fromMillisecondsSinceEpoch(
        tz.local,
        scheduled.millisecondsSinceEpoch,
      );
      await _zonedScheduleWithFallback(
        id: mainNotifId,
        title: reminder.title,
        body: mainBody,
        scheduledDate: mainTzDate,
        details: details,
        preferredMode: scheduleMode,
        payload: 'reminder:${reminder.id}',
      );
      debugPrint(
        'Scheduled personal reminder ${reminder.id} (notifId=$mainNotifId) for $mainTzDate using $scheduleMode',
      );

      final preAlertAt =
          scheduled.subtract(NotificationPlanner.personalReminderLeadTime);
      if (preAlertAt.isAfter(now)) {
        final preTzDate = tz.TZDateTime.fromMillisecondsSinceEpoch(
          tz.local,
          preAlertAt.millisecondsSinceEpoch,
        );
        final preBody = desc.isEmpty
            ? 'In 10 minutes ($timeLabel)'
            : 'In 10 minutes ($timeLabel) • $desc';
        await _zonedScheduleWithFallback(
          id: preNotifId,
          title: 'Upcoming: ${reminder.title}',
          body: preBody,
          scheduledDate: preTzDate,
          details: details,
          preferredMode: scheduleMode,
          payload: 'reminder:${reminder.id}',
        );
      }
    } catch (e) {
      debugPrint('schedulePersonalReminder(${reminder.id}) skipped: $e');
    }
  }

  Future<void> cancelPersonalReminder(int reminderId) {
    final prev = _personalReminderQueues[reminderId] ?? Future<void>.value();
    final next = prev.catchError((_) {}).then((_) async {
      try {
        await initialize();
        if (!_initialized) return;
        await _plugin.cancel(
          NotificationPlanner.personalReminderNotificationId(reminderId),
        );
        await _plugin.cancel(
          NotificationPlanner.personalReminderPreNotificationId(reminderId),
        );
      } catch (e) {
        debugPrint('cancelPersonalReminder($reminderId) skipped: $e');
      }
    });
    _personalReminderQueues[reminderId] = next;
    return next;
  }

  Future<void> syncPersonalReminders(List<ReminderModel> reminders) async {
    for (final reminder in reminders) {
      await schedulePersonalReminder(reminder);
    }
  }

  Future<int> getPendingNotificationCount() async {
    await initialize();
    if (!_initialized) return 0;
    try {
      final list = await _plugin.pendingNotificationRequests();
      return list.length;
    } catch (_) {
      return 0;
    }
  }

  Future<void> syncSingleModule({
    required NotificationModule module,
    required bool isCompletedToday,
  }) async {
    try {
      await initialize();
      if (!_initialized) return;
      if (isCompletedToday) {
        await cancelTodayModuleReminders(module);
        return;
      }

      final prefs = await loadPreferences();
      if (!prefs.isModuleEnabled(module)) {
        await cancelTodayModuleReminders(module);
        return;
      }

      final now = DateTime.now();
      final nickname = await _loadSavedNickname();
      final completion = NotificationCompletionStatus(
        expenseCompleted: module != NotificationModule.expense,
        workoutCompleted: module != NotificationModule.workout,
        diaryCompleted: module != NotificationModule.diary,
        notesCompleted: module != NotificationModule.notes,
      );
      final plan = NotificationPlanner.buildSchedulePlan(
        now: now,
        prefs: prefs,
        completion: completion,
        nickname: nickname,
      ).where((p) => p.module == module);

      final scheduleMode = await _resolveAndroidScheduleMode();
      for (final item in plan) {
        await _scheduleItem(item, prefs, scheduleMode);
      }
    } catch (e) {
      debugPrint('syncSingleModule($module) skipped: $e');
    }
  }

  Future<void> cancelTodayModuleReminders(NotificationModule module) async {
    await initialize();
    if (!_initialized) return;
    final today = DateTime.now();
    for (final id in NotificationPlanner.idsForDate(module, today)) {
      try {
        await _plugin.cancel(id);
      } catch (_) {}
    }
  }

  Future<AndroidScheduleMode> _resolveAndroidScheduleMode() async {
    try {
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      if (android != null) {
        final canExact = await android.canScheduleExactNotifications();
        if (canExact == false) {
          return AndroidScheduleMode.inexactAllowWhileIdle;
        }
      }
    } catch (_) {}
    return AndroidScheduleMode.exactAllowWhileIdle;
  }

  NotificationDetails _notificationDetailsForModule(
    NotificationModule module,
    NotificationPreferences prefs,
  ) {
    final channelId = NotificationPlanner.channelIdForModule(
      module,
      soundEnabled: prefs.soundEnabled,
      vibrationEnabled: prefs.vibrationEnabled,
    );
    final channelName =
        '${NotificationPlanner.titleForModule(module)} Reminders';
    final androidDetails = AndroidNotificationDetails(
      channelId,
      channelName,
      channelDescription:
          'Daily smart reminders for ${NotificationPlanner.titleForModule(module)}',
      importance: Importance.max,
      priority: Priority.max,
      icon: '@mipmap/ic_launcher',
      playSound: prefs.soundEnabled,
      sound: prefs.soundEnabled
          ? RawResourceAndroidNotificationSound(
              NotificationPlanner.rawSoundNameForModule(module),
            )
          : null,
      enableVibration: prefs.vibrationEnabled,
      channelShowBadge: true,
    );
    final darwinDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: prefs.soundEnabled,
    );
    return NotificationDetails(
      android: androidDetails,
      iOS: darwinDetails,
      macOS: darwinDetails,
    );
  }
}
