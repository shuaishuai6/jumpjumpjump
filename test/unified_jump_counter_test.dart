import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jumping_rhythm/jump_counter.dart';
import 'package:jumping_rhythm/unified_jump_counter.dart';

void main() {
  test(
    'alternating replay preserves every unaffected event including the inference gap',
    () {
      final counter = UnifiedJumpCounter();
      const missedSteps = {
        29303057,
        32170473,
        33601462,
        53404297,
        58984488,
        62471146,
      };
      const idle = {10529545, 76378017};
      var original = 0;
      for (final line in File(
        'test/fixtures/alternating_20261225.csv',
      ).readAsLinesSync().skip(1)) {
        final p = line.split(',').map(double.parse).toList();
        final us = p[0].toInt();
        final before = counter.state.totalJumps;
        if (p[7] == 1) {
          counter.discardBackgroundMotion();
        } else {
          counter.updateWithVisualStillness(
            JumpPoseSample(
              timestamp: Duration(microseconds: us),
              centerY: p[1],
              hipY: p[1],
              leftFootY: p[2],
              rightFootY: p[3],
              bodySpan: p[4],
              bodyCenterX: p[5],
              bodyWidth: p[6],
              confidence: .95,
              visibleLandmarkCount: 12,
            ),
            visuallyStill: p[8] == 1,
          );
        }
        final delta = p[9].toInt() - original;
        original = p[9].toInt();
        expect(
          counter.state.totalJumps - before,
          missedSteps.contains(us)
              ? 1
              : idle.contains(us)
              ? 0
              : delta,
          reason: 'frame $us',
        );
      }
      expect(counter.state.totalJumps, 247);
    },
  );

  JumpPoseSample sample(
    int ms,
    double left,
    double right,
    double hip, {
    double x = 0.5,
  }) => JumpPoseSample(
    timestamp: Duration(milliseconds: ms),
    centerY: hip,
    confidence: 0.95,
    visibleLandmarkCount: 12,
    bodySpan: 0.4,
    leftFootY: left,
    rightFootY: right,
    hipY: hip,
    bodyCenterX: x,
  );

  for (final consecutiveFrames in [1, 2, 3]) {
    test(
      'preserves both jump rhythms through $consecutiveFrames stillness frames',
      () {
        for (final alternating in [false, true]) {
          final baseline = UnifiedJumpCounter();
          final candidate = UnifiedJumpCounter();
          for (var i = 0; i < 360; i++) {
            final phase = i % 10;
            final double left;
            final double right;
            final double hip;
            if (alternating) {
              left = phase < 5 ? .67 : .70;
              right = phase < 5 ? .70 : .67;
              hip = phase < 5 ? .40 : .385;
            } else {
              final values = [.70, .69, .68, .67, .67, .67, .68, .69, .70, .70];
              left = values[phase];
              right = values[phase];
              hip = .40 - (.70 - left) * .66;
            }
            final pose = sample(i * 33, left, right, hip);
            baseline.update(pose);
            final transient = i % 13 < consecutiveFrames;
            candidate.updateWithVisualStillness(pose, visuallyStill: transient);
          }
          expect(baseline.state.totalJumps, greaterThan(0));
          expect(
            candidate.state.totalJumps,
            baseline.state.totalJumps,
            reason: 'alternating=$alternating frames=$consecutiveFrames',
          );
        }
      },
    );
  }

  test(
    'sustained static evidence suppresses jitter after a short debounce',
    () {
      final baseline = UnifiedJumpCounter();
      final candidate = UnifiedJumpCounter();
      for (var i = 0; i < 360; i++) {
        final phase = i % 10;
        final values = [.70, .69, .68, .67, .67, .67, .68, .69, .70, .70];
        final foot = values[phase];
        final pose = sample(i * 33, foot, foot, .40 - (.70 - foot) * .66);
        baseline.update(pose);
        candidate.updateWithVisualStillness(pose, visuallyStill: true);
      }
      expect(baseline.state.totalJumps, greaterThan(10));
      expect(candidate.state.totalJumps, 0);
      expect(candidate.visualStillnessDecision, 'suppressing');
    },
  );

  List<int> replaySmallHops(String fixture) {
    final counter = UnifiedJumpCounter();
    final events = <int>[];
    for (final row in File('test/fixtures/$fixture.csv').readAsLinesSync()) {
      final fields = row.split(',');
      double v(int i) => double.parse(fields[i]);
      final ms = int.parse(fields.first);
      final before = counter.state.totalJumps;
      counter.update(
        JumpPoseSample(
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
        ),
      );
      final change = counter.state.totalJumps - before;
      expect(change, inInclusiveRange(0, 1));
      if (change == 1) events.add(ms);
    }
    return events;
  }

  test('approach and preparation do not count before the first two hops', () {
    final events = replaySmallHops('approach_20261224');
    expect(events.length, 2);
    expect(events.first, inInclusiveRange(7850, 8100));
    expect(events.last, inInclusiveRange(8250, 8460));
  });

  test('small hops survive sparse frames and a shifting landing level', () {
    final events = replaySmallHops('small_hops_20261223');
    for (final landing in [28159, 29893, 32393, 33658]) {
      expect(events.where((ms) => (ms - landing).abs() <= 100).length, 1);
    }
  });

  test('low hops keep counting through the 20–21 second dropout', () {
    final counter = UnifiedJumpCounter();
    final recovered = <int>[];
    for (final row in File(
      'test/fixtures/low_hops_20261223.csv',
    ).readAsLinesSync()) {
      final p = row.split(',');
      double v(int i) => double.parse(p[i]);
      final ms = int.parse(p.first);
      final before = counter.state.totalJumps;
      counter.update(
        JumpPoseSample(
          timestamp: Duration(milliseconds: ms),
          centerY: v(3),
          hipY: v(3),
          leftFootY: v(1),
          rightFootY: v(2),
          bodySpan: v(4),
          bodyCenterX: (v(5) + v(6)) / 2,
          confidence: .95,
          visibleLandmarkCount: 12,
        ),
      );
      final delta = counter.state.totalJumps - before;
      expect(delta, inInclusiveRange(0, 1));
      if (ms >= 20000 && delta == 1) recovered.add(ms);
    }
    expect(recovered.length, 2);
    expect(recovered.first, inInclusiveRange(20300, 20600));
    expect(recovered.last, inInclusiveRange(21000, 21300));
  });

  test('sparse poses separate successive small hops without bursts', () {
    final events = replaySmallHops('sparse_hops_20261223');
    for (final landing in [
      46215,
      46599,
      46948,
      47244,
      58320,
      58679,
      59049,
      61184,
      61580,
    ]) {
      expect(events.where((ms) => (ms - landing).abs() <= 130).length, 1);
    }
    for (var i = 1; i < events.length; i++) {
      expect(events[i] - events[i - 1], greaterThan(200));
    }
  });

  test('low frame rate does not stall a run after an uneven interval', () {
    final events = replaySmallHops('slow_inference_20261224');
    for (final landing in [
      33075,
      33484,
      33838,
      34130,
      34497,
      34862,
      35197,
      35531,
      35863,
    ]) {
      expect(events.where((ms) => (ms - landing).abs() <= 120).length, 1);
    }
  });

  test(
    'sparse bilateral reversals preserve adjacent landings exactly once',
    () {
      final events = replaySmallHops('slow_inference_20261224');
      for (final group in [
        [30230, 30700, 30904],
        [35863, 36363, 36809, 36974],
        [45133, 45632, 45932],
        [60913, 61231, 61699],
      ]) {
        final nearby = events.where(
          (t) => t >= group.first - 80 && t <= group.last + 80,
        );
        expect(nearby.length, group.length);
        for (final landing in group) {
          expect(nearby.where((t) => (t - landing).abs() <= 80).length, 1);
        }
      }
    },
  );

  test('dense low hops do not merge during a floor shift', () {
    final events = replaySmallHops('dense_hops_20261224');
    for (final landing in [30492, 30859, 31193, 31560, 31893]) {
      expect(events.where((ms) => (ms - landing).abs() <= 130).length, 1);
    }
  });

  test('late small hops stay separate as the floor shifts', () {
    final events = replaySmallHops('small_hops_tail_20261223');
    // The landing at 38129 ms previously waited until 38296 for confirmation.
    for (final landing in [34328, 34696, 35060, 38129, 38595, 38864]) {
      expect(events.where((ms) => (ms - landing).abs() <= 120).length, 1);
    }
  });

  test('counts synchronized two-foot jumps once each', () {
    final counter = UnifiedJumpCounter();
    var t = 0;
    for (var n = 0; n < 12; n++) {
      for (final pose in [
        (0.70, 0.40),
        (0.68, 0.39),
        (0.67, 0.38),
        (0.68, 0.39),
        (0.70, 0.40),
      ]) {
        counter.update(sample(t, pose.$1, pose.$1, pose.$2));
        t += 60;
      }
      expect(
        counter.state.totalJumps,
        n + 1,
        reason: 'each completed two-foot hop should add exactly one count',
      );
    }
    expect(counter.state.totalJumps, 12);
  });

  test(
    'strong synchronized foot lift does not depend on a clean hip trace',
    () {
      final counter = UnifiedJumpCounter();
      var t = 0;
      for (var n = 0; n < 8; n++) {
        for (final pose in [
          (0.70, 0.400),
          (0.67, 0.400),
          (0.62, 0.401),
          (0.67, 0.400),
          (0.70, 0.400),
        ]) {
          counter.update(sample(t, pose.$1, pose.$1, pose.$2));
          t += 60;
        }
        expect(
          counter.state.totalJumps,
          n + 1,
          reason: 'strong synchronized foot evidence should count immediately',
        );
      }
    },
  );

  test('stationary alternating leg lifts do not count', () {
    final counter = UnifiedJumpCounter();
    var t = 0;
    for (var n = 0; n < 30; n++) {
      counter.update(sample(t, 0.67, 0.70, 0.4));
      t += 120;
      counter.update(sample(t, 0.70, 0.67, 0.4));
      t += 120;
    }
    expect(counter.state.totalJumps, 0);
  });

  test('mild walking-like alternating leg lifts do not start counting', () {
    final counter = UnifiedJumpCounter();
    var t = 0;
    for (var n = 0; n < 20; n++) {
      counter.update(sample(t, 0.67, 0.70, 0.4));
      t += 250;
      counter.update(sample(t, 0.70, 0.67, 0.395));
      t += 250;
    }
    expect(counter.state.totalJumps, 0);
  });

  test('alternating feet each produce one count', () {
    final counter = UnifiedJumpCounter();
    var t = 0;
    for (var n = 0; n < 20; n++) {
      counter.update(sample(t, 0.67, 0.70, 0.4));
      t += 120;
      expect(counter.state.totalJumps, n == 0 ? 0 : n * 2);
      counter.update(sample(t, 0.70, 0.67, 0.385));
      t += 120;
      expect(counter.state.totalJumps, n * 2 + 1);
    }
    expect(counter.state.totalJumps, 39);
  });

  test('continues with synchronized hops after alternating feet', () {
    final counter = UnifiedJumpCounter();
    var t = 0;
    for (var n = 0; n < 10; n++) {
      counter.update(sample(t, 0.67, 0.70, 0.4));
      t += 120;
      counter.update(sample(t, 0.70, 0.67, 0.385));
      t += 120;
    }
    final before = counter.state.totalJumps;
    for (var n = 0; n < 14; n++) {
      for (final pose in [
        (0.70, 0.40),
        (0.68, 0.39),
        (0.67, 0.38),
        (0.68, 0.39),
        (0.70, 0.40),
      ]) {
        counter.update(sample(t, pose.$1, pose.$1, pose.$2));
        t += 60;
      }
    }
    expect(counter.state.totalJumps - before, 14);
  });

  test('counts slightly asymmetric two-foot hops once each', () {
    final counter = UnifiedJumpCounter();
    var t = 0;
    for (var n = 0; n < 12; n++) {
      for (final pose in [
        (0.700, 0.700, 0.400),
        (0.688, 0.700, 0.395),
        (0.682, 0.689, 0.389),
        (0.690, 0.680, 0.387),
        (0.700, 0.692, 0.394),
        (0.700, 0.700, 0.400),
      ]) {
        counter.update(sample(t, pose.$1, pose.$2, pose.$3));
        t += 50;
      }
    }
    expect(counter.state.totalJumps, 12);
  });

  test('counts small, uneven two-foot hops once each', () {
    final counter = UnifiedJumpCounter();
    var t = 0;
    for (var n = 0; n < 12; n++) {
      for (final pose in [
        (0.700, 0.700, 0.400),
        (0.696, 0.695, 0.397),
        (0.693, 0.686, 0.392),
        (0.696, 0.694, 0.397),
        (0.700, 0.700, 0.400),
      ]) {
        counter.update(sample(t, pose.$1, pose.$2, pose.$3));
        t += 60;
      }
    }
    expect(counter.state.totalJumps, 12);
  });

  test('splits hops when the landing level shifts above the old floor', () {
    final counter = UnifiedJumpCounter();
    var t = 0;
    for (var n = 0; n < 12; n++) {
      final ground = n == 0 ? 0.70 : 0.67;
      for (final pose in [
        (ground, 0.40),
        (ground - 0.05, 0.37),
        (ground - 0.10, 0.34),
        (ground - 0.06, 0.37),
        (0.67, 0.40),
      ]) {
        counter.update(sample(t, pose.$1, pose.$1, pose.$2));
        t += 60;
      }
    }
    for (var n = 0; n < 24; n++) {
      counter.update(sample(t, 0.67, 0.67, 0.40));
      t += 60;
    }
    expect(counter.state.totalJumps, 12);
  });

  test('counts slow two-foot hops instead of resetting rhythm', () {
    final counter = UnifiedJumpCounter();
    var t = 0;
    for (var n = 0; n < 8; n++) {
      for (final pose in [
        (0.70, 0.40),
        (0.68, 0.39),
        (0.67, 0.38),
        (0.68, 0.39),
        (0.70, 0.40),
      ]) {
        counter.update(sample(t, pose.$1, pose.$1, pose.$2));
        t += 60;
      }
      for (var rest = 0; rest < 12; rest++) {
        counter.update(sample(t, 0.70, 0.70, 0.40));
        t += 60;
      }
    }
    expect(counter.state.totalJumps, 8);
  });

  test('a missed slow hop does not discard an established rhythm', () {
    final counter = UnifiedJumpCounter();
    var t = 0;
    void hop() {
      for (final pose in [
        (0.70, 0.40),
        (0.68, 0.39),
        (0.67, 0.38),
        (0.68, 0.39),
        (0.70, 0.40),
      ]) {
        counter.update(sample(t, pose.$1, pose.$1, pose.$2));
        t += 60;
      }
    }

    void waitOnGround() {
      for (var i = 0; i < 9; i++) {
        counter.update(sample(t, 0.70, 0.70, 0.40));
        t += 60;
      }
    }

    for (var i = 0; i < 5; i++) {
      hop();
      waitOnGround();
    }
    expect(counter.state.totalJumps, 5);
    // Simulate one missed cycle without inventing a count for it.
    for (var i = 0; i < 14; i++) {
      counter.update(sample(t, 0.70, 0.70, 0.40));
      t += 60;
    }
    hop();
    expect(counter.state.totalJumps, 6);
  });

  test('continues with alternating feet after synchronized hops', () {
    final counter = UnifiedJumpCounter();
    var t = 0;
    for (var n = 0; n < 12; n++) {
      for (final pose in [
        (0.70, 0.40),
        (0.68, 0.39),
        (0.67, 0.38),
        (0.68, 0.39),
        (0.70, 0.40),
      ]) {
        counter.update(sample(t, pose.$1, pose.$1, pose.$2));
        t += 60;
      }
    }
    expect(counter.state.totalJumps, 12);
    final before = counter.state.totalJumps;
    for (var n = 0; n < 20; n++) {
      counter.update(sample(t, 0.67, 0.70, 0.4));
      t += 120;
      counter.update(sample(t, 0.70, 0.67, 0.385));
      t += 120;
    }
    expect(counter.state.totalJumps - before, 39);
  });

  test('upper body bending with stationary feet does not count', () {
    final counter = UnifiedJumpCounter();
    var t = 0;
    for (var n = 0; n < 15; n++) {
      for (final hip in [0.40, 0.42, 0.44, 0.42, 0.40]) {
        counter.update(sample(t, 0.70, 0.70, hip));
        t += 70;
      }
    }
    expect(counter.state.totalJumps, 0);
  });

  test('repeated single-foot lifts do not count as two-foot hops', () {
    final counter = UnifiedJumpCounter();
    var t = 0;
    for (var n = 0; n < 15; n++) {
      for (final pose in [
        (0.700, 0.400),
        (0.685, 0.395),
        (0.675, 0.385),
        (0.685, 0.395),
        (0.700, 0.400),
      ]) {
        counter.update(sample(t, pose.$1, 0.700, pose.$2));
        t += 60;
      }
    }
    expect(counter.state.totalJumps, 0);
  });

  test('a short missing pose preserves a confirmed rhythm', () {
    final counter = UnifiedJumpCounter();
    var t = 0;
    for (var n = 0; n < 6; n++) {
      counter.update(sample(t, 0.67, 0.70, 0.4));
      t += 120;
      counter.update(sample(t, 0.70, 0.67, 0.385));
      t += 120;
    }
    final before = counter.state.totalJumps;
    counter.invalidatePose();
    counter.update(sample(t, 0.67, 0.70, 0.4));
    expect(counter.state.totalJumps, before + 1);
  });

  test('short missing poses during two-foot hops do not end the rhythm', () {
    final counter = UnifiedJumpCounter();
    var t = 0;
    for (var n = 0; n < 12; n++) {
      counter.update(sample(t, 0.70, 0.70, 0.40));
      t += 60;
      counter.update(sample(t, 0.68, 0.68, 0.39));
      t += 60;
      counter.invalidatePose();
      t += 60;
      counter.update(sample(t, 0.68, 0.68, 0.39));
      t += 60;
      counter.update(sample(t, 0.70, 0.70, 0.40));
      t += 60;
    }
    expect(counter.state.totalJumps, 12);
  });

  test('replays the real recording through the unified counter', () {
    final counter = UnifiedJumpCounter();
    final lines = File(
      'test/fixtures/jump_recording_20261220.csv',
    ).readAsLinesSync();
    final checkpoints = <int, int>{};
    for (final line in lines) {
      final p = line.split(',');
      final t = int.parse(p[0]);
      double v(int i) => double.parse(p[i]);
      final previousCount = counter.state.totalJumps;
      counter.update(
        JumpPoseSample(
          timestamp: Duration(milliseconds: t),
          centerY: v(3),
          confidence: 0.95,
          visibleLandmarkCount: 12,
          leftFootY: v(1),
          rightFootY: v(2),
          hipY: v(3),
          headY: v(4),
          shoulderY: v(5),
          bodySpan: v(6),
          bodyCenterX: v(7),
        ),
      );
      expect(
        counter.state.totalJumps - previousCount,
        inInclusiveRange(0, 1),
        reason: 'one pose update must not replay buffered jumps at $t ms',
      );
      for (final limit in [13000, 24000, 29000, 73000, 76600]) {
        if (t <= limit) checkpoints[limit] = counter.state.totalJumps;
      }
    }
    expect(checkpoints[13000], 0);
    expect(checkpoints[29000]! - checkpoints[24000]!, greaterThan(5));
    // The previous counter produced 239 on these same recorded pose samples.
    // This is a regression comparison, not a manual ground-truth jump count.
    expect(checkpoints[76600], inInclusiveRange(237, 241));
  });

  test('replays the recorded two-foot pause', () {
    final counter = UnifiedJumpCounter();
    final lines = File(
      'test/fixtures/bilateral_recording_20261220.csv',
    ).readAsLinesSync();
    final checkpoints = <int, int>{};
    final acceptedFrames = <int>[];
    for (final line in lines) {
      final p = line.split(',');
      final t = int.parse(p[0]);
      double v(int i) => double.parse(p[i]);
      final before = counter.state.totalJumps;
      counter.update(
        JumpPoseSample(
          timestamp: Duration(milliseconds: t),
          centerY: v(3),
          confidence: 0.95,
          visibleLandmarkCount: 12,
          leftFootY: v(1),
          rightFootY: v(2),
          hipY: v(3),
          headY: v(4),
          shoulderY: v(5),
          bodySpan: v(6),
          bodyCenterX: v(7),
        ),
      );
      final change = counter.state.totalJumps - before;
      if (t > 26291 && t <= 36865 && change > 0) {
        expect(change, 1, reason: 'unexpected burst at $t');
        acceptedFrames.add(t);
      }
      for (final limit in [26291, 28823, 29157, 30000, 33000, 36865, 40000]) {
        if (t <= limit) checkpoints[limit] = counter.state.totalJumps;
      }
    }
    // A large scale change around 29.1 s occurs while the person is on the
    // ground; it must not become a spurious two-foot jump.
    expect(checkpoints[29157], checkpoints[28823]);
    // This interval previously stayed at the same count for ten seconds.
    // The bounds are a regression check, not a manually verified exact count.
    expect(checkpoints[36865]! - checkpoints[26291]!, inInclusiveRange(12, 17));
    expect(acceptedFrames, isNotEmpty);
    final gaps = <int>[
      acceptedFrames.first - 26291,
      for (var i = 1; i < acceptedFrames.length; i++)
        acceptedFrames[i] - acceptedFrames[i - 1],
      36865 - acceptedFrames.last,
    ];
    expect(gaps.reduce((a, b) => a > b ? a : b), lessThan(1300));
  });

  test('replays the available prefix of the latest recording log', () {
    final counter = UnifiedJumpCounter();
    final rows = File(
      'test/fixtures/bilateral_latest_prefix_20261221.csv',
    ).readAsLinesSync();
    for (final row in rows) {
      final p = row.split(',');
      final pose = JumpPoseSample(
        timestamp: Duration(milliseconds: int.parse(p[0])),
        centerY: double.parse(p[3]),
        confidence: .95,
        visibleLandmarkCount: 12,
        leftFootY: double.parse(p[1]),
        rightFootY: double.parse(p[2]),
        hipY: double.parse(p[3]),
        bodySpan: double.parse(p[4]),
        bodyCenterX: double.parse(p[5]),
        bodyWidth: double.parse(p[6]),
      );
      final previousCount = counter.state.totalJumps;
      counter.updateWithVisualStillness(pose, visuallyStill: p[7] == '1');
      expect(
        counter.state.totalJumps - previousCount,
        inInclusiveRange(0, 1),
        reason: 'one frame may not release a buffered batch at ts=${p[0]}',
      );
    }
    // This 1.489 s prefix contains setup movement before the formal jump.
    // The old cadence buffer displayed three counts from these candidates.
    expect(counter.state.totalJumps, 0);
  });
}
