import 'package:flutter_test/flutter_test.dart';
import 'package:track_mate/DIARY/SERVICES/diary_crypto_service.dart';
import 'package:track_mate/WORKOUT%20TRACKING/MODELS/workout_model.dart';

void main() {
  group('WorkoutAnalytics calculations', () {
    test('computes completed, partial, missed, upcoming, streaks & consistency',
        () {
      final refDate = DateTime(2026, 12, 5);
      final workouts = [
        WorkoutModel(
          id: 1,
          name: 'Push-ups',
          description: '',
          type: 'Strength',
          targetDuration: 20,
          createdAt: '2026-12-01T08:00:00',
        ),
        WorkoutModel(
          id: 2,
          name: 'Running',
          description: '',
          type: 'Cardio',
          targetDuration: 30,
          createdAt: '2026-12-01T08:00:00',
        ),
      ];

      final logs = [
        // Dec 1: both workouts -> completed
        WorkoutLogModel(
          logId: 1,
          workoutId: 1,
          workoutName: 'Push-ups',
          workoutType: 'Strength',
          date: '2026-12-01',
          completedAt: '2026-12-01T09:00:00',
          durationMinutes: 20,
          sessionsCount: 2,
          notes: '',
        ),
        WorkoutLogModel(
          logId: 2,
          workoutId: 2,
          workoutName: 'Running',
          workoutType: 'Cardio',
          date: '2026-12-01',
          completedAt: '2026-12-01T18:00:00',
          durationMinutes: 30,
          sessionsCount: 1,
          notes: '',
        ),
        // Dec 2: missed (no logs)
        // Dec 3: only 1 workout -> partial
        WorkoutLogModel(
          logId: 3,
          workoutId: 1,
          workoutName: 'Push-ups',
          workoutType: 'Strength',
          date: '2026-12-03',
          completedAt: '2026-12-03T09:00:00',
          durationMinutes: 25,
          sessionsCount: 1,
          notes: '',
        ),
        // Dec 4: both workouts -> completed
        WorkoutLogModel(
          logId: 4,
          workoutId: 1,
          workoutName: 'Push-ups',
          workoutType: 'Strength',
          date: '2026-12-04',
          completedAt: '2026-12-04T09:00:00',
          durationMinutes: 20,
          sessionsCount: 1,
          notes: '',
        ),
        WorkoutLogModel(
          logId: 5,
          workoutId: 2,
          workoutName: 'Running',
          workoutType: 'Cardio',
          date: '2026-12-04',
          completedAt: '2026-12-04T19:00:00',
          durationMinutes: 35,
          sessionsCount: 1,
          notes: '',
        ),
        // Dec 5 (today): partial
        WorkoutLogModel(
          logId: 6,
          workoutId: 2,
          workoutName: 'Running',
          workoutType: 'Cardio',
          date: '2026-12-05',
          completedAt: '2026-12-05T07:30:00',
          durationMinutes: 30,
          sessionsCount: 1,
          notes: '',
        ),
      ];

      final analytics = WorkoutAnalytics.compute(
        workouts: workouts,
        logs: logs,
        referenceDate: refDate,
      );

      expect(analytics.dayStatusMap['2026-12-01'], DayWorkoutStatus.completed);
      expect(analytics.dayStatusMap['2026-12-02'], DayWorkoutStatus.missed);
      expect(analytics.dayStatusMap['2026-12-03'], DayWorkoutStatus.partial);
      expect(analytics.dayStatusMap['2026-12-04'], DayWorkoutStatus.completed);
      expect(analytics.dayStatusMap['2026-12-05'], DayWorkoutStatus.partial);
      expect(analytics.dayStatusMap['2026-12-06'], isNull); // future not missed

      expect(analytics.completedDays, 2);
      expect(analytics.partialDays, 2);
      expect(analytics.missedDays, 1);
      expect(analytics.totalWorkoutsCompleted, 6);
      expect(analytics.totalSessions, 7);
      expect(analytics.totalDurationMinutes, 160);
      expect(analytics.currentStreak, 3); // Dec 3, 4, 5
      expect(analytics.longestStreak, 3);
      expect(analytics.consistencyPercent, closeTo(80.0, 0.01)); // 4/5 days
    });

    test('handles empty workouts and logs safely', () {
      final analytics = WorkoutAnalytics.compute(
        workouts: const [],
        logs: const [],
      );
      expect(analytics.totalSessions, 0);
      expect(analytics.totalDurationMinutes, 0);
      expect(analytics.consistencyPercent, 0.0);
      expect(analytics.currentStreak, 0);
      expect(analytics.longestStreak, 0);
      expect(analytics.last7Days.length, 7);
    });
  });

  group('DiaryCryptoService AES-256-GCM & Passcode security', () {
    test('sets up passcode, rejects wrong passcode, encrypts & decrypts',
        () async {
      final store = InMemoryDiaryKeyStore();
      final crypto = DiaryCryptoService(store);

      expect(await crypto.hasPasscode(), isFalse);
      await crypto.setupPasscode('2468');
      expect(await crypto.hasPasscode(), isTrue);
      expect(crypto.isUnlocked, isTrue);

      final payload = await crypto.encryptText('Private diary entry');
      expect(payload.ciphertext, isNot(contains('Private')));

      crypto.lock();
      expect(crypto.isUnlocked, isFalse);

      expect(await crypto.verifyAndUnlock('0000'), isFalse);
      expect(crypto.isUnlocked, isFalse);

      expect(await crypto.verifyAndUnlock('2468'), isTrue);
      expect(crypto.isUnlocked, isTrue);

      final decrypted = await crypto.decryptPayload(payload);
      expect(decrypted, 'Private diary entry');
    });

    test('encrypted drafts persist and reset destroys old key', () async {
      final store = InMemoryDiaryKeyStore();
      final crypto = DiaryCryptoService(store);

      await crypto.setupPasscode('mySecretPin');
      await crypto.saveEncryptedDraft('2026-12-01', '{"content":"Draft"}');
      expect(
        await crypto.loadEncryptedDraft('2026-12-01'),
        '{"content":"Draft"}',
      );

      final oldPayload = await crypto.encryptText('Old secret');
      await crypto.resetAllCredentials();
      expect(await crypto.hasPasscode(), isFalse);

      await crypto.setupPasscode('newPin123');
      expect(
        () => crypto.decryptPayload(oldPayload),
        throwsA(anything),
      );
    });
  });
}
