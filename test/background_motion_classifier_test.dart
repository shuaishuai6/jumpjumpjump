import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:jumping_rhythm/background_motion_classifier.dart';
import 'package:jumping_rhythm/jump_counter.dart';
import 'package:jumping_rhythm/unified_jump_counter.dart';

void main() {
  test('compares the supplied shake recording and its pose log', () {
    final scene = File(
      'test/fixtures/handheld_shake_background_20261220.csv',
    ).readAsLinesSync().map((line) => line.split(',')).toList();
    final poses = File('test/fixtures/handheld_shake_20261220.csv')
        .readAsLinesSync()
        .map((line) => line.split(',').map(double.parse).toList())
        .toList();
    final classifier = BackgroundMotionClassifier();
    final baseline = UnifiedJumpCounter();
    final gated = UnifiedJumpCounter();
    var previousFrame = -1;
    for (final row in poses) {
      final ms = row[0].toInt();
      // Estimated using correlation between hip and background motion; the
      // screen recording itself is not a raw camera frame.
      final frame = ((ms - 29800) * 30 / 1000).round();
      if (frame < 0 || frame >= scene.length || frame <= previousFrame) {
        continue;
      }
      previousFrame = frame;
      final ts = Duration(milliseconds: ms);
      final blocked = classifier.update(
        timestamp: ts,
        backgroundY: double.parse(scene[frame][1]),
        backgroundMatched: scene[frame][2] == '1',
        hipY: row[3],
        leftFootY: row[1],
        rightFootY: row[2],
      );
      final sample = JumpPoseSample(
        timestamp: ts,
        centerY: row[3],
        confidence: .95,
        visibleLandmarkCount: 12,
        leftFootY: row[1],
        rightFootY: row[2],
        hipY: row[3],
        headY: row[4],
        shoulderY: row[5],
        bodySpan: row[6],
        bodyCenterX: row[7],
        bodyWidth: row[8],
      );
      baseline.update(sample);
      if (blocked) {
        gated.discardBackgroundMotion();
      } else {
        gated.update(sample);
      }
    }
    expect(baseline.state.totalJumps, 15);
    expect(gated.state.totalJumps, lessThanOrEqualTo(4));
  });

  test('does not block independent jumping during normal handheld motion', () {
    final classifier = BackgroundMotionClassifier();
    var blocked = 0;
    for (var i = 0; i < 300; i++) {
      final background = .008 * math.sin(i / 21);
      final jump = .025 * math.sin(i / 3);
      if (classifier.update(
        timestamp: Duration(milliseconds: i * 33),
        backgroundY: background,
        backgroundMatched: true,
        hipY: .4 + background + jump,
      )) {
        blocked++;
      }
    }
    expect(blocked, 0);
  });

  test('does not block small independent hops during handheld motion', () {
    final classifier = BackgroundMotionClassifier();
    var blocked = 0;
    for (var i = 0; i < 300; i++) {
      final background = .02 * math.sin(i / 21);
      final jump = .004 * math.sin(i / 3);
      if (classifier.update(
        timestamp: Duration(milliseconds: i * 33),
        backgroundY: background,
        backgroundMatched: true,
        hipY: .4 + background + jump,
      )) {
        blocked++;
      }
    }
    expect(blocked, 0);
  });

  test('keeps slow and fast cycles when the feet move independently', () {
    for (final period in [2.2, 3.0, 4.0, 5.0, 6.0, 8.0, 9.0]) {
      final classifier = BackgroundMotionClassifier();
      final baseline = UnifiedJumpCounter();
      final gated = UnifiedJumpCounter();
      for (var i = 0; i < 900; i++) {
        final background = .02 * math.sin(i / 21);
        final hip = .4 + background + .004 * math.sin(i / period);
        final foot = .7 + background + .02 * math.sin(i / period);
        final timestamp = Duration(milliseconds: i * 33);
        final blocked = classifier.update(
          timestamp: timestamp,
          backgroundY: background,
          backgroundMatched: true,
          hipY: hip,
          leftFootY: foot,
          rightFootY: foot,
        );
        final sample = JumpPoseSample(
          timestamp: timestamp,
          centerY: hip,
          confidence: .95,
          visibleLandmarkCount: 12,
          bodySpan: .4,
          leftFootY: foot,
          rightFootY: foot,
          hipY: hip,
        );
        baseline.update(sample);
        if (blocked) {
          gated.discardBackgroundMotion();
        } else {
          gated.update(sample);
        }
      }
      expect(
        gated.state.totalJumps,
        baseline.state.totalJumps,
        reason: 'period=$period',
      );
    }
  });

  for (final item in [
    (
      'bilateral_background_20261220.csv',
      'bilateral_recording_20261220.csv',
      24000,
    ),
    (
      'alternating_background_20261220.csv',
      'jump_recording_20261220.csv',
      1000,
    ),
  ]) {
    test('keeps recorded counts for ${item.$1}', () {
      final scene = File(
        'test/fixtures/${item.$1}',
      ).readAsLinesSync().map((line) => line.split(',')).toList();
      final poses = File('test/fixtures/${item.$2}')
          .readAsLinesSync()
          .map((line) => line.split(',').map(double.parse).toList())
          .toList();
      final classifier = BackgroundMotionClassifier();
      final baseline = UnifiedJumpCounter();
      final gated = UnifiedJumpCounter();
      var lastFrame = -1;
      for (final row in poses) {
        final ms = row[0].toInt();
        final frame = ((ms - item.$3) * 30 / 1000).round();
        if (frame < 0 || frame >= scene.length || frame <= lastFrame) continue;
        lastFrame = frame;
        final ts = Duration(milliseconds: ms);
        final blocked = classifier.update(
          timestamp: ts,
          backgroundY: double.parse(scene[frame][1]),
          backgroundMatched: scene[frame][2] == '1',
          hipY: row[3],
          leftFootY: row[1],
          rightFootY: row[2],
        );
        final sample = JumpPoseSample(
          timestamp: ts,
          centerY: row[3],
          confidence: .95,
          visibleLandmarkCount: 12,
          leftFootY: row[1],
          rightFootY: row[2],
          hipY: row[3],
          headY: row[4],
          shoulderY: row[5],
          bodySpan: row[6],
          bodyCenterX: row[7],
        );
        baseline.update(sample);
        if (blocked) {
          gated.discardBackgroundMotion();
        } else {
          gated.update(sample);
        }
      }
      expect(gated.state.totalJumps, baseline.state.totalJumps);
      expect(baseline.state.totalJumps, greaterThan(15));
    });
  }
}
