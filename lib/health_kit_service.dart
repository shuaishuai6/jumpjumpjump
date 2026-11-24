import 'dart:io';

import 'package:flutter/services.dart';

import 'training_history.dart';

/// Writes completed jump-rope sessions to Apple Health on iOS.
class HealthKitService {
  HealthKitService._();

  static const _channel = MethodChannel('jumping_rhythm/health');

  static Future<void> saveJumpRopeWorkout(TrainingRecord record) async {
    if (!Platform.isIOS) return;

    final endedAt = record.endedAt ?? record.startedAt.add(record.duration);
    await _channel.invokeMethod<void>('saveJumpRopeWorkout', {
      'recordId': record.id,
      'startDateMilliseconds': record.startedAt.millisecondsSinceEpoch,
      'endDateMilliseconds': endedAt.millisecondsSinceEpoch,
      'activeDurationSeconds': record.duration.inMilliseconds / 1000,
      'calories': record.calories,
      'jumps': record.jumps,
    });
  }
}
