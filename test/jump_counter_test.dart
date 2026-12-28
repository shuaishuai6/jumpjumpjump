import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:jumping_rhythm/jump_counter.dart';

void main() {
  test('observed foot cycles retain rhythm briefly after a confirmed jump', () {
    final counter = JumpCounter(requireFullBodyForCounting: true);
    var ms = 0;
    void frame(double left, double right, double torsoLift) {
      counter.update(
        JumpPoseSample(
          timestamp: Duration(milliseconds: ms),
          centerY: 0.50 - torsoLift,
          confidence: 0.95,
          bodySpan: 0.36,
          visibleLandmarkCount: 12,
          bodyCenterX: 0.5,
          bodyWidth: 0.12,
          leftFootY: left,
          rightFootY: right,
          leftAnkleY: left - 0.01,
          rightAnkleY: right - 0.01,
          leftKneeY: 0.52 - (0.63 - left) * 0.5,
          rightKneeY: 0.52 - (0.62 - right) * 0.5,
          headY: 0.24 - torsoLift,
          shoulderY: 0.30 - torsoLift,
          hipY: 0.42 - torsoLift,
          kneeY: 0.52 - torsoLift,
        ),
      );
      ms += 80;
    }

    for (var i = 0; i < 10; i++) {
      frame(0.63, 0.62, 0);
    }
    frame(0.61, 0.60, 0.02);
    frame(0.61, 0.60, 0.02);
    frame(0.63, 0.62, 0);
    frame(0.63, 0.62, 0);
    expect(counter.state.totalJumps, greaterThanOrEqualTo(1));
    final seeded = counter.state.totalJumps;
    for (var i = 0; i < 4; i++) {
      frame(0.63, 0.59, 0);
      frame(0.63, 0.58, 0);
      frame(0.63, 0.59, 0);
      frame(0.63, 0.62, 0);
      frame(0.63, 0.62, 0);
    }
    expect(counter.state.totalJumps, greaterThanOrEqualTo(seeded + 1));
    final beforeSustained = counter.state.totalJumps;
    for (var i = 0; i < 12; i++) {
      frame(0.63, 0.59, 0.006);
      frame(0.63, 0.58, 0.006);
      frame(0.63, 0.59, 0.006);
      frame(0.63, 0.62, 0);
      frame(0.63, 0.62, 0);
    }
    expect(counter.state.totalJumps, greaterThan(beforeSustained + 4));
    for (var i = 0; i < 30; i++) {
      frame(0.63, 0.62, 0);
    }
    final afterStop = counter.state.totalJumps;
    for (var i = 0; i < 6; i++) {
      frame(0.63, 0.59, 0);
      frame(0.63, 0.58, 0);
      frame(0.63, 0.59, 0);
      frame(0.63, 0.62, 0);
      frame(0.63, 0.62, 0);
    }
    expect(counter.state.totalJumps, afterStop);
  });
  test('repeated stationary single-foot lifts without a jump do not count', () {
    final counter = JumpCounter(requireFullBodyForCounting: true);
    var ms = 0;
    void frame(double right) {
      counter.update(
        JumpPoseSample(
          timestamp: Duration(milliseconds: ms),
          centerY: 0.50,
          confidence: 0.95,
          bodySpan: 0.36,
          visibleLandmarkCount: 12,
          bodyCenterX: 0.5,
          bodyWidth: 0.12,
          leftFootY: 0.63,
          rightFootY: right,
          leftAnkleY: 0.62,
          rightAnkleY: right - 0.01,
          leftKneeY: 0.52,
          rightKneeY: 0.52 - (0.62 - right) * 0.5,
          headY: 0.24,
          shoulderY: 0.30,
          hipY: 0.42,
          kneeY: 0.52,
        ),
      );
      ms += 80;
    }

    for (var i = 0; i < 10; i++) {
      frame(0.62);
    }
    for (var i = 0; i < 8; i++) {
      frame(0.62);
      frame(0.59);
      frame(0.58);
      frame(0.59);
      frame(0.62);
    }
    expect(counter.state.totalJumps, 0);
  });
  test('upper body movement with stationary feet does not count', () {
    final counter = JumpCounter(requireFullBodyForCounting: true);
    var ms = 0;
    void frame(double lift) {
      counter.update(
        JumpPoseSample(
          timestamp: Duration(milliseconds: ms),
          centerY: 0.52 - lift,
          confidence: 0.95,
          bodySpan: 0.36,
          visibleLandmarkCount: 12,
          bodyCenterX: 0.5,
          bodyWidth: 0.12,
          leftFootY: 0.63,
          rightFootY: 0.62,
          headY: 0.24 - lift,
          shoulderY: 0.30 - lift,
          hipY: 0.42 - lift,
          kneeY: 0.52,
        ),
      );
      ms += 80;
    }

    for (var i = 0; i < 10; i++) {
      frame(0);
    }
    for (var i = 0; i < 3; i++) {
      frame(0.012);
      frame(0.024);
      frame(0.024);
      frame(0.012);
      frame(0);
      frame(0);
    }
    expect(counter.state.totalJumps, 0);
  });
  test(
    'brief double contact preserves alternating support without counting',
    () {
      final counter = JumpCounter(requireFullBodyForCounting: true);
      var ms = 0;
      void frame(double left, double right, double lift) {
        counter.update(
          JumpPoseSample(
            timestamp: Duration(milliseconds: ms),
            centerY: 0.50 - lift,
            confidence: 0.95,
            bodySpan: 0.36,
            visibleLandmarkCount: 12,
            bodyCenterX: 0.5,
            bodyWidth: 0.12,
            leftFootY: left,
            rightFootY: right,
            leftAnkleY: left - 0.01,
            rightAnkleY: right - 0.01,
            leftKneeY: 0.52 - (0.63 - left) * 0.5,
            rightKneeY: 0.52 - (0.62 - right) * 0.5,
            headY: 0.24 - lift,
            shoulderY: 0.30 - lift,
            hipY: 0.42 - lift,
            kneeY: 0.52 - lift,
          ),
        );
        ms += 80;
      }

      for (var i = 0; i < 10; i++) {
        frame(0.63, 0.62, 0);
      }
      frame(0.63, 0.61, 0);
      frame(0.63, 0.62, 0);
      expect(counter.state.totalJumps, 0);
      expect(counter.alternatingDiagnostics, contains('support=1'));
      expect(
        counter.alternatingDiagnostics,
        contains('waiting_double_contact'),
      );
    },
  );

  test('recovers a locked direct-switch rhythm without airborne frames', () {
    final counter = JumpCounter(requireFullBodyForCounting: true);
    var ms = 0;
    void frame(double left, double right, double lift, {double offset = 0}) {
      counter.update(
        JumpPoseSample(
          timestamp: Duration(milliseconds: ms),
          centerY: 0.50 - lift,
          confidence: 0.95,
          bodySpan: 0.36,
          visibleLandmarkCount: 12,
          bodyCenterX: 0.5,
          bodyWidth: 0.12,
          lowerBodyOffset: offset,
          leftFootY: left,
          rightFootY: right,
          leftAnkleY: left - 0.01,
          rightAnkleY: right - 0.01,
          leftKneeY: 0.52 - (0.63 - left) * 0.5,
          rightKneeY: 0.52 - (0.62 - right) * 0.5,
          headY: 0.24 - lift,
          shoulderY: 0.30 - lift,
          hipY: 0.42 - lift,
          kneeY: 0.52 - lift,
        ),
      );
      ms += 40;
    }

    for (var i = 0; i < 10; i++) {
      frame(0.63, 0.62, 0);
    }
    for (var i = 0; i < 6; i++) {
      frame(
        i.isEven ? 0.63 : 0.617,
        i.isEven ? 0.607 : 0.62,
        0,
        offset: i.isEven ? 0.4 : -0.4,
      );
    }
    expect(counter.alternatingDiagnostics, contains('walking=true'));
    var recovered = false;
    for (var i = 0; i < 6; i++) {
      final left = i.isEven ? 0.63 : 0.617;
      final right = i.isEven ? 0.607 : 0.62;
      for (var j = 0; j < 4; j++) {
        frame(left, right, 0);
      }
      frame(i.isEven ? 0.617 : 0.63, i.isEven ? 0.62 : 0.607, 0.008);
      recovered |= counter.alternatingDiagnostics.contains(
        'lockRecovered:true',
      );
    }
    expect(recovered, isTrue, reason: counter.alternatingDiagnostics);
  });

  test('walking lock expires rather than extending on the same stance', () {
    final counter = JumpCounter();
    var ms = 0;
    void frame(double left, double right) {
      counter.update(
        JumpPoseSample(
          timestamp: Duration(milliseconds: ms),
          centerY: 0.55,
          confidence: 0.92,
          bodySpan: 0.55,
          leftFootY: left,
          rightFootY: right,
        ),
      );
      ms += 80;
    }

    for (var i = 0; i < 8; i++) {
      frame(0.82, 0.82);
    }
    for (var i = 0; i < 6; i++) {
      frame(i.isEven ? 0.82 : 0.70, i.isEven ? 0.70 : 0.82);
    }
    expect(counter.state.activity, JumpActivity.walking);
    for (var i = 0; i < 25; i++) {
      frame(0.70, 0.82);
    }
    expect(counter.alternatingDiagnostics, contains('walking=false'));
    expect(counter.state.totalJumps, 0);
  });

  test('recovers from walking lock after observed alternating hops', () {
    final counter = JumpCounter(requireFullBodyForCounting: true);
    var ms = 0;
    void frame(double left, double right, double lift, {double offset = 0}) {
      counter.update(
        JumpPoseSample(
          timestamp: Duration(milliseconds: ms),
          centerY: 0.50 - lift,
          confidence: 0.95,
          bodySpan: 0.55,
          visibleLandmarkCount: 12,
          bodyCenterX: 0.5,
          bodyWidth: 0.30,
          lowerBodyOffset: offset,
          leftFootY: left,
          rightFootY: right,
          leftAnkleY: left - 0.02,
          rightAnkleY: right - 0.02,
          leftKneeY: 0.63 - (0.82 - left) * 0.5,
          rightKneeY: 0.63 - (0.82 - right) * 0.5,
          headY: 0.20 - lift,
          shoulderY: 0.30 - lift,
          hipY: 0.43 - lift,
          kneeY: 0.63 - lift,
          handsVisible: true,
        ),
      );
      ms += 80;
    }

    for (var i = 0; i < 10; i++) {
      frame(0.82, 0.82, 0);
    }
    for (var i = 0; i < 6; i++) {
      frame(
        i.isEven ? 0.82 : 0.76,
        i.isEven ? 0.76 : 0.82,
        0,
        offset: i.isEven ? 0.4 : -0.4,
      );
    }
    expect(counter.alternatingDiagnostics, contains('walking=true'));
    for (var i = 0; i < 6; i++) {
      final leftSupport = i.isEven;
      frame(leftSupport ? 0.82 : 0.76, leftSupport ? 0.76 : 0.82, 0);
      frame(0.79, 0.75, 0.010);
      frame(0.79, 0.75, 0.010);
      frame(leftSupport ? 0.76 : 0.82, leftSupport ? 0.82 : 0.76, 0);
    }
    expect(
      counter.state.totalJumps,
      greaterThanOrEqualTo(2),
      reason: counter.alternatingDiagnostics,
    );
  });

  test(
    'counts alternating support-foot hops without counting a step twice',
    () {
      final counter = JumpCounter(requireFullBodyForCounting: true);
      var ms = 0;
      void frame(double left, double right, double lift) {
        counter.update(
          JumpPoseSample(
            timestamp: Duration(milliseconds: ms),
            centerY: 0.50 - lift,
            confidence: 0.95,
            bodySpan: 0.55,
            visibleLandmarkCount: 12,
            bodyCenterX: 0.5,
            bodyWidth: 0.30,
            leftFootY: left,
            rightFootY: right,
            leftAnkleY: left - 0.02,
            rightAnkleY: right - 0.02,
            leftKneeY: 0.63 - (0.82 - left) * 0.5,
            rightKneeY: 0.63 - (0.82 - right) * 0.5,
            headY: 0.20 - lift,
            shoulderY: 0.30 - lift,
            hipY: 0.43 - lift,
            kneeY: 0.63 - lift,
            handsVisible: true,
          ),
        );
        ms += 80;
      }

      for (var i = 0; i < 10; i++) {
        frame(0.82, 0.82, 0);
      }
      for (var i = 0; i < 4; i++) {
        final leftSupport = i.isEven;
        frame(leftSupport ? 0.82 : 0.76, leftSupport ? 0.76 : 0.82, 0);
        frame(0.79, 0.75, 0.010);
        frame(0.79, 0.75, 0.010);
        frame(leftSupport ? 0.76 : 0.82, leftSupport ? 0.82 : 0.76, 0);
        // Each left or right hop is one repetition, not one per pair.
        expect(counter.state.totalJumps, i + 1);
      }
      expect(counter.state.totalJumps, 4);
    },
  );

  test('does not count alternating feet without torso lift', () {
    final counter = JumpCounter(requireFullBodyForCounting: true);
    var ms = 0;
    void frame(double left, double right) {
      counter.update(
        JumpPoseSample(
          timestamp: Duration(milliseconds: ms),
          centerY: 0.50,
          confidence: 0.95,
          bodySpan: 0.55,
          visibleLandmarkCount: 12,
          bodyCenterX: 0.5,
          bodyWidth: 0.30,
          leftFootY: left,
          rightFootY: right,
          headY: 0.20,
          shoulderY: 0.30,
          hipY: 0.43,
          kneeY: 0.63,
          handsVisible: true,
        ),
      );
      ms += 80;
    }

    for (var i = 0; i < 10; i++) {
      frame(0.82, 0.82);
    }
    for (var i = 0; i < 8; i++) {
      frame(i.isEven ? 0.82 : 0.76, i.isEven ? 0.76 : 0.82);
      frame(0.79, 0.76);
    }
    expect(counter.state.totalJumps, 0);
  });

  test('alternating trace records rejected landing and low leg evidence', () {
    final counter = JumpCounter(requireFullBodyForCounting: true);
    var ms = 0;
    void frame(double left, double right, double torso, {double? ankle}) {
      counter.update(
        JumpPoseSample(
          timestamp: Duration(milliseconds: ms),
          centerY: 0.50 - torso,
          confidence: 0.95,
          bodySpan: 0.55,
          visibleLandmarkCount: 12,
          bodyCenterX: 0.5,
          bodyWidth: 0.3,
          leftFootY: left,
          rightFootY: right,
          leftAnkleY: ankle ?? left - 0.02,
          rightAnkleY: right - 0.02,
          leftKneeY: 0.63 - torso,
          rightKneeY: 0.63 - torso,
          headY: 0.20 - torso,
          shoulderY: 0.30 - torso,
          hipY: 0.43 - torso,
          kneeY: 0.63 - torso,
        ),
      );
      ms += 80;
    }

    for (var i = 0; i < 10; i++) {
      frame(0.82, 0.82, 0);
    }
    frame(0.82, 0.76, 0);
    frame(0.79, 0.75, 0.01, ankle: 0.79);
    frame(0.79, 0.75, 0.01, ankle: 0.79);
    frame(0.76, 0.82, 0, ankle: 0.80);
    expect(counter.state.totalJumps, 0);
    expect(counter.alternatingDiagnostics, contains('no_leg_relative_lift'));
  });

  test('alternating candidate is discarded after long missing pose gap', () {
    final counter = JumpCounter(requireFullBodyForCounting: true);
    var ms = 0;
    void frame(double? left, double? right, double lift) {
      counter.update(
        JumpPoseSample(
          timestamp: Duration(milliseconds: ms),
          centerY: 0.50 - lift,
          confidence: 0.95,
          bodySpan: 0.55,
          visibleLandmarkCount: 12,
          bodyCenterX: 0.5,
          bodyWidth: 0.3,
          leftFootY: left,
          rightFootY: right,
          headY: 0.20 - lift,
          shoulderY: 0.30 - lift,
          hipY: 0.43 - lift,
          kneeY: 0.63 - lift,
        ),
      );
      ms += 80;
    }

    for (var i = 0; i < 10; i++) {
      frame(0.82, 0.82, 0);
    }
    frame(0.82, 0.76, 0);
    frame(0.79, 0.75, 0.01);
    frame(null, null, 0.01);
    frame(null, null, 0.01);
    frame(null, null, 0.01);
    frame(0.76, 0.82, 0);
    expect(counter.state.totalJumps, 0);
  });

  test(
    'switches between alternating and two-foot jumps without duplicate counts',
    () {
      final counter = JumpCounter(requireFullBodyForCounting: true);
      var ms = 0;
      void frame(double left, double right, double lift) {
        counter.update(
          JumpPoseSample(
            timestamp: Duration(milliseconds: ms),
            centerY: 0.50 - lift,
            confidence: 0.95,
            bodySpan: 0.55,
            visibleLandmarkCount: 12,
            bodyCenterX: 0.5,
            bodyWidth: 0.3,
            leftFootY: left,
            rightFootY: right,
            leftAnkleY: left - 0.02,
            rightAnkleY: right - 0.02,
            leftKneeY: 0.63 - (0.82 - left) * 0.5,
            rightKneeY: 0.63 - (0.82 - right) * 0.5,
            headY: 0.20 - lift,
            shoulderY: 0.30 - lift,
            hipY: 0.43 - lift,
            kneeY: 0.63 - lift,
          ),
        );
        ms += 80;
      }

      for (var i = 0; i < 10; i++) {
        frame(0.82, 0.82, 0);
      }
      frame(0.82, 0.76, 0);
      frame(0.79, 0.75, 0.010);
      frame(0.79, 0.75, 0.010);
      frame(0.76, 0.82, 0);
      expect(counter.state.totalJumps, 1);
      for (var i = 0; i < 8; i++) {
        frame(0.82, 0.82, 0);
      }
      for (var i = 0; i < 3; i++) {
        frame(0.78, 0.78, 0.03);
      }
      for (var i = 0; i < 4; i++) {
        frame(0.82, 0.82, 0);
      }
      expect(counter.state.totalJumps, 2);
    },
  );

  test(
    'recognizes a small direct support switch with joint and torso evidence',
    () {
      final counter = JumpCounter(requireFullBodyForCounting: true);
      var ms = 0;
      void frame(double left, double right, double torso) {
        counter.update(
          JumpPoseSample(
            timestamp: Duration(milliseconds: ms),
            centerY: 0.52 - torso,
            confidence: 0.95,
            bodySpan: 0.36,
            visibleLandmarkCount: 12,
            bodyCenterX: 0.5,
            bodyWidth: 0.12,
            leftFootY: left,
            rightFootY: right,
            leftAnkleY: left - 0.01,
            rightAnkleY: right - 0.01,
            leftKneeY: 0.52 - (0.63 - left) * 0.5,
            rightKneeY: 0.52 - (0.62 - right) * 0.5,
            headY: 0.24 - torso,
            shoulderY: 0.30 - torso,
            hipY: 0.42 - torso,
            kneeY: 0.52 - torso,
          ),
        );
        ms += 80;
      }

      for (var i = 0; i < 10; i++) {
        frame(0.63, 0.62, 0);
      }
      frame(0.63, 0.61, 0);
      frame(0.63, 0.61, 0);
      frame(0.617, 0.62, 0.008);
      expect(counter.state.totalJumps, 1);
      expect(counter.alternatingDiagnostics, contains('direct:true'));
    },
  );

  test('rejects direct alternating steps without vertical torso motion', () {
    final counter = JumpCounter(requireFullBodyForCounting: true);
    var ms = 0;
    void frame(double left, double right) {
      counter.update(
        JumpPoseSample(
          timestamp: Duration(milliseconds: ms),
          centerY: 0.52,
          confidence: 0.95,
          bodySpan: 0.36,
          visibleLandmarkCount: 12,
          bodyCenterX: 0.5,
          bodyWidth: 0.12,
          leftFootY: left,
          rightFootY: right,
          leftAnkleY: left - 0.01,
          rightAnkleY: right - 0.01,
          leftKneeY: 0.52 - (0.63 - left) * 0.5,
          rightKneeY: 0.52 - (0.62 - right) * 0.5,
          headY: 0.24,
          shoulderY: 0.30,
          hipY: 0.42,
          kneeY: 0.52,
        ),
      );
      ms += 80;
    }

    for (var i = 0; i < 10; i++) {
      frame(0.63, 0.62);
    }
    for (var i = 0; i < 12; i++) {
      frame(0.63, 0.61);
      frame(0.617, 0.62);
    }
    expect(counter.state.totalJumps, 0);
  });

  test('counts a coordinated short hop below the normal torso threshold', () {
    final counter = JumpCounter(requireFullBodyForCounting: true);
    var ms = 0;
    void frame(double lift) {
      counter.update(
        JumpPoseSample(
          timestamp: Duration(milliseconds: ms),
          centerY: 0.52 - lift,
          confidence: 0.95,
          bodySpan: 0.36,
          visibleLandmarkCount: 12,
          bodyCenterX: 0.5,
          bodyWidth: 0.12,
          leftFootY: 0.63 - lift,
          rightFootY: 0.62 - lift,
          leftAnkleY: 0.62 - lift,
          rightAnkleY: 0.61 - lift,
          leftKneeY: 0.52 - lift,
          rightKneeY: 0.52 - lift,
          headY: 0.24 - lift,
          shoulderY: 0.30 - lift,
          hipY: 0.42 - lift,
          kneeY: 0.52 - lift,
        ),
      );
      ms += 80;
    }

    for (var i = 0; i < 10; i++) {
      frame(0);
    }
    frame(0.0035);
    frame(0.007);
    frame(0.007);
    frame(0.003);
    frame(0);
    frame(0);
    expect(counter.state.totalJumps, 1);
  });

  test(
    'diagnoses calibration, frame validity and camera reset independently',
    () {
      final counter = JumpCounter(requireFullBodyForCounting: true);
      var ms = 0;
      JumpPoseSample frame() => JumpPoseSample(
        timestamp: Duration(milliseconds: ms),
        centerY: 0.5,
        confidence: 0.95,
        bodySpan: 0.55,
        visibleLandmarkCount: 12,
        leftFootY: 0.82,
        rightFootY: 0.82,
        headY: 0.20,
        shoulderY: 0.30,
        hipY: 0.43,
        kneeY: 0.63,
      );
      var sample = frame();
      counter.update(sample);
      var line = counter.decisionDiagnostics(sample, sample.timestamp);
      expect(line, contains('refEval=true'));
      expect(line, contains('groundDecision=collecting'));
      expect(line, contains('groundFrames=1/8'));
      for (var i = 0; i < 8; i++) {
        ms += 80;
        sample = frame();
        counter.update(sample);
      }
      line = counter.decisionDiagnostics(sample, sample.timestamp);
      expect(line, contains('groundCalibrations=1'));
      expect(line, contains('ground=0.820/0.820'));
      counter.invalidatePose();
      line = counter.decisionDiagnostics(null, Duration(milliseconds: ms));
      expect(line, contains('refEval=false'));
      expect(line, contains('refDecision=invalid_pose'));
      expect(line, contains('altEval=false'));
      counter.setExternalCameraShaking(true);
      line = counter.decisionDiagnostics(null, Duration(milliseconds: ms));
      expect(line, contains('groundReset=camera_guard'));
      expect(line, contains('groundResetSeq=1'));
      expect(line, contains('ground=-/-'));
    },
  );

  test('calibrates foot baseline during continuous coordinated movement', () {
    final counter = JumpCounter(requireFullBodyForCounting: true);
    var sawMotionCalibration = false;
    for (var i = 0; i < 32; i++) {
      final lift = i.isEven ? 0.0 : 0.025;
      final sample = JumpPoseSample(
        timestamp: Duration(milliseconds: i * 40),
        centerY: 0.5 - lift,
        confidence: 0.95,
        bodySpan: 0.55,
        visibleLandmarkCount: 12,
        leftFootY: 0.82 - lift,
        rightFootY: 0.82 - lift,
        headY: 0.20 - lift,
        shoulderY: 0.30 - lift,
        hipY: 0.43 - lift,
        kneeY: 0.63 - lift,
      );
      counter.update(sample);
      final trace = counter.decisionDiagnostics(sample, sample.timestamp);
      sawMotionCalibration |= trace.contains(
        'groundDecision=calibrated_motion_window',
      );
    }
    expect(sawMotionCalibration, isTrue);
  });

  test(
    'recovers a sustained smaller reference shift without counting a jump',
    () {
      final counter = JumpCounter(requireFullBodyForCounting: true);
      var recovered = false;
      for (var i = 0; i < 24; i++) {
        final shift = i < 8 ? 0.0 : (i.isEven ? 0.025 : 0.031);
        final sample = JumpPoseSample(
          timestamp: Duration(milliseconds: i * 80),
          centerY: 0.50 + shift,
          confidence: 0.95,
          bodySpan: 0.35,
          visibleLandmarkCount: 12,
          leftFootY: 0.82 + shift,
          rightFootY: 0.82 + shift,
          headY: 0.20 + shift,
          shoulderY: 0.30 + shift,
          hipY: 0.43 + shift,
          kneeY: 0.63 + shift,
        );
        counter.update(sample);
        recovered |= counter
            .decisionDiagnostics(sample, sample.timestamp)
            .contains('refDecision=参考姿态偏高，已恢复基线');
      }
      expect(recovered, isTrue);
      expect(counter.state.totalJumps, 0);
    },
  );

  test('motion ground baseline resists one badly tracked foot landmark', () {
    final counter = JumpCounter(requireFullBodyForCounting: true);
    for (var i = 0; i < 25; i++) {
      final lift = i.isEven ? 0.0 : 0.025;
      final sample = JumpPoseSample(
        timestamp: Duration(milliseconds: i * 40),
        centerY: 0.5 - lift,
        confidence: 0.95,
        bodySpan: 0.55,
        visibleLandmarkCount: 12,
        leftFootY: i == 12 ? 0.98 : 0.82 - lift,
        rightFootY: 0.82 - lift,
        headY: 0.20 - lift,
        shoulderY: 0.30 - lift,
        hipY: 0.43 - lift,
        kneeY: 0.63 - lift,
      );
      counter.update(sample);
    }
    final trace = counter.decisionDiagnostics(
      null,
      const Duration(milliseconds: 960),
    );
    expect(trace, contains('groundCalibrations=1'));
    expect(trace, contains('ground=0.820/0.820'));
  });

  test('a transient reference shift does not trigger sustained recovery', () {
    final counter = JumpCounter(requireFullBodyForCounting: true);
    var recovered = false;
    for (var i = 0; i < 18; i++) {
      final shift = i == 10 ? 0.028 : 0.0;
      final sample = JumpPoseSample(
        timestamp: Duration(milliseconds: i * 80),
        centerY: 0.50 + shift,
        confidence: 0.95,
        bodySpan: 0.35,
        visibleLandmarkCount: 12,
        leftFootY: 0.82 + shift,
        rightFootY: 0.82 + shift,
        headY: 0.20 + shift,
        shoulderY: 0.30 + shift,
        hipY: 0.43 + shift,
        kneeY: 0.63 + shift,
      );
      counter.update(sample);
      recovered |= counter
          .decisionDiagnostics(sample, sample.timestamp)
          .contains('refDecision=参考姿态偏高，已恢复基线');
    }
    expect(recovered, isFalse);
    expect(counter.state.totalJumps, 0);
  });

  test('rebases a stale foot floor during sustained alternating movement', () {
    final counter = JumpCounter(requireFullBodyForCounting: true);
    var ms = 0;
    var rebased = false;
    void frame(double left, double right) {
      final sample = JumpPoseSample(
        timestamp: Duration(milliseconds: ms),
        centerY: 0.50,
        confidence: 0.95,
        bodySpan: 0.55,
        visibleLandmarkCount: 12,
        bodyCenterX: 0.5,
        bodyWidth: 0.3,
        leftFootY: left,
        rightFootY: right,
        headY: 0.20,
        shoulderY: 0.30,
        hipY: 0.43,
        kneeY: 0.63,
      );
      counter.update(sample);
      rebased |= counter
          .decisionDiagnostics(sample, sample.timestamp)
          .contains('groundDecision=rebased_stale_motion');
      ms += 40;
    }

    for (var i = 0; i < 10; i++) {
      frame(0.82, 0.82);
    }
    for (var i = 0; i < 38; i++) {
      // An occasional foot frame approaches the old floor; the rest of the
      // window still shows that both baselines have shifted.
      frame(
        i % 12 == 0 ? 0.805 : (i.isEven ? 0.70 : 0.68),
        i.isEven ? 0.68 : 0.70,
      );
    }
    expect(rebased, isTrue);
    final line = counter.decisionDiagnostics(null, Duration(milliseconds: ms));
    expect(line, contains('groundReset=stale_floor'));
    expect(counter.state.totalJumps, 0);
  });

  test('does not rebase a stale floor from a raised motionless foot', () {
    final counter = JumpCounter(requireFullBodyForCounting: true);
    var ms = 0;
    var rebased = false;
    void frame(double left, double right) {
      final sample = JumpPoseSample(
        timestamp: Duration(milliseconds: ms),
        centerY: 0.50,
        confidence: 0.95,
        bodySpan: 0.55,
        visibleLandmarkCount: 12,
        bodyCenterX: 0.5,
        bodyWidth: 0.3,
        leftFootY: left,
        rightFootY: right,
        headY: 0.20,
        shoulderY: 0.30,
        hipY: 0.43,
        kneeY: 0.63,
      );
      counter.update(sample);
      rebased |= counter
          .decisionDiagnostics(sample, sample.timestamp)
          .contains('groundDecision=rebased_stale_motion');
      ms += 40;
    }

    for (var i = 0; i < 10; i++) {
      frame(0.82, 0.82);
    }
    for (var i = 0; i < 38; i++) {
      frame(0.68, i.isEven ? 0.68 : 0.70);
    }
    expect(rebased, isFalse);
  });

  test('counts each successive direct left and right hop', () {
    final counter = JumpCounter(requireFullBodyForCounting: true);
    var ms = 0;
    void frame(double left, double right, double lift) {
      counter.update(
        JumpPoseSample(
          timestamp: Duration(milliseconds: ms),
          centerY: 0.50 - lift,
          confidence: 0.95,
          bodySpan: 0.36,
          visibleLandmarkCount: 12,
          bodyCenterX: 0.5,
          bodyWidth: 0.12,
          leftFootY: left,
          rightFootY: right,
          leftAnkleY: left - 0.01,
          rightAnkleY: right - 0.01,
          leftKneeY: 0.52 - (0.63 - left) * 0.5,
          rightKneeY: 0.52 - (0.62 - right) * 0.5,
          headY: 0.24 - lift,
          shoulderY: 0.30 - lift,
          hipY: 0.42 - lift,
          kneeY: 0.52 - lift,
        ),
      );
      ms += 80;
    }

    for (var i = 0; i < 10; i++) {
      frame(0.63, 0.62, 0);
    }
    frame(0.63, 0.61, 0);
    frame(0.63, 0.61, 0);
    frame(0.617, 0.62, 0.008);
    expect(counter.state.totalJumps, 1);
    for (var i = 0; i < 3; i++) {
      frame(0.617, 0.62, 0);
    }
    frame(0.63, 0.607, 0.008);
    expect(counter.state.totalJumps, 2);
    for (var i = 0; i < 3; i++) {
      frame(0.63, 0.607, 0);
    }
    frame(0.617, 0.62, 0.008);
    expect(counter.state.totalJumps, 3);
    // Once hopping ends, ordinary steps with no torso bounce stay uncounted.
    for (var i = 0; i < 16; i++) {
      frame(i.isEven ? 0.63 : 0.617, i.isEven ? 0.607 : 0.62, 0);
    }
    expect(counter.state.totalJumps, 3);
  });

  test('counts consecutive opposite-foot hops 200ms apart', () {
    final counter = JumpCounter(requireFullBodyForCounting: true);
    var ms = 0;
    void frame(double left, double right, double lift) {
      counter.update(
        JumpPoseSample(
          timestamp: Duration(milliseconds: ms),
          centerY: 0.50 - lift,
          confidence: 0.95,
          bodySpan: 0.36,
          visibleLandmarkCount: 12,
          bodyCenterX: 0.5,
          bodyWidth: 0.12,
          leftFootY: left,
          rightFootY: right,
          leftAnkleY: left - 0.01,
          rightAnkleY: right - 0.01,
          leftKneeY: 0.52 - (0.63 - left) * 0.5,
          rightKneeY: 0.52 - (0.62 - right) * 0.5,
          headY: 0.24 - lift,
          shoulderY: 0.30 - lift,
          hipY: 0.42 - lift,
          kneeY: 0.52 - lift,
        ),
      );
      ms += 50;
    }

    for (var i = 0; i < 10; i++) {
      frame(0.63, 0.62, 0);
    }
    frame(0.63, 0.61, 0);
    frame(0.63, 0.61, 0);
    frame(0.617, 0.62, 0.008);
    expect(counter.state.totalJumps, 1);
    for (var i = 0; i < 3; i++) {
      frame(0.617, 0.62, 0);
    }
    frame(0.63, 0.607, 0.008);
    expect(counter.state.totalJumps, 2);
  });

  test(
    'independent foot cycle generates a candidate when support path is waiting',
    () {
      final counter = JumpCounter(requireFullBodyForCounting: true);
      var ms = 0;
      void frame(double left, double right, double lift) {
        final sample = JumpPoseSample(
          timestamp: Duration(milliseconds: ms),
          centerY: 0.5 - lift,
          confidence: 0.95,
          bodySpan: 0.36,
          visibleLandmarkCount: 12,
          bodyCenterX: 0.5,
          bodyWidth: 0.12,
          leftFootY: left,
          rightFootY: right,
          leftAnkleY: left - 0.01,
          rightAnkleY: right - 0.01,
          leftKneeY: 0.52 - (0.63 - left) * 0.5,
          rightKneeY: 0.52 - (0.62 - right) * 0.5,
          headY: 0.24 - lift,
          shoulderY: 0.30 - lift,
          hipY: 0.42 - lift,
          kneeY: 0.52 - lift,
        );
        counter.update(sample);
        ms += 80;
      }

      for (var i = 0; i < 10; i++) {
        frame(0.63, 0.62, 0);
      }
      frame(0.617, 0.614, 0.008);
      frame(0.616, 0.612, 0.009);
      frame(0.63, 0.614, 0.004);
      expect(counter.state.totalJumps, 1);
      expect(counter.alternatingDiagnostics, contains('footCycles=counted/'));
    },
  );

  test('independent foot swing without support lift does not count', () {
    final counter = JumpCounter(requireFullBodyForCounting: true);
    var ms = 0;
    void frame(double left, double torso) {
      counter.update(
        JumpPoseSample(
          timestamp: Duration(milliseconds: ms),
          centerY: 0.5 - torso,
          confidence: 0.95,
          bodySpan: 0.36,
          visibleLandmarkCount: 12,
          bodyCenterX: 0.5,
          bodyWidth: 0.12,
          leftFootY: left,
          rightFootY: 0.62,
          leftAnkleY: left - 0.01,
          rightAnkleY: 0.61,
          leftKneeY: 0.52 - (0.63 - left) * 0.5,
          rightKneeY: 0.52,
          headY: 0.24 - torso,
          shoulderY: 0.30 - torso,
          hipY: 0.42 - torso,
          kneeY: 0.52 - torso,
        ),
      );
      ms += 80;
    }

    for (var i = 0; i < 10; i++) {
      frame(0.63, 0);
    }
    frame(0.60, 0.008);
    frame(0.60, 0.009);
    frame(0.63, 0);
    expect(counter.state.totalJumps, 0);
  });

  test('counts complete jump cycles from stable vertical motion', () {
    final counter = JumpCounter();
    final positions = <double>[
      0.62,
      0.59,
      0.54,
      0.49,
      0.43,
      0.39,
      0.44,
      0.51,
      0.58,
      0.63,
      0.60,
      0.55,
      0.49,
      0.42,
      0.38,
      0.45,
      0.52,
      0.59,
      0.64,
    ];

    for (var i = 0; i < positions.length; i++) {
      counter.update(
        JumpPoseSample(
          timestamp: Duration(milliseconds: i * 120),
          centerY: positions[i],
          confidence: 0.92,
        ),
      );
    }

    expect(counter.state.totalJumps, 2);
    expect(counter.state.longestStreak, 2);
    expect(counter.state.currentStreak, 2);
    expect(counter.state.isPoseReliable, isTrue);
  });

  test('counts low-amplitude continuous jumps like the calibration video', () {
    final counter = JumpCounter();
    const expectedJumps = 36;
    const periodMs = 640;

    for (var ms = 0; ms <= expectedJumps * periodMs + 480; ms += 80) {
      final phase = (ms % periodMs) / periodMs;
      final centerY = 0.55 + 0.035 * math.cos(2 * math.pi * phase);

      counter.update(
        JumpPoseSample(
          timestamp: Duration(milliseconds: ms),
          centerY: centerY,
          confidence: 0.92,
        ),
      );
    }

    expect(counter.state.totalJumps, expectedJumps);
    expect(counter.state.longestStreak, expectedJumps);
    expect(counter.state.currentStreak, expectedJumps);
  });

  test('ignores motion when the pose does not look like a full body', () {
    final counter = JumpCounter();
    const periodMs = 640;

    for (var ms = 0; ms < 4000; ms += 80) {
      final phase = (ms % periodMs) / periodMs;
      final centerY = 0.55 + 0.045 * math.cos(2 * math.pi * phase);

      counter.update(
        JumpPoseSample(
          timestamp: Duration(milliseconds: ms),
          centerY: centerY,
          confidence: 0.93,
          bodySpan: 0.08,
          visibleLandmarkCount: 3,
        ),
      );
    }

    expect(counter.state.totalJumps, 0);
    expect(counter.state.currentStreak, 0);
    expect(counter.state.isPoseReliable, isFalse);
  });

  test('does not count seated or partial-body motion in recording mode', () {
    final counter = JumpCounter(requireFullBodyForCounting: true);

    for (var index = 0; index < 40; index++) {
      final phase = (index % 8) / 8;
      counter.update(
        JumpPoseSample(
          timestamp: Duration(milliseconds: index * 120),
          centerY: 0.52 + 0.06 * math.cos(2 * math.pi * phase),
          confidence: 0.92,
          bodySpan: 0.48,
          visibleLandmarkCount: 8,
          bodyCenterX: 0.5,
          bodyWidth: 0.34,
        ),
      );
    }

    expect(counter.state.totalJumps, 0);
  });

  test('counts jumps with normal pose variation', () {
    final counter = JumpCounter();
    const expectedJumps = 12;
    const periodMs = 640;

    for (var ms = 0; ms <= expectedJumps * periodMs + 480; ms += 80) {
      final phase = (ms % periodMs) / periodMs;
      final centerY = 0.55 + 0.035 * math.cos(2 * math.pi * phase);
      counter.update(
        JumpPoseSample(
          timestamp: Duration(milliseconds: ms),
          centerY: centerY,
          confidence: 0.92,
          bodySpan: 0.55,
          visibleLandmarkCount: 8,
        ),
      );
    }

    expect(counter.state.totalJumps, expectedJumps);
  });

  test('detects full body visibility from stable pose bounds', () {
    final counter = JumpCounter();

    counter.update(
      const JumpPoseSample(
        timestamp: Duration.zero,
        centerY: 0.55,
        confidence: 0.92,
        bodySpan: 0.55,
        visibleLandmarkCount: 10,
        bodyCenterX: 0.50,
        bodyWidth: 0.32,
      ),
    );

    expect(counter.state.isFullBodyVisible, isTrue);
  });

  test('allows a full body positioned away from the screen center', () {
    final counter = JumpCounter();

    counter.update(
      const JumpPoseSample(
        timestamp: Duration.zero,
        centerY: 0.55,
        confidence: 0.92,
        bodySpan: 0.55,
        visibleLandmarkCount: 10,
        bodyCenterX: 0.12,
        bodyWidth: 0.30,
        bodyTopY: 0.04,
        bodyBottomY: 0.96,
        handsVisible: true,
      ),
    );

    expect(counter.state.isFullBodyVisible, isTrue);
  });

  test('does not count jumps until counting is enabled', () {
    final counter = JumpCounter()..setCountingEnabled(false);
    const positions = <double>[0.62, 0.54, 0.43, 0.38, 0.47, 0.58, 0.64];

    for (var index = 0; index < positions.length; index++) {
      counter.update(
        JumpPoseSample(
          timestamp: Duration(milliseconds: index * 120),
          centerY: positions[index],
          confidence: 0.92,
          bodySpan: 0.55,
          visibleLandmarkCount: 10,
          bodyCenterX: 0.50,
          bodyWidth: 0.32,
        ),
      );
    }

    expect(counter.state.isFullBodyVisible, isTrue);
    expect(counter.state.totalJumps, 0);
  });

  test('counts complete two-foot airborne and landing cycles', () {
    final counter = JumpCounter();
    var ms = 0;

    for (var index = 0; index < 8; index++) {
      counter.update(
        JumpPoseSample(
          timestamp: Duration(milliseconds: ms),
          centerY: 0.55,
          confidence: 0.92,
          bodySpan: 0.55,
          leftFootY: 0.82,
          rightFootY: 0.82,
        ),
      );
      ms += 80;
    }

    for (var jump = 0; jump < 2; jump++) {
      for (var index = 0; index < 2; index++) {
        counter.update(
          JumpPoseSample(
            timestamp: Duration(milliseconds: ms),
            centerY: 0.50,
            confidence: 0.92,
            bodySpan: 0.55,
            leftFootY: 0.70,
            rightFootY: 0.70,
          ),
        );
        ms += 80;
      }
      counter.update(
        JumpPoseSample(
          timestamp: Duration(milliseconds: ms),
          centerY: 0.55,
          confidence: 0.92,
          bodySpan: 0.55,
          leftFootY: 0.82,
          rightFootY: 0.82,
        ),
      );
      ms += 80;
      counter.update(
        JumpPoseSample(
          timestamp: Duration(milliseconds: ms),
          centerY: 0.55,
          confidence: 0.92,
          bodySpan: 0.55,
          leftFootY: 0.82,
          rightFootY: 0.82,
        ),
      );
      ms += 80;
    }

    expect(counter.state.totalJumps, 2);
  });

  test('counts a normal jump in production full-body mode', () {
    final counter = JumpCounter(requireFullBodyForCounting: true);
    var ms = 0;

    JumpPoseSample sample({
      required double footY,
      required double headY,
      required double hipY,
      required double kneeY,
    }) {
      return JumpPoseSample(
        timestamp: Duration(milliseconds: ms),
        centerY: (headY + hipY + kneeY + footY) / 4,
        confidence: 0.95,
        bodySpan: 0.55,
        visibleLandmarkCount: 12,
        bodyCenterX: 0.5,
        bodyWidth: 0.30,
        leftFootY: footY,
        rightFootY: footY,
        headY: headY,
        hipY: hipY,
        kneeY: kneeY,
        handsVisible: true,
      );
    }

    for (var index = 0; index < 8; index++) {
      counter.update(sample(footY: 0.82, headY: 0.20, hipY: 0.43, kneeY: 0.63));
      ms += 80;
    }
    for (var index = 0; index < 3; index++) {
      counter.update(sample(footY: 0.70, headY: 0.16, hipY: 0.39, kneeY: 0.57));
      ms += 80;
    }
    for (var index = 0; index < 3; index++) {
      counter.update(sample(footY: 0.82, headY: 0.20, hipY: 0.43, kneeY: 0.63));
      ms += 80;
    }

    expect(counter.state.totalJumps, 1);
  });

  test('counts a reference-position cycle without a floor calibration', () {
    final counter = JumpCounter(requireFullBodyForCounting: true);

    JumpPoseSample sample(int ms, double offset) {
      return JumpPoseSample(
        timestamp: Duration(milliseconds: ms),
        centerY: 0.52 + offset,
        confidence: 0.95,
        bodySpan: 0.55,
        visibleLandmarkCount: 12,
        bodyCenterX: 0.5,
        bodyWidth: 0.30,
        leftFootY: 0.82 + offset,
        rightFootY: 0.82 + offset,
        headY: 0.20 + offset,
        shoulderY: 0.31 + offset,
        hipY: 0.43 + offset,
        kneeY: 0.63 + offset,
        handsVisible: true,
      );
    }

    // Only two neutral frames are provided before takeoff. The counter must
    // use the pre-jump pose reference and must not wait for eight floor frames.
    counter.update(sample(0, 0.0));
    counter.update(sample(80, 0.0));
    counter.update(sample(160, -0.015));
    counter.update(sample(200, -0.015));
    counter.update(sample(240, 0.0));
    counter.update(sample(280, 0.0));

    expect(counter.state.totalJumps, 1);
    expect(counter.lastDecision, contains('参考姿态'));
  });

  test(
    'rebuilds the reference after a count instead of latching a high pose',
    () {
      final counter = JumpCounter(requireFullBodyForCounting: true);

      JumpPoseSample sample(int ms, double coreY) {
        return JumpPoseSample(
          timestamp: Duration(milliseconds: ms),
          centerY: coreY + 0.10,
          confidence: 0.95,
          bodySpan: 0.55,
          visibleLandmarkCount: 12,
          bodyCenterX: 0.5,
          bodyWidth: 0.30,
          leftFootY: coreY + 0.48,
          rightFootY: coreY + 0.48,
          headY: coreY - 0.20,
          shoulderY: coreY - 0.05,
          hipY: coreY + 0.05,
          kneeY: coreY + 0.25,
          handsVisible: true,
        );
      }

      // First cycle deliberately finishes at a high core position. The next
      // cycle starts from a lower, normal position and must not inherit 0.31
      // as its permanent reference.
      for (final item in <List<double>>[
        <double>[0, 0.31],
        <double>[80, 0.295],
        <double>[160, 0.295],
        <double>[240, 0.31],
        <double>[320, 0.31],
        <double>[400, 0.39],
        <double>[480, 0.33],
        <double>[560, 0.41],
        <double>[640, 0.33],
        <double>[720, 0.33],
        <double>[800, 0.39],
        <double>[880, 0.39],
      ]) {
        counter.update(sample(item[0].toInt(), item[1]));
      }

      expect(counter.state.totalJumps, 2);
    },
  );

  test('does not treat coordinated vertical body motion as camera drift', () {
    final counter = JumpCounter(requireFullBodyForCounting: true);

    JumpPoseSample sample(int ms, double offset) {
      return JumpPoseSample(
        timestamp: Duration(milliseconds: ms),
        centerY: 0.48 + offset,
        confidence: 0.95,
        bodySpan: 0.55 + offset.abs() * 0.45,
        visibleLandmarkCount: 12,
        bodyCenterX: 0.5,
        bodyWidth: 0.30 + offset.abs() * 0.35,
        leftFootY: 0.82 + offset,
        rightFootY: 0.82 + offset,
        headY: 0.20 + offset,
        shoulderY: 0.31 + offset,
        hipY: 0.43 + offset,
        kneeY: 0.63 + offset,
        handsVisible: true,
      );
    }

    var ms = 0;
    for (var index = 0; index < 8; index++) {
      counter.update(sample(ms, 0.0));
      ms += 80;
    }
    const offsets = <double>[
      -0.03,
      -0.08,
      -0.11,
      -0.07,
      -0.02,
      0.0,
      -0.03,
      -0.08,
      -0.11,
      -0.07,
      -0.02,
      0.0,
    ];
    for (final offset in offsets) {
      counter.update(sample(ms, offset));
      ms += 80;
    }
    counter.update(sample(ms, 0.0));

    expect(counter.state.totalJumps, greaterThanOrEqualTo(1));
    expect(counter.isBodyDrifting, isFalse);
  });

  test('accepts a landing inside the pose settling band', () {
    final counter = JumpCounter(requireFullBodyForCounting: true);
    var ms = 0;

    JumpPoseSample sample(double footY) {
      return JumpPoseSample(
        timestamp: Duration(milliseconds: ms),
        centerY: 0.55,
        confidence: 0.95,
        bodySpan: 0.55,
        visibleLandmarkCount: 12,
        bodyCenterX: 0.5,
        bodyWidth: 0.30,
        leftFootY: footY,
        rightFootY: footY,
        handsVisible: true,
      );
    }

    for (var index = 0; index < 8; index++) {
      counter.update(sample(0.82));
      ms += 80;
    }
    for (var index = 0; index < 2; index++) {
      counter.update(sample(0.70));
      ms += 80;
    }
    // The pose has almost landed, but both feet remain about 0.015 above the
    // calibrated floor, outside strict contact and inside the settling band.
    for (var index = 0; index < 2; index++) {
      counter.update(sample(0.805));
      ms += 80;
    }
    expect(counter.state.totalJumps, 1);
  });

  test('counts a valid jump after a slow cycle and resets the streak', () {
    final counter = JumpCounter();
    const cycle = <double>[0.62, 0.54, 0.43, 0.38, 0.47, 0.58];

    for (var index = 0; index < cycle.length; index++) {
      counter.update(
        JumpPoseSample(
          timestamp: Duration(milliseconds: index * 120),
          centerY: cycle[index],
          confidence: 0.9,
        ),
      );
    }
    // First landing is at 600 ms. The next landing is 1.9 seconds later:
    // slower than the rhythm window, but still not a pause.
    for (var index = 0; index < cycle.length; index++) {
      counter.update(
        JumpPoseSample(
          timestamp: Duration(milliseconds: 1900 + index * 120),
          centerY: cycle[index],
          confidence: 0.9,
        ),
      );
    }

    expect(counter.state.totalJumps, 2);
    expect(counter.state.currentStreak, 1);
    expect(counter.state.currentBpm, 0);
  });

  test(
    'counts a confirmed landing without requiring extra body-lift validation',
    () {
      final counter = JumpCounter(requireFullBodyForCounting: true);
      var ms = 0;

      JumpPoseSample sample({required double footY, required double hipY}) {
        return JumpPoseSample(
          timestamp: Duration(milliseconds: ms),
          centerY: 0.55,
          confidence: 0.95,
          bodySpan: 0.55,
          visibleLandmarkCount: 12,
          bodyCenterX: 0.5,
          bodyWidth: 0.30,
          leftFootY: footY,
          rightFootY: footY,
          headY: hipY - 0.23,
          hipY: hipY,
          kneeY: hipY + 0.20,
          handsVisible: true,
        );
      }

      for (var index = 0; index < 8; index++) {
        counter.update(sample(footY: 0.82, hipY: 0.43));
        ms += 80;
      }
      // Both feet leave the ground, while the torso moves with them. This can
      // fail the relative foot-to-hip lift check but is still a valid cycle.
      counter.update(sample(footY: 0.79, hipY: 0.40));
      ms += 120;
      counter.update(sample(footY: 0.79, hipY: 0.40));
      ms += 120;
      counter.update(sample(footY: 0.82, hipY: 0.43));
      ms += 80;
      counter.update(sample(footY: 0.82, hipY: 0.43));

      expect(counter.state.totalJumps, 1);
    },
  );

  test('counts a low-amplitude synchronized jump in production mode', () {
    final counter = JumpCounter(requireFullBodyForCounting: true);
    var ms = 0;

    JumpPoseSample sample({required double footY}) {
      return JumpPoseSample(
        timestamp: Duration(milliseconds: ms),
        centerY: 0.55,
        confidence: 0.95,
        bodySpan: 0.55,
        visibleLandmarkCount: 12,
        bodyCenterX: 0.5,
        bodyWidth: 0.30,
        leftFootY: footY,
        rightFootY: footY,
        handsVisible: true,
      );
    }

    for (var index = 0; index < 8; index++) {
      counter.update(sample(footY: 0.82));
      ms += 80;
    }
    for (var index = 0; index < 2; index++) {
      counter.update(sample(footY: 0.811));
      ms += 80;
    }
    for (var index = 0; index < 2; index++) {
      counter.update(sample(footY: 0.82));
      ms += 80;
    }

    expect(counter.state.totalJumps, 1);
  });

  test('counts a short 34ms airborne jump with a narrow but complete pose', () {
    final counter = JumpCounter(requireFullBodyForCounting: true);

    JumpPoseSample sample(
      int ms, {
      required double footY,
      required double headY,
      required double hipY,
      required double kneeY,
    }) {
      return JumpPoseSample(
        timestamp: Duration(milliseconds: ms),
        centerY: (headY + hipY + kneeY + footY) / 4,
        confidence: 0.95,
        bodySpan: 0.55,
        visibleLandmarkCount: 12,
        bodyCenterX: 0.5,
        bodyWidth: 0.046,
        leftFootY: footY,
        rightFootY: footY,
        headY: headY,
        shoulderY: headY + 0.11,
        hipY: hipY,
        kneeY: kneeY,
        handsVisible: true,
      );
    }

    for (var index = 0; index < 8; index++) {
      counter.update(
        sample(index * 80, footY: 0.82, headY: 0.20, hipY: 0.43, kneeY: 0.63),
      );
    }
    // The original production floor was 60ms. This is intentionally shorter
    // while still retaining two airborne and two grounded confirmations.
    counter.update(
      sample(640, footY: 0.80, headY: 0.18, hipY: 0.41, kneeY: 0.61),
    );
    counter.update(
      sample(657, footY: 0.80, headY: 0.18, hipY: 0.41, kneeY: 0.61),
    );
    counter.update(
      sample(674, footY: 0.82, headY: 0.20, hipY: 0.43, kneeY: 0.63),
    );
    counter.update(
      sample(675, footY: 0.82, headY: 0.20, hipY: 0.43, kneeY: 0.63),
    );

    expect(counter.state.totalJumps, 1);
    expect(counter.state.isFullBodyVisible, isTrue);
  });

  test(
    'caps noisy ground threshold instead of merging a jump into airborne state',
    () {
      final counter = JumpCounter();
      var ms = 0;
      final noisyGround = <double>[
        0.82,
        0.84,
        0.80,
        0.83,
        0.79,
        0.85,
        0.81,
        0.84,
      ];

      for (final footY in noisyGround) {
        counter.update(
          JumpPoseSample(
            timestamp: Duration(milliseconds: ms),
            centerY: 0.55,
            confidence: 0.95,
            bodySpan: 0.55,
            leftFootY: footY,
            rightFootY: footY,
          ),
        );
        ms += 80;
      }
      for (var index = 0; index < 2; index++) {
        counter.update(
          JumpPoseSample(
            timestamp: Duration(milliseconds: ms),
            centerY: 0.50,
            confidence: 0.95,
            bodySpan: 0.55,
            leftFootY: 0.80,
            rightFootY: 0.80,
          ),
        );
        ms += 80;
      }
      for (var index = 0; index < 2; index++) {
        counter.update(
          JumpPoseSample(
            timestamp: Duration(milliseconds: ms),
            centerY: 0.55,
            confidence: 0.95,
            bodySpan: 0.55,
            leftFootY: 0.84,
            rightFootY: 0.84,
          ),
        );
        ms += 80;
      }

      expect(counter.state.totalJumps, 1);
      expect(
        counter.diagnosticsFor(
          JumpPoseSample(
            timestamp: Duration(milliseconds: ms),
            centerY: 0.55,
            confidence: 0.95,
            bodySpan: 0.55,
            leftFootY: 0.84,
            rightFootY: 0.84,
          ),
        ),
        contains('threshold:'),
      );
    },
  );

  test('does not lose a low-amplitude jump when both feet drop briefly', () {
    final counter = JumpCounter(requireFullBodyForCounting: true);
    var ms = 0;

    JumpPoseSample sample({double? leftFootY, double? rightFootY}) {
      return JumpPoseSample(
        timestamp: Duration(milliseconds: ms),
        centerY: 0.55,
        confidence: 0.95,
        bodySpan: 0.55,
        visibleLandmarkCount: 12,
        bodyCenterX: 0.5,
        bodyWidth: 0.30,
        leftFootY: leftFootY,
        rightFootY: rightFootY,
        handsVisible: true,
      );
    }

    for (var index = 0; index < 8; index++) {
      counter.update(sample(leftFootY: 0.82, rightFootY: 0.82));
      ms += 80;
    }
    for (var index = 0; index < 2; index++) {
      counter.update(sample(leftFootY: 0.811, rightFootY: 0.811));
      ms += 80;
    }
    // Simulate motion blur hiding the lower body for one detector result.
    counter.update(sample());
    ms += 80;
    for (var index = 0; index < 2; index++) {
      counter.update(sample(leftFootY: 0.82, rightFootY: 0.82));
      ms += 80;
    }

    expect(counter.state.totalJumps, 1);
  });

  test('does not let the contact baseline follow a sustained small hop', () {
    final counter = JumpCounter(requireFullBodyForCounting: true);
    var ms = 0;

    JumpPoseSample sample(double footY) {
      return JumpPoseSample(
        timestamp: Duration(milliseconds: ms),
        centerY: 0.55,
        confidence: 0.95,
        bodySpan: 0.55,
        visibleLandmarkCount: 12,
        bodyCenterX: 0.5,
        bodyWidth: 0.30,
        leftFootY: footY,
        rightFootY: footY,
        handsVisible: true,
      );
    }

    for (var index = 0; index < 8; index++) {
      counter.update(sample(0.82));
      ms += 80;
    }
    for (var index = 0; index < 8; index++) {
      counter.update(sample(0.811));
      ms += 80;
    }
    for (var index = 0; index < 2; index++) {
      counter.update(sample(0.82));
      ms += 80;
    }

    expect(counter.state.totalJumps, 1);
  });

  test('uses synchronized foot-to-hip lift as a soft small-hop signal', () {
    final counter = JumpCounter(requireFullBodyForCounting: true);
    var ms = 0;

    JumpPoseSample sample({required double footY, required double hipY}) {
      return JumpPoseSample(
        timestamp: Duration(milliseconds: ms),
        centerY: 0.55,
        confidence: 0.95,
        bodySpan: 0.55,
        visibleLandmarkCount: 12,
        bodyCenterX: 0.5,
        bodyWidth: 0.30,
        leftFootY: footY,
        rightFootY: footY,
        headY: hipY - 0.23,
        hipY: hipY,
        kneeY: hipY + 0.20,
        handsVisible: true,
      );
    }

    for (var index = 0; index < 8; index++) {
      counter.update(sample(footY: 0.82, hipY: 0.43));
      ms += 80;
    }
    // Absolute foot clearance is below the normal threshold, but the feet
    // rise slightly more than the hips and remain synchronized.
    for (var index = 0; index < 2; index++) {
      counter.update(sample(footY: 0.814, hipY: 0.429));
      ms += 80;
    }
    for (var index = 0; index < 2; index++) {
      counter.update(sample(footY: 0.82, hipY: 0.43));
      ms += 80;
    }

    expect(counter.state.totalJumps, 1);
  });

  test('preserves an in-flight foot jump through a short camera guard', () {
    final counter = JumpCounter(requireFullBodyForCounting: true);
    var ms = 0;

    JumpPoseSample sample(double footY) {
      return JumpPoseSample(
        timestamp: Duration(milliseconds: ms),
        centerY: 0.55,
        confidence: 0.95,
        bodySpan: 0.55,
        visibleLandmarkCount: 12,
        bodyCenterX: 0.5,
        bodyWidth: 0.30,
        leftFootY: footY,
        rightFootY: footY,
        handsVisible: true,
      );
    }

    for (var index = 0; index < 8; index++) {
      counter.update(sample(0.82));
      ms += 80;
    }
    for (var index = 0; index < 2; index++) {
      counter.update(sample(0.70));
      ms += 80;
    }

    counter.setExternalCameraMotion(guarded: true, shouldWarn: false);
    counter.update(sample(0.82));
    ms += 80;
    counter.setExternalCameraMotion(guarded: false, shouldWarn: false);
    counter.update(sample(0.82));
    ms += 80;
    counter.update(sample(0.82));

    expect(counter.state.totalJumps, 1);
  });

  test('does not count walking when one foot stays on the ground', () {
    final counter = JumpCounter();
    var ms = 0;

    for (var index = 0; index < 8; index++) {
      counter.update(
        JumpPoseSample(
          timestamp: Duration(milliseconds: ms),
          centerY: 0.55,
          confidence: 0.92,
          bodySpan: 0.55,
          leftFootY: 0.82,
          rightFootY: 0.82,
        ),
      );
      ms += 80;
    }

    for (var index = 0; index < 24; index++) {
      final leftFootY = index.isEven ? 0.70 : 0.82;
      counter.update(
        JumpPoseSample(
          timestamp: Duration(milliseconds: ms),
          centerY: index.isEven ? 0.50 : 0.55,
          confidence: 0.92,
          bodySpan: 0.55,
          leftFootY: leftFootY,
          rightFootY: 0.82,
        ),
      );
      ms += 80;
    }

    expect(counter.state.totalJumps, 0);
  });

  test('suppresses repeated alternating walking steps after confirmation', () {
    final counter = JumpCounter();
    var ms = 0;

    for (var index = 0; index < 8; index++) {
      counter.update(
        JumpPoseSample(
          timestamp: Duration(milliseconds: ms),
          centerY: 0.55,
          confidence: 0.92,
          bodySpan: 0.55,
          leftFootY: 0.82,
          rightFootY: 0.82,
        ),
      );
      ms += 80;
    }

    for (var index = 0; index < 32; index++) {
      final leftOnGround = index.isEven;
      counter.update(
        JumpPoseSample(
          timestamp: Duration(milliseconds: ms),
          centerY: index.isEven ? 0.50 : 0.55,
          confidence: 0.92,
          bodySpan: 0.55,
          leftFootY: leftOnGround ? 0.82 : 0.70,
          rightFootY: leftOnGround ? 0.70 : 0.82,
        ),
      );
      ms += 80;
    }

    expect(counter.state.totalJumps, 0);
  });

  test(
    'keeps walking suppression through a transient double-foot detection',
    () {
      final counter = JumpCounter();
      var ms = 0;

      for (var index = 0; index < 8; index++) {
        counter.update(
          JumpPoseSample(
            timestamp: Duration(milliseconds: ms),
            centerY: 0.55,
            confidence: 0.92,
            bodySpan: 0.55,
            leftFootY: 0.82,
            rightFootY: 0.82,
          ),
        );
        ms += 80;
      }

      for (var index = 0; index < 6; index++) {
        final leftOnGround = index.isEven;
        counter.update(
          JumpPoseSample(
            timestamp: Duration(milliseconds: ms),
            centerY: 0.55,
            confidence: 0.92,
            bodySpan: 0.55,
            leftFootY: leftOnGround ? 0.82 : 0.70,
            rightFootY: leftOnGround ? 0.70 : 0.82,
          ),
        );
        ms += 80;
      }

      for (var index = 0; index < 4; index++) {
        counter.update(
          JumpPoseSample(
            timestamp: Duration(milliseconds: ms),
            centerY: index.isEven ? 0.50 : 0.45,
            confidence: 0.92,
            bodySpan: 0.55,
            leftFootY: 0.70,
            rightFootY: 0.70,
          ),
        );
        ms += 80;
      }

      expect(counter.state.activity, JumpActivity.walking);
      expect(counter.state.totalJumps, 0);
    },
  );

  test('suppresses strong alternating leg lift patterns', () {
    final counter = JumpCounter();
    var ms = 0;

    for (var index = 0; index < 8; index++) {
      counter.update(
        JumpPoseSample(
          timestamp: Duration(milliseconds: ms),
          centerY: 0.55,
          confidence: 0.92,
          bodySpan: 0.55,
          leftFootY: 0.82,
          rightFootY: 0.82,
          lowerBodyOffset: 0.0,
        ),
      );
      ms += 80;
    }

    for (var index = 0; index < 32; index++) {
      final isLeftLead = index.isEven;
      counter.update(
        JumpPoseSample(
          timestamp: Duration(milliseconds: ms),
          centerY: 0.50 + (index.isEven ? -0.01 : 0.01),
          confidence: 0.92,
          bodySpan: 0.55,
          leftFootY: isLeftLead ? 0.70 : 0.82,
          rightFootY: isLeftLead ? 0.82 : 0.70,
          lowerBodyOffset: isLeftLead ? 0.45 : -0.45,
        ),
      );
      ms += 80;
    }

    expect(counter.state.totalJumps, 0);
  });

  test('suppresses moderate alternating leg lift patterns', () {
    final counter = JumpCounter();
    var ms = 0;

    for (var index = 0; index < 8; index++) {
      counter.update(
        JumpPoseSample(
          timestamp: Duration(milliseconds: ms),
          centerY: 0.55,
          confidence: 0.92,
          bodySpan: 0.55,
          leftFootY: 0.82,
          rightFootY: 0.82,
          lowerBodyOffset: 0.0,
        ),
      );
      ms += 80;
    }

    for (var index = 0; index < 32; index++) {
      final isLeftLead = index.isEven;
      counter.update(
        JumpPoseSample(
          timestamp: Duration(milliseconds: ms),
          centerY: 0.50 + (index.isEven ? -0.01 : 0.01),
          confidence: 0.92,
          bodySpan: 0.55,
          leftFootY: isLeftLead ? 0.70 : 0.82,
          rightFootY: isLeftLead ? 0.82 : 0.70,
          lowerBodyOffset: isLeftLead ? 0.22 : -0.22,
        ),
      );
      ms += 80;
    }

    expect(counter.state.totalJumps, 0);
  });

  test('keeps counting a jump when foot tracking is unstable', () {
    final counter = JumpCounter();
    const positions = <double>[0.55, 0.52, 0.48, 0.45, 0.47, 0.52, 0.57];

    for (var index = 0; index < positions.length; index++) {
      counter.update(
        JumpPoseSample(
          timestamp: Duration(milliseconds: index * 120),
          centerY: positions[index],
          confidence: 0.92,
          bodySpan: 0.55,
          leftFootY: 0.80,
          rightFootY: 0.80,
        ),
      );
    }

    expect(counter.state.totalJumps, 1);
  });

  test('external camera shake pauses counting without changing jump rules', () {
    final counter = JumpCounter(requireFullBodyForCounting: true);
    counter.setExternalCameraShaking(true);

    for (var index = 0; index < 20; index++) {
      counter.update(
        JumpPoseSample(
          timestamp: Duration(milliseconds: index * 80),
          centerY: index.isEven ? 0.48 : 0.60,
          confidence: 0.92,
          bodySpan: 0.50,
          visibleLandmarkCount: 10,
          bodyCenterX: 0.5,
          bodyWidth: 0.20,
          leftFootY: index.isEven ? 0.70 : 0.82,
          rightFootY: index.isEven ? 0.70 : 0.82,
          headY: index.isEven ? 0.30 : 0.38,
          hipY: index.isEven ? 0.52 : 0.60,
          kneeY: index.isEven ? 0.64 : 0.72,
        ),
      );
    }

    expect(counter.state.isCameraShaking, isTrue);
    expect(counter.state.totalJumps, 0);
  });

  test(
    'silently rejects camera tilt and recalibrates before counting again',
    () {
      final counter = JumpCounter(requireFullBodyForCounting: true);
      var ms = 0;

      JumpPoseSample sample({
        required double footY,
        required double headY,
        required double hipY,
        required double kneeY,
      }) {
        return JumpPoseSample(
          timestamp: Duration(milliseconds: ms),
          centerY: (headY + hipY + kneeY + footY) / 4,
          confidence: 0.95,
          bodySpan: 0.55,
          visibleLandmarkCount: 12,
          bodyCenterX: 0.5,
          bodyWidth: 0.30,
          leftFootY: footY,
          rightFootY: footY,
          headY: headY,
          hipY: hipY,
          kneeY: kneeY,
          handsVisible: true,
        );
      }

      for (var index = 0; index < 8; index++) {
        counter.update(
          sample(footY: 0.82, headY: 0.20, hipY: 0.43, kneeY: 0.63),
        );
        ms += 80;
      }

      counter.setExternalCameraMotion(guarded: true, shouldWarn: false);
      for (final footY in <double>[0.78, 0.70, 0.74, 0.82]) {
        final offset = 0.82 - footY;
        counter.update(
          sample(
            footY: footY,
            headY: 0.20 - offset,
            hipY: 0.43 - offset,
            kneeY: 0.63 - offset,
          ),
        );
        ms += 80;
      }

      expect(counter.state.totalJumps, 0);
      expect(counter.state.isCameraMotionGuarded, isTrue);
      expect(counter.state.isCameraShaking, isFalse);

      counter.setExternalCameraMotion(guarded: false, shouldWarn: false);
      for (var index = 0; index < 8; index++) {
        counter.update(
          sample(footY: 0.82, headY: 0.20, hipY: 0.43, kneeY: 0.63),
        );
        ms += 80;
      }
      for (var index = 0; index < 3; index++) {
        counter.update(
          sample(footY: 0.70, headY: 0.16, hipY: 0.39, kneeY: 0.57),
        );
        ms += 80;
      }
      for (var index = 0; index < 3; index++) {
        counter.update(
          sample(footY: 0.82, headY: 0.20, hipY: 0.43, kneeY: 0.63),
        );
        ms += 80;
      }

      expect(counter.state.totalJumps, 1);
    },
  );

  test('ignores camera jitter and low confidence frames', () {
    final counter = JumpCounter();
    final positions = <double>[
      0.50,
      0.505,
      0.496,
      0.502,
      0.498,
      0.501,
      0.497,
      0.503,
    ];

    for (var i = 0; i < positions.length; i++) {
      counter.update(
        JumpPoseSample(
          timestamp: Duration(milliseconds: i * 100),
          centerY: positions[i],
          confidence: i.isEven ? 0.95 : 0.2,
        ),
      );
    }

    expect(counter.state.totalJumps, 0);
    expect(counter.state.currentBpm, 0);
  });

  test('marks an interruption after a long pause between jumps', () {
    final counter = JumpCounter();
    final frames = <({int ms, double y})>[
      (ms: 0, y: 0.62),
      (ms: 120, y: 0.54),
      (ms: 240, y: 0.43),
      (ms: 360, y: 0.38),
      (ms: 480, y: 0.47),
      (ms: 600, y: 0.58),
      (ms: 720, y: 0.64),
      (ms: 3200, y: 0.62),
      (ms: 3320, y: 0.53),
      (ms: 3440, y: 0.42),
      (ms: 3560, y: 0.37),
      (ms: 3680, y: 0.46),
      (ms: 3800, y: 0.57),
      (ms: 3920, y: 0.63),
    ];

    for (final frame in frames) {
      counter.update(
        JumpPoseSample(
          timestamp: Duration(milliseconds: frame.ms),
          centerY: frame.y,
          confidence: 0.9,
        ),
      );
    }

    expect(counter.state.totalJumps, 2);
    expect(counter.state.interruptions, 1);
    expect(counter.state.longestStreak, 1);
    expect(counter.state.currentStreak, 1);
  });

  test('exposes body motion, thresholds, phase, and decision diagnostics', () {
    final counter = JumpCounter(requireFullBodyForCounting: true);
    final sample = JumpPoseSample(
      timestamp: const Duration(milliseconds: 120),
      centerY: 0.52,
      confidence: 0.95,
      bodySpan: 0.55,
      visibleLandmarkCount: 12,
      leftFootY: 0.82,
      rightFootY: 0.82,
      leftKneeY: 0.63,
      rightKneeY: 0.63,
      leftAnkleY: 0.75,
      rightAnkleY: 0.75,
      headY: 0.20,
      hipY: 0.43,
      kneeY: 0.63,
      bodyCenterX: 0.5,
      bodyWidth: 0.3,
    );

    counter.update(sample);
    final diagnostics = counter.diagnosticsFor(sample);

    expect(diagnostics, contains('motionDelta='));
    expect(diagnostics, contains('ground='));
    expect(diagnostics, contains('clearance='));
    expect(diagnostics, contains('phase='));
    expect(diagnostics, contains('candidate='));
    expect(diagnostics, contains('decision='));
    expect(counter.lastDecision, isNotEmpty);
  });

  test('uses multi-part motion to validate a production jump candidate', () {
    JumpPoseSample sample(
      int ms, {
      required double footY,
      required double headY,
      required double shoulderY,
      required double hipY,
      required double kneeY,
    }) {
      return JumpPoseSample(
        timestamp: Duration(milliseconds: ms),
        centerY: (headY + shoulderY + hipY + kneeY + footY) / 5,
        confidence: 0.95,
        bodySpan: 0.55,
        visibleLandmarkCount: 12,
        leftFootY: footY,
        rightFootY: footY,
        headY: headY,
        shoulderY: shoulderY,
        hipY: hipY,
        kneeY: kneeY,
        handsVisible: true,
      );
    }

    final feetOnly = JumpCounter(requireFullBodyForCounting: true);
    for (var index = 0; index < 8; index++) {
      feetOnly.update(
        sample(
          index * 80,
          footY: 0.82,
          headY: 0.20,
          shoulderY: 0.31,
          hipY: 0.43,
          kneeY: 0.63,
        ),
      );
    }
    for (var index = 0; index < 3; index++) {
      feetOnly.update(
        sample(
          (8 + index) * 80,
          footY: 0.70,
          headY: 0.20,
          shoulderY: 0.31,
          hipY: 0.43,
          kneeY: 0.63,
        ),
      );
    }
    for (var index = 0; index < 3; index++) {
      feetOnly.update(
        sample(
          (11 + index) * 80,
          footY: 0.82,
          headY: 0.20,
          shoulderY: 0.31,
          hipY: 0.43,
          kneeY: 0.63,
        ),
      );
    }
    expect(feetOnly.state.totalJumps, 0);

    final wholeBody = JumpCounter(requireFullBodyForCounting: true);
    for (var index = 0; index < 8; index++) {
      wholeBody.update(
        sample(
          index * 80,
          footY: 0.82,
          headY: 0.20,
          shoulderY: 0.31,
          hipY: 0.43,
          kneeY: 0.63,
        ),
      );
    }
    for (var index = 0; index < 3; index++) {
      wholeBody.update(
        sample(
          (8 + index) * 80,
          footY: 0.70,
          headY: 0.16,
          shoulderY: 0.27,
          hipY: 0.39,
          kneeY: 0.57,
        ),
      );
    }
    for (var index = 0; index < 3; index++) {
      wholeBody.update(
        sample(
          (11 + index) * 80,
          footY: 0.82,
          headY: 0.20,
          shoulderY: 0.31,
          hipY: 0.43,
          kneeY: 0.63,
        ),
      );
    }

    expect(wholeBody.state.totalJumps, 1);
    expect(wholeBody.multiPartJumpMotionSeen, isTrue);
    expect(wholeBody.motionGroupCount, 5);
  });
}
