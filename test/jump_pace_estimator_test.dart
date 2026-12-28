import 'package:flutter_test/flutter_test.dart';
import 'package:jumping_rhythm/jump_pace_estimator.dart';

void main() {
  test('uses recent cadence and resists one very short interval', () {
    final pace = JumpPaceEstimator();
    expect(pace.record(Duration.zero), 0);
    expect(pace.record(const Duration(milliseconds: 400)), 0);
    expect(pace.record(const Duration(milliseconds: 800)), 0);
    expect(pace.record(const Duration(milliseconds: 1200)), 150);
    expect(pace.record(const Duration(milliseconds: 1260)), 150);
    expect(pace.record(const Duration(milliseconds: 1660)), 150);
  });

  test('clears stale cadence after a long pause or reset', () {
    final pace = JumpPaceEstimator();
    for (final ms in [0, 400, 800, 1200]) {
      pace.record(Duration(milliseconds: ms));
    }
    expect(pace.record(const Duration(milliseconds: 4000)), 0);
    expect(pace.record(const Duration(milliseconds: 4400)), 0);
    pace.reset();
    expect(pace.record(const Duration(milliseconds: 5000)), 0);
  });

  test('adapts to a sustained change of pace', () {
    final pace = JumpPaceEstimator();
    for (final ms in [0, 400, 800, 1200, 1400, 1600, 1800, 2000]) {
      pace.record(Duration(milliseconds: ms));
    }
    expect(pace.record(const Duration(milliseconds: 2200)), 300);
  });
}
