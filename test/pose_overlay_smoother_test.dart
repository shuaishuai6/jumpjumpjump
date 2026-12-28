import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';
import 'package:jumping_rhythm/pose_overlay_smoother.dart';

void main() {
  const head = PoseLandmarkType.nose;
  const left = PoseLandmarkType.leftShoulder;
  const right = PoseLandmarkType.rightShoulder;

  Map<PoseLandmarkType, Offset> poseAt(double x) => {
    head: Offset(x, 0.2),
    left: Offset(x - 0.1, 0.3),
    right: Offset(x + 0.1, 0.3),
  };

  test('reduces small landmark jitter for the rendered overlay', () {
    final smoother = PoseOverlaySmoother();
    var timestamp = Duration.zero;
    smoother.update(landmarks: poseAt(0.5), timestamp: timestamp);

    final rawSamples = [0.51, 0.49, 0.51, 0.49, 0.51, 0.49];
    var rawDeviation = 0.0;
    var filteredDeviation = 0.0;
    for (final rawX in rawSamples) {
      timestamp += const Duration(milliseconds: 33);
      final result = smoother.update(
        landmarks: poseAt(rawX),
        timestamp: timestamp,
      )!;
      rawDeviation += (rawX - 0.5).abs();
      filteredDeviation += (result.landmarks[head]!.dx - 0.5).abs();
    }

    expect(filteredDeviation, lessThan(rawDeviation));
  });

  test('adapts to quick movement to avoid a long visual trail', () {
    final smoother = PoseOverlaySmoother();
    smoother.update(landmarks: poseAt(0.2), timestamp: Duration.zero);
    final result = smoother.update(
      landmarks: poseAt(0.7),
      timestamp: const Duration(milliseconds: 100),
    )!;

    final filteredX = result.landmarks[head]!.dx;
    expect(filteredX, greaterThan(0.55));
    expect(filteredX, lessThan(0.7));
  });

  test('brief missing landmarks are held then faded out', () {
    final smoother = PoseOverlaySmoother();
    final initial = smoother.update(
      landmarks: poseAt(0.5),
      timestamp: Duration.zero,
    )!;
    final oneFrameMissing = smoother.update(
      landmarks: {
        left: initial.landmarks[left]!,
        right: initial.landmarks[right]!,
      },
      timestamp: const Duration(milliseconds: 33),
    )!;
    expect(oneFrameMissing.landmarks, contains(head));
    expect(oneFrameMissing.opacities[head], 1);

    final fading = smoother.update(
      landmarks: {
        left: oneFrameMissing.landmarks[left]!,
        right: oneFrameMissing.landmarks[right]!,
      },
      timestamp: const Duration(milliseconds: 100),
    )!;
    expect(fading.opacities[head], lessThan(1));
    expect(fading.opacities[head], greaterThan(0));

    final expired = smoother.update(
      landmarks: {
        left: fading.landmarks[left]!,
        right: fading.landmarks[right]!,
      },
      timestamp: const Duration(milliseconds: 160),
    );
    expect(expired, isNull);
  });

  test(
    'reset prevents old landmark positions from leaking into a new view',
    () {
      final smoother = PoseOverlaySmoother();
      smoother.update(landmarks: poseAt(0.2), timestamp: Duration.zero);
      smoother.reset();

      final result = smoother.update(
        landmarks: poseAt(0.8),
        timestamp: Duration.zero,
      )!;
      expect(result.landmarks[head]!.dx, 0.8);
    },
  );
}
