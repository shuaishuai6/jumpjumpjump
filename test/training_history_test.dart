import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:jumping_rhythm/training_history.dart';

void main() {
  test('calculates average pace from total jumps and active duration', () {
    expect(
      calculateAveragePace(jumps: 87, duration: const Duration(minutes: 1)),
      87,
    );
    expect(
      calculateAveragePace(jumps: 30, duration: const Duration(seconds: 30)),
      60,
    );
    expect(calculateAveragePace(jumps: 10, duration: Duration.zero), 0);
  });

  test('daily jump goal defaults to 1000 and persists changes', () async {
    SharedPreferences.setMockInitialValues({});
    final store = UserSettingsStore();

    expect(
      await store.loadDailyJumpGoal(),
      UserSettingsStore.defaultDailyJumpGoal,
    );
    await store.saveDailyJumpGoal(1500);
    expect(await store.loadDailyJumpGoal(), 1500);
  });

  test(
    'weight persists as the shared value for all training entry points',
    () async {
      SharedPreferences.setMockInitialValues({});
      final store = UserSettingsStore();

      await store.saveWeightKg(60);

      expect(await store.loadWeightKg(), 60);
    },
  );

  test('notifications default to enabled and persist disabled state', () async {
    SharedPreferences.setMockInitialValues({});
    final store = UserSettingsStore();

    expect(await store.loadNotificationsEnabled(), isTrue);
    await store.saveNotificationsEnabled(false);
    expect(await store.loadNotificationsEnabled(), isFalse);
  });

  test('height has no default value', () async {
    SharedPreferences.setMockInitialValues({});

    expect((await UserSettingsStore().loadProfile()).heightCm, 0);
  });

  test('home recording usage starts at zero and persists each use', () async {
    SharedPreferences.setMockInitialValues({});
    final store = UserSettingsStore();

    expect(await store.loadHomeRecordingUsageCount(), 0);
    expect(await store.recordHomeRecordingUsage(), 1);
    expect(await store.recordHomeRecordingUsage(), 2);
    expect(await store.recordHomeRecordingUsage(), 3);
    expect(await store.loadHomeRecordingUsageCount(), 3);
    expect(UserSettingsStore.freeHomeRecordingLimit, 3);
  });

  test('home recording usage persists when the local day changes', () async {
    final yesterday = DateTime.now().subtract(const Duration(days: 1));
    final yesterdayKey =
        '${yesterday.year.toString().padLeft(4, '0')}-'
        '${yesterday.month.toString().padLeft(2, '0')}-'
        '${yesterday.day.toString().padLeft(2, '0')}';
    SharedPreferences.setMockInitialValues({
      'home_recording_usage_count_v1': 3,
      'home_recording_usage_date_v1': yesterdayKey,
    });
    final store = UserSettingsStore();

    expect(await store.loadHomeRecordingUsageCount(), 3);
    expect(await store.recordHomeRecordingUsage(), 4);
  });

  test('one minute challenge marker survives record serialization', () {
    final record = TrainingRecord(
      id: 'challenge',
      startedAt: DateTime(2026, 8, 25),
      jumps: 149,
      duration: const Duration(minutes: 1),
      bpm: 149,
      calories: 12,
      mode: 'timed',
      groups: 1,
      isOneMinuteChallenge: true,
    );

    final restored = TrainingRecord.fromJson(record.toJson());
    expect(restored.isOneMinuteChallenge, isTrue);
    expect(restored.jumps, 149);
  });

  test('estimates calories with the standard MET formula', () {
    final calories = estimateJumpRopeCalories(
      activeDuration: const Duration(minutes: 10),
      weightKg: 60,
      bpm: 120,
    );

    // 10 min x 11.8 MET x 3.5 x 60 kg / 200.
    expect(calories, closeTo(123.9, 0.01));
  });

  test('uses a higher intensity for faster rope jumping', () {
    final moderate = estimateJumpRopeCalories(
      activeDuration: const Duration(minutes: 10),
      weightKg: 60,
      bpm: 120,
    );
    final fast = estimateJumpRopeCalories(
      activeDuration: const Duration(minutes: 10),
      weightKg: 60,
      bpm: 170,
    );

    expect(fast, greaterThan(moderate));
  });

  test(
    'estimates fruit game calories with a separate low-intensity formula',
    () {
      final calories = estimateFruitGameCalories(
        activeDuration: const Duration(minutes: 3),
        weightKg: 60,
      );

      // 3 min x 4.0 MET x 3.5 x 60 kg / 200.
      expect(calories, closeTo(12.6, 0.01));
    },
  );
}
