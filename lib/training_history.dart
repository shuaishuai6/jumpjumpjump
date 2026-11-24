import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'training_media.dart';

class TrainingRecord {
  const TrainingRecord({
    required this.id,
    required this.startedAt,
    this.endedAt,
    required this.jumps,
    required this.duration,
    required this.bpm,
    required this.calories,
    required this.mode,
    required this.groups,
    this.isOneMinuteChallenge = false,
    this.targetDurationSeconds,
    this.targetJumps,
    this.targetBpm,
    this.courseId,
    this.courseDay,
  });

  final String id;
  final DateTime startedAt;
  final DateTime? endedAt;
  final int jumps;
  final Duration duration;
  final int bpm;
  final double calories;
  final String mode;
  final int groups;
  final bool isOneMinuteChallenge;
  final int? targetDurationSeconds;
  final int? targetJumps;
  final int? targetBpm;
  final String? courseId;
  final int? courseDay;

  Map<String, Object?> toJson() => {
    'id': id,
    'startedAt': startedAt.toIso8601String(),
    if (endedAt != null) 'endedAt': endedAt!.toIso8601String(),
    'jumps': jumps,
    'durationSeconds': duration.inSeconds,
    'bpm': bpm,
    'calories': calories,
    'mode': mode,
    'groups': groups,
    if (isOneMinuteChallenge) 'isOneMinuteChallenge': true,
    if (targetDurationSeconds != null)
      'targetDurationSeconds': targetDurationSeconds,
    if (targetJumps != null) 'targetJumps': targetJumps,
    if (targetBpm != null) 'targetBpm': targetBpm,
    if (courseId != null) 'courseId': courseId,
    if (courseDay != null) 'courseDay': courseDay,
  };

  factory TrainingRecord.fromJson(Map<String, dynamic> json) {
    return TrainingRecord(
      id: json['id'] as String,
      startedAt: DateTime.parse(json['startedAt'] as String),
      endedAt: json['endedAt'] == null
          ? null
          : DateTime.parse(json['endedAt'] as String),
      jumps: (json['jumps'] as num).toInt(),
      duration: Duration(seconds: (json['durationSeconds'] as num).toInt()),
      bpm: (json['bpm'] as num).toInt(),
      calories: (json['calories'] as num).toDouble(),
      mode: json['mode'] as String? ?? 'free',
      groups: (json['groups'] as num?)?.toInt() ?? 1,
      isOneMinuteChallenge: json['isOneMinuteChallenge'] as bool? ?? false,
      targetDurationSeconds: (json['targetDurationSeconds'] as num?)?.toInt(),
      targetJumps: (json['targetJumps'] as num?)?.toInt(),
      targetBpm: (json['targetBpm'] as num?)?.toInt(),
      courseId: json['courseId'] as String?,
      courseDay: (json['courseDay'] as num?)?.toInt(),
    );
  }
}

/// Compares sessions only against the same challenge within their training mode.
/// Timed/count/pace targets are part of the category so unrelated goals don't
/// overwrite one another's records. Free training compares all free sessions.
bool isNewPersonalRecord(
  TrainingRecord record,
  Iterable<TrainingRecord> previousRecords,
) {
  final comparableRecords = previousRecords.where(
    (candidate) =>
        candidate.id != record.id &&
        _personalRecordCategory(candidate) == _personalRecordCategory(record),
  );

  final currentValue = _personalRecordValue(record);
  if (currentValue == null) return false;
  final previousValues = comparableRecords
      .map(_personalRecordValue)
      .whereType<double>();
  final previousBest = previousValues.fold<double?>(
    null,
    (best, value) =>
        best == null ? value : _betterValue(record.mode, best, value),
  );
  if (previousBest == null) return true;
  return _betterValue(record.mode, previousBest, currentValue) ==
          currentValue &&
      currentValue != previousBest;
}

String _personalRecordCategory(TrainingRecord record) {
  final perGroupDuration = record.duration.inSeconds ~/ record.groups;
  return switch (record.mode) {
    'timed' =>
      record.isOneMinuteChallenge
          ? 'timed:one-minute'
          : 'timed:${record.targetDurationSeconds ?? _nearestTarget(perGroupDuration, TrainingAudioAssets.secondTargetValues)}',
    'targetCount' when record.courseId != null =>
      'targetCount:course:${record.courseId}:${record.courseDay ?? 0}',
    'targetCount' =>
      'targetCount:${record.targetJumps ?? _nearestTarget(record.jumps, TrainingAudioAssets.countTargetValues)}',
    'targetPace' =>
      'targetPace:${record.targetBpm ?? _nearestTarget(record.bpm, TrainingAudioAssets.paceTargetValues)}:${record.targetDurationSeconds ?? _nearestTarget(perGroupDuration, TrainingAudioAssets.secondTargetValues)}',
    _ => 'free',
  };
}

int _nearestTarget(int value, List<int> options) {
  return options.reduce(
    (best, option) =>
        (option - value).abs() < (best - value).abs() ? option : best,
  );
}

double? _personalRecordValue(TrainingRecord record) {
  if (record.jumps <= 0 || record.groups <= 0) return null;
  return switch (record.mode) {
    // Compare average repetitions or time per completed group so choosing a
    // different number of rounds doesn't make the result incomparable.
    'timed' => record.jumps / record.groups,
    'targetCount' when record.duration.inMilliseconds > 0 =>
      record.duration.inMilliseconds / record.groups,
    'targetPace' when record.bpm > 0 => record.bpm.toDouble(),
    'free' => record.jumps.toDouble(),
    _ => null,
  };
}

double _betterValue(String mode, double first, double second) {
  return mode == 'targetCount'
      ? (first <= second ? first : second)
      : (first >= second ? first : second);
}

class TrainingHistoryStore {
  static const _recordsKey = 'training_records_v1';

  Future<List<TrainingRecord>> load() async {
    final preferences = await SharedPreferences.getInstance();
    final raw = preferences.getStringList(_recordsKey) ?? const <String>[];
    final records = <TrainingRecord>[];
    for (final item in raw) {
      try {
        records.add(
          TrainingRecord.fromJson(jsonDecode(item) as Map<String, dynamic>),
        );
      } on FormatException {
        // Ignore one damaged record instead of breaking the whole history.
      } on TypeError {
        // Ignore records written by an older incompatible schema.
      }
    }
    records.sort((a, b) => b.startedAt.compareTo(a.startedAt));
    return records;
  }

  Future<void> add(TrainingRecord record) async {
    final preferences = await SharedPreferences.getInstance();
    final records = await load();
    records.removeWhere((item) => item.id == record.id);
    records.insert(0, record);
    await preferences.setStringList(
      _recordsKey,
      records.take(200).map((item) => jsonEncode(item.toJson())).toList(),
    );
  }
}

/// Returns the average completed repetitions per minute for a session.
/// Milliseconds are used so short sessions do not collapse to zero seconds.
int calculateAveragePace({required int jumps, required Duration duration}) {
  if (jumps <= 0 || duration.inMilliseconds <= 0) return 0;
  return (jumps * Duration.secondsPerMinute * 1000 / duration.inMilliseconds)
      .round();
}

class UserProfileSettings {
  const UserProfileSettings({
    this.name = 'Jumper',
    this.signature = '每一次跳跃，都算数。',
    this.heightCm = 0,
    this.avatarBase64,
  });

  final String name;
  final String signature;
  final double heightCm;
  final String? avatarBase64;

  Map<String, Object?> toJson() => {
    'name': name,
    'signature': signature,
    if (heightCm > 0) 'heightCm': heightCm,
    if (avatarBase64 != null) 'avatarBase64': avatarBase64,
  };

  factory UserProfileSettings.fromJson(Map<String, dynamic> json) {
    final name = (json['name'] as String? ?? '').trim();
    final signature = (json['signature'] as String? ?? '').trim();
    final storedHeightCm = (json['heightCm'] as num?)?.toDouble() ?? 0;
    return UserProfileSettings(
      name: name.isEmpty ? 'Jumper' : name,
      signature: signature.isEmpty ? '每一次跳跃，都算数。' : signature,
      heightCm: storedHeightCm <= 0 ? 0 : storedHeightCm.clamp(100, 230),
      avatarBase64: json['avatarBase64'] as String?,
    );
  }
}

class UserSettingsStore {
  static const _weightKey = 'user_weight_kg';
  static const _dailyJumpGoalKey = 'daily_jump_goal';
  static const _profileKey = 'user_profile_v1';
  static const _notificationsEnabledKey = 'notifications_enabled';
  static const _homeRecordingUsageCountKey = 'home_recording_usage_count_v1';
  static const defaultDailyJumpGoal = 1000;
  static const defaultNotificationsEnabled = true;
  static const freeHomeRecordingLimit = 3;

  Future<double> loadWeightKg() async {
    final preferences = await SharedPreferences.getInstance();
    return preferences.getDouble(_weightKey) ?? 0;
  }

  Future<void> saveWeightKg(double weightKg) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setDouble(_weightKey, weightKg);
  }

  Future<int> loadDailyJumpGoal() async {
    final preferences = await SharedPreferences.getInstance();
    return preferences.getInt(_dailyJumpGoalKey) ?? defaultDailyJumpGoal;
  }

  Future<void> saveDailyJumpGoal(int goal) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setInt(_dailyJumpGoalKey, goal);
  }

  Future<bool> loadNotificationsEnabled() async {
    final preferences = await SharedPreferences.getInstance();
    return preferences.getBool(_notificationsEnabledKey) ??
        defaultNotificationsEnabled;
  }

  Future<void> saveNotificationsEnabled(bool enabled) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setBool(_notificationsEnabledKey, enabled);
  }

  Future<int> loadHomeRecordingUsageCount() async {
    final preferences = await SharedPreferences.getInstance();
    return preferences.getInt(_homeRecordingUsageCountKey) ?? 0;
  }

  Future<int> recordHomeRecordingUsage() async {
    final preferences = await SharedPreferences.getInstance();
    final currentCount = preferences.getInt(_homeRecordingUsageCountKey) ?? 0;
    final nextCount = currentCount + 1;
    await preferences.setInt(_homeRecordingUsageCountKey, nextCount);
    return nextCount;
  }

  Future<UserProfileSettings> loadProfile() async {
    final preferences = await SharedPreferences.getInstance();
    final raw = preferences.getString(_profileKey);
    if (raw == null) return const UserProfileSettings();
    try {
      return UserProfileSettings.fromJson(
        Map<String, dynamic>.from(jsonDecode(raw) as Map),
      );
    } on FormatException {
      return const UserProfileSettings();
    } on TypeError {
      return const UserProfileSettings();
    }
  }

  Future<void> saveProfile(UserProfileSettings profile) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(_profileKey, jsonEncode(profile.toJson()));
  }
}

/// Standard MET estimate: kcal/min = MET x 3.5 x body mass(kg) / 200.
/// Rope-jumping MET values follow the 2024 Adult Compendium ranges.
double estimateJumpRopeCalories({
  required Duration activeDuration,
  required double weightKg,
  required int bpm,
}) {
  final minutes = activeDuration.inSeconds / 60;
  if (minutes <= 0 || weightKg <= 0) return 0;

  final met = switch (bpm) {
    < 100 => 8.3,
    < 121 => 11.8,
    _ => 12.3,
  };
  return minutes * met * 3.5 * weightKg / 200;
}

/// Low-intensity movement estimate for the Fruit Eat game.
///
/// This deliberately does not use rope-jumping BPM or rope-jumping MET
/// values. The game is based on light upper-body and lateral movement, so its
/// intensity is kept at a conservative fixed 4.0 MET.
double estimateFruitGameCalories({
  required Duration activeDuration,
  required double weightKg,
}) {
  const fruitGameMet = 4.0;
  final minutes = activeDuration.inSeconds / 60;
  if (minutes <= 0 || weightKg <= 0) return 0;
  return minutes * fruitGameMet * 3.5 * weightKg / 200;
}
