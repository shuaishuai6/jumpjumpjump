import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:jumping_rhythm/background_motion_tracker.dart';

const width = 96;
const height = 144;
Uint8List scene(int dy, {int personDy = 0, bool blank = false}) {
  final bytes = Uint8List(width * height * 4);
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      final sy = y - dy;
      var v = blank ? 100 : ((x * 71 + sy * 43 + x * sy * 7) & 255);
      if (x >= 37 &&
          x <= 59 &&
          y >= 30 + personDy + dy &&
          y < 115 + personDy + dy) {
        v = 150;
      }
      final i = (y * width + x) * 4;
      bytes[i] = v;
      bytes[i + 1] = v;
      bytes[i + 2] = v;
      bytes[i + 3] = 255;
    }
  }
  return bytes;
}

void main() {
  test('recovers camera motion against a still, textured background', () {
    final tracker = BackgroundMotionTracker();
    double offset = 0;
    for (var i = 0; i < 120; i++) {
      final dy = (3 * math.sin(i / 5)).round();
      offset = tracker.update(
        bgra: scene(dy),
        width: width,
        height: height,
        bytesPerRow: width * 4,
        timestamp: Duration(milliseconds: i * 33),
        bodyCenterX: .5,
        bodyWidth: .24,
      );
      expect(
        (offset - dy / height).abs(),
        lessThan(.015),
        reason: 'frame $i ${tracker.diagnostic}',
      );
    }
  });
  test('keeps background still while the person jumps', () {
    final tracker = BackgroundMotionTracker();
    for (var i = 0; i < 60; i++) {
      final offset = tracker.update(
        bgra: scene(0, personDy: i.isEven ? 0 : -5),
        width: width,
        height: height,
        bytesPerRow: width * 4,
        timestamp: Duration(milliseconds: i * 33),
        bodyCenterX: .5,
        bodyWidth: .24,
      );
      expect(
        offset.abs(),
        lessThan(.01),
        reason: 'frame $i ${tracker.diagnostic}',
      );
    }
  });

  test('marks a long frame gap as an unreliable tracking boundary', () {
    final tracker = BackgroundMotionTracker();
    tracker.update(
      bgra: scene(0),
      width: width,
      height: height,
      bytesPerRow: width * 4,
      timestamp: Duration.zero,
      bodyCenterX: .5,
      bodyWidth: .24,
    );
    tracker.update(
      bgra: scene(3),
      width: width,
      height: height,
      bytesPerRow: width * 4,
      timestamp: const Duration(milliseconds: 500),
      bodyCenterX: .5,
      bodyWidth: .24,
    );
    expect(tracker.trackingDiscontinuity, isTrue);
    expect(tracker.diagnostic, startsWith('anchor'));
  });
}
