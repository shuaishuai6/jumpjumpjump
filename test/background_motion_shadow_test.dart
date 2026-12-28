import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:jumping_rhythm/background_motion_shadow.dart';
import 'package:jumping_rhythm/background_motion_classifier.dart';
import 'package:jumping_rhythm/jump_counter.dart';
import 'package:jumping_rhythm/unified_jump_counter.dart';

class AlwaysBlockClassifier extends BackgroundMotionClassifier {
  @override
  bool update({
    required Duration timestamp,
    required double backgroundY,
    required bool backgroundMatched,
    required double hipY,
    double? leftFootY,
    double? rightFootY,
  }) => true;
}

Uint8List scene(int dy) {
  const w = 96, h = 144;
  final bytes = Uint8List(w * h * 4);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final sy = y - dy;
      final value = (x * 71 + sy * 43 + x * sy * 7) & 255;
      final index = (y * w + x) * 4;
      bytes[index] = bytes[index + 1] = bytes[index + 2] = value;
      bytes[index + 3] = 255;
    }
  }
  return bytes;
}

void main() {
  test('vertical camera translation alone cannot count as hops', () {
    final motion = BackgroundMotionShadow();
    final live = UnifiedJumpCounter();
    final raw = UnifiedJumpCounter();
    for (var i = 0; i < 180; i++) {
      final dy = (4 * math.sin(i / 3)).round();
      final offset = dy / 144;
      final sample = JumpPoseSample(
        timestamp: Duration(milliseconds: i * 33),
        centerY: .4 + offset,
        hipY: .4 + offset,
        leftFootY: .7 + offset,
        rightFootY: .7 + offset,
        confidence: .95,
        visibleLandmarkCount: 12,
        bodySpan: .4,
        bodyCenterX: .5,
        bodyWidth: .15,
      );
      final result = motion.observe(
        runShadow: false,
        sample: sample,
        bgra: scene(dy),
        width: 96,
        height: 144,
        bytesPerRow: 384,
      );
      raw.update(sample);
      if (result.wouldBlock) {
        live.discardBackgroundMotion();
      } else {
        live.updateWithVisualStillness(sample, visuallyStill: false);
      }
    }
    expect(raw.state.totalJumps, greaterThan(5));
    expect(live.state.totalJumps, 0);
  });

  test('shadow decisions do not mutate the live counter', () {
    final shadow = BackgroundMotionShadow(classifier: AlwaysBlockClassifier());
    final live = UnifiedJumpCounter();
    final control = UnifiedJumpCounter();
    var shadowBlocks = 0;
    for (var i = 0; i < 360; i++) {
      final dy = (4 * math.sin(i / 5)).round();
      final offset = dy / 144;
      final sample = JumpPoseSample(
        timestamp: Duration(milliseconds: i * 33),
        centerY: .4 + offset,
        confidence: .95,
        visibleLandmarkCount: 12,
        bodySpan: .4,
        bodyCenterX: .5,
        bodyWidth: .24,
        leftFootY: .7 + offset,
        rightFootY: .7 + offset,
        hipY: .4 + offset,
      );
      live.update(sample);
      final result = shadow.observe(
        sample: sample,
        bgra: scene(dy),
        width: 96,
        height: 144,
        bytesPerRow: 384,
      );
      if (result.wouldBlock) shadowBlocks++;
      control.update(sample);
      expect(live.state.totalJumps, control.state.totalJumps);
      expect(live.sequence, control.sequence);
    }
    expect(shadowBlocks, greaterThan(0));
    expect(live.state.totalJumps, greaterThan(0));
    expect(shadow.counter.state.totalJumps, lessThan(live.state.totalJumps));
  });

  test('shadow respects the same counting gate and native guard', () {
    final shadow = BackgroundMotionShadow();
    const sample = JumpPoseSample(
      timestamp: Duration(milliseconds: 33),
      centerY: .4,
      confidence: .95,
      visibleLandmarkCount: 12,
      bodySpan: .4,
      bodyWidth: .24,
      leftFootY: .7,
      rightFootY: .7,
      hipY: .4,
    );
    shadow.setCountingEnabled(false);
    shadow.setExternalCameraMotion(guarded: true, shouldWarn: false);
    shadow.observe(
      sample: sample,
      bgra: scene(0),
      width: 96,
      height: 144,
      bytesPerRow: 384,
    );
    expect(shadow.counter.state.totalJumps, 0);
    expect(shadow.counter.state.isCameraMotionGuarded, isTrue);
    expect(shadow.counter.diagnostics, contains('reason=counting_disabled'));
  });
}
