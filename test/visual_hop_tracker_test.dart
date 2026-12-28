import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:jumping_rhythm/jump_counter.dart';
import 'package:jumping_rhythm/unified_jump_counter.dart';
import 'package:jumping_rhythm/visual_hop_tracker.dart';

Uint8List _frame({
  int body = 0,
  int left = 0,
  int right = 0,
  int background = 0,
}) {
  final pixels = Uint8List(80 * 240 * 4);
  for (var y = 0; y < 240; y++) {
    for (var x = 0; x < 80; x++) {
      final delta = x < 33 || x > 46
          ? background
          : y < 135
          ? body
          : x < 39
          ? left
          : right;
      final row = y + delta;
      final i = (y * 80 + x) * 4;
      pixels[i] = pixels[i + 1] = pixels[i + 2] =
          (row * row + 31 * x + 17 * row) % 251;
    }
  }
  return pixels;
}

void main() {
  final ground = _frame();
  final air = _frame(body: 5, left: 3, right: 3);
  const sample = JumpPoseSample(
    timestamp: Duration(milliseconds: 300),
    centerY: .47,
    hipY: .47,
    bodySpan: .31,
    bodyCenterX: .49,
    bodyWidth: .108,
    leftFootY: .65,
    rightFootY: .65,
    confidence: .95,
  );
  bool check(Uint8List middle, {bool reset = false}) {
    final tracker = VisualHopTracker();
    tracker.capture(Duration.zero, ground, 80, 240, 320);
    tracker.capture(const Duration(milliseconds: 150), middle, 80, 240, 320);
    if (reset) tracker.reset();
    tracker.capture(sample.timestamp, ground, 80, 240, 320);
    return tracker.confirms(sample, Duration.zero);
  }

  test(
    'intermediate frames require torso and both feet returning against stable margins',
    () {
      expect(check(air), true);
      expect(check(ground), false);
      expect(check(_frame(body: 5, left: 3)), false);
      expect(check(_frame(body: 5, right: 3)), false);
      expect(check(_frame(body: 5, left: 5, right: 5, background: 5)), false);
      expect(check(air, reset: true), false);
    },
  );

  test(
    'one visual peak between sparse poses counts once and preserves next landing',
    () {
      final tracker = VisualHopTracker();
      final counter = UnifiedJumpCounter();
      final events = <int>[];
      for (final row in File(
        'test/fixtures/visual_hop_20261224.csv',
      ).readAsLinesSync()) {
        final fields = row.split(',');
        double v(int n) => double.parse(fields[n]);
        final ms = int.parse(fields[0]);
        final pose = JumpPoseSample(
          timestamp: Duration(milliseconds: ms),
          centerY: v(1),
          hipY: v(1),
          leftFootY: v(2),
          rightFootY: v(3),
          bodySpan: v(4),
          bodyCenterX: v(5),
          bodyWidth: v(6),
          confidence: .95,
          visibleLandmarkCount: 12,
        );
        if (ms == 27665) {
          tracker.capture(
            const Duration(milliseconds: 27567),
            air,
            80,
            240,
            320,
          );
        }
        tracker.capture(pose.timestamp, ground, 80, 240, 320);
        final before = counter.state.totalJumps;
        final seq = counter.sequence;
        counter.updateWithVisualStillness(pose, visuallyStill: false);
        if (seq == counter.sequence) counter.tryVisualHop(pose, tracker);
        if (ms == 27697) expect(counter.tryVisualHop(pose, tracker), false);
        if (ms >= 27342 && before != counter.state.totalJumps) events.add(ms);
      }
      expect(events.join(','), '27342,27697,28030,28441');
    },
  );
}
