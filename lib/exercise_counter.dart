import 'jump_counter.dart';

enum ExerciseMotion { jumpingJack, highKnees, kickback }

/// Counts non-rope exercises separately so rope detection stays unchanged.
class ExerciseCounter {
  ExerciseCounter(this.motion);

  final ExerciseMotion motion;
  JumpCounterState state = const JumpCounterState.initial();
  bool _countingEnabled = true;
  bool _jackOpen = false;
  int _lastRaisedSide = 0;
  bool _waitingForNeutral = true;
  Duration? _lastCountAt;
  bool _cameraGuarded = false;

  void reset() {
    state = const JumpCounterState.initial();
    _jackOpen = false;
    _lastRaisedSide = 0;
    _waitingForNeutral = true;
    _lastCountAt = null;
  }

  void setCountingEnabled(bool enabled) => _countingEnabled = enabled;

  void invalidatePose() {
    state = state.copyWith(isPoseReliable: false, isFullBodyVisible: false);
  }

  void setExternalCameraMotion({
    required bool guarded,
    required bool shouldWarn,
  }) {
    _cameraGuarded = guarded;
    state = state.copyWith(
      isCameraMotionGuarded: guarded,
      isCameraShaking: shouldWarn,
      activity: guarded ? JumpActivity.cameraShake : JumpActivity.unknown,
      activityConfidence: guarded ? 1.0 : 0.0,
    );
  }

  JumpCounterState update(JumpPoseSample sample) {
    final reliable =
        sample.confidence >= 0.45 &&
        sample.bodySpan >= 0.22 &&
        sample.visibleLandmarkCount >= 6;
    final fullBody =
        reliable &&
        (sample.torsoVisible ?? false) &&
        (sample.kneesVisible ?? false) &&
        (sample.feetVisible ?? false);
    state = state.copyWith(
      isPoseReliable: reliable,
      isFullBodyVisible: fullBody,
      activity: reliable ? JumpActivity.jumpRope : JumpActivity.unknown,
      activityConfidence: reliable ? sample.confidence : 0,
    );
    if (!reliable || !_countingEnabled || _cameraGuarded) return state;
    final counted = switch (motion) {
      ExerciseMotion.jumpingJack => _updateJumpingJack(sample),
      ExerciseMotion.highKnees => _updateAlternatingLeg(
        sample,
        kickback: false,
      ),
      ExerciseMotion.kickback => _updateAlternatingLeg(sample, kickback: true),
    };
    if (counted) _accept(sample.timestamp);
    return state;
  }

  bool _updateJumpingJack(JumpPoseSample sample) {
    final la = sample.leftAnkleX;
    final ra = sample.rightAnkleX;
    final ls = sample.leftShoulderX;
    final rs = sample.rightShoulderX;
    if (la == null || ra == null || ls == null || rs == null) return false;
    final shoulderWidth = (rs - ls).abs();
    if (shoulderWidth < 0.03) return false;
    final ratio = (ra - la).abs() / shoulderWidth;
    if (ratio >= 1.55) {
      _jackOpen = true;
    } else if (_jackOpen && ratio <= 1.15) {
      _jackOpen = false;
      return _canCount(sample.timestamp);
    }
    return false;
  }

  bool _updateAlternatingLeg(JumpPoseSample sample, {required bool kickback}) {
    final hip = sample.hipY;
    final lk = sample.leftKneeY;
    final rk = sample.rightKneeY;
    final la = sample.leftAnkleY;
    final ra = sample.rightAnkleY;
    if (hip == null || lk == null || rk == null || la == null || ra == null) {
      return false;
    }
    int side;
    bool neutral;
    if (kickback) {
      final leftRaised = lk - la > sample.bodySpan * 0.10;
      final rightRaised = rk - ra > sample.bodySpan * 0.10;
      side = leftRaised == rightRaised ? 0 : (leftRaised ? -1 : 1);
      neutral = !leftRaised && !rightRaised;
    } else {
      final threshold = sample.bodySpan * 0.08;
      final leftRaised = lk <= hip + threshold;
      final rightRaised = rk <= hip + threshold;
      side = leftRaised == rightRaised ? 0 : (leftRaised ? -1 : 1);
      neutral = lk > hip + threshold * 1.8 && rk > hip + threshold * 1.8;
    }
    if (neutral) {
      _waitingForNeutral = false;
      return false;
    }
    if (side == 0 || _waitingForNeutral || side == _lastRaisedSide) {
      return false;
    }
    _lastRaisedSide = side;
    _waitingForNeutral = true;
    return _canCount(sample.timestamp);
  }

  bool _canCount(Duration timestamp) =>
      _lastCountAt == null ||
      timestamp - _lastCountAt! >= const Duration(milliseconds: 220);

  void _accept(Duration timestamp) {
    final previous = state.lastJumpAt;
    _lastCountAt = timestamp;
    final total = state.totalJumps + 1;
    final interval = previous == null ? null : timestamp - previous;
    state = state.copyWith(
      totalJumps: total,
      currentStreak: state.currentStreak + 1,
      longestStreak: total > state.longestStreak ? total : state.longestStreak,
      currentBpm: interval == null || interval.inMilliseconds == 0
          ? state.currentBpm
          : (60000 / interval.inMilliseconds).round(),
      lastJumpAt: timestamp,
    );
  }
}
