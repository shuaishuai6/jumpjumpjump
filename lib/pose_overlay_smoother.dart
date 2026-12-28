import 'dart:math' as math;
import 'dart:ui';

import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';

/// A filtered snapshot used only to render the live pose overlay.
class SmoothedPoseOverlay {
  SmoothedPoseOverlay({
    required Map<PoseLandmarkType, Offset> landmarks,
    required Map<PoseLandmarkType, double> opacities,
  }) : landmarks = Map<PoseLandmarkType, Offset>.unmodifiable(landmarks),
       opacities = Map<PoseLandmarkType, double>.unmodifiable(opacities);

  final Map<PoseLandmarkType, Offset> landmarks;
  final Map<PoseLandmarkType, double> opacities;
}

/// Smooths camera landmarks for display. This class is deliberately separate
/// from the pose samples used by repetition counters.
class PoseOverlaySmoother {
  PoseOverlaySmoother({
    this.minCutoff = 1.0,
    this.beta = 0.005,
    this.derivativeCutoff = 1.0,
    this.missingHold = const Duration(milliseconds: 45),
    this.missingFade = const Duration(milliseconds: 100),
    this.resetAfterGap = const Duration(milliseconds: 400),
  });

  final double minCutoff;
  final double beta;
  final double derivativeCutoff;
  final Duration missingHold;
  final Duration missingFade;
  final Duration resetAfterGap;

  final Map<PoseLandmarkType, _LandmarkFilterState> _states = {};
  Duration? _lastFrameTimestamp;

  SmoothedPoseOverlay? update({
    required Map<PoseLandmarkType, Offset> landmarks,
    required Duration timestamp,
  }) {
    final previousTimestamp = _lastFrameTimestamp;
    if (previousTimestamp != null && timestamp <= previousTimestamp) {
      return _snapshot(previousTimestamp);
    }

    if (previousTimestamp != null &&
        timestamp - previousTimestamp > resetAfterGap) {
      _states.clear();
    }
    _lastFrameTimestamp = timestamp;

    for (final entry in landmarks.entries) {
      final point = entry.value;
      if (!point.dx.isFinite || !point.dy.isFinite) continue;

      final previous = _states[entry.key];
      if (previous == null ||
          timestamp - previous.lastObservedAt > resetAfterGap) {
        _states[entry.key] = _LandmarkFilterState.initial(point, timestamp);
        continue;
      }

      final dt = (timestamp - previous.lastUpdateAt).inMicroseconds / 1e6;
      if (dt <= 0) continue;

      final rawVelocity = Offset(
        (point.dx - previous.lastRaw.dx) / dt,
        (point.dy - previous.lastRaw.dy) / dt,
      );
      final derivativeAlpha = _alpha(derivativeCutoff, dt);
      final filteredVelocity = Offset(
        _lerp(previous.filteredVelocity.dx, rawVelocity.dx, derivativeAlpha),
        _lerp(previous.filteredVelocity.dy, rawVelocity.dy, derivativeAlpha),
      );
      // Coordinates are normalized to 0–1. Scaling velocity by 1000 keeps
      // the adaptive response comparable across camera resolutions.
      final speed =
          1000 *
          math.sqrt(
            filteredVelocity.dx * filteredVelocity.dx +
                filteredVelocity.dy * filteredVelocity.dy,
          );
      final cutoff = minCutoff + beta * speed;
      final positionAlpha = _alpha(cutoff, dt);
      final filtered = Offset(
        _lerp(previous.filtered.dx, point.dx, positionAlpha),
        _lerp(previous.filtered.dy, point.dy, positionAlpha),
      );
      _states[entry.key] = _LandmarkFilterState(
        lastRaw: point,
        filtered: filtered,
        filteredVelocity: filteredVelocity,
        lastUpdateAt: timestamp,
        lastObservedAt: timestamp,
      );
    }

    _states.removeWhere(
      (_, state) => timestamp - state.lastObservedAt > missingLifetime,
    );
    return _snapshot(timestamp);
  }

  Duration get missingLifetime => missingHold + missingFade;

  SmoothedPoseOverlay? _snapshot(Duration timestamp) {
    if (_states.isEmpty) return null;

    final landmarks = <PoseLandmarkType, Offset>{};
    final opacities = <PoseLandmarkType, double>{};
    for (final entry in _states.entries) {
      final missingFor = timestamp - entry.value.lastObservedAt;
      if (missingFor > missingLifetime) continue;
      final opacity = missingFor <= missingHold
          ? 1.0
          : 1 -
                (missingFor - missingHold).inMicroseconds /
                    missingFade.inMicroseconds;
      landmarks[entry.key] = entry.value.filtered;
      opacities[entry.key] = opacity.clamp(0.0, 1.0).toDouble();
    }
    if (landmarks.length < 3) return null;
    return SmoothedPoseOverlay(landmarks: landmarks, opacities: opacities);
  }

  double _alpha(double cutoff, double dt) {
    final safeCutoff = math.max(cutoff, 0.0001);
    final tau = 1 / (2 * math.pi * safeCutoff);
    return 1 / (1 + tau / dt);
  }

  double _lerp(double from, double to, double amount) =>
      from + (to - from) * amount;

  void reset() {
    _states.clear();
    _lastFrameTimestamp = null;
  }
}

class _LandmarkFilterState {
  const _LandmarkFilterState({
    required this.lastRaw,
    required this.filtered,
    required this.filteredVelocity,
    required this.lastUpdateAt,
    required this.lastObservedAt,
  });

  factory _LandmarkFilterState.initial(Offset point, Duration timestamp) =>
      _LandmarkFilterState(
        lastRaw: point,
        filtered: point,
        filteredVelocity: Offset.zero,
        lastUpdateAt: timestamp,
        lastObservedAt: timestamp,
      );

  final Offset lastRaw;
  final Offset filtered;
  final Offset filteredVelocity;
  final Duration lastUpdateAt;
  final Duration lastObservedAt;
}
