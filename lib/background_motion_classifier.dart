import 'dart:math' as math;

/// Compares the motion of the scene and the person before jump detection.
/// No thresholds or decisions in either jump detector are changed.
class BackgroundMotionClassifier {
  final List<(int, double, double, bool, double?, double?)> _samples = [];

  String diagnostic = 'warming_up';

  void reset() {
    _samples.clear();

    diagnostic = 'warming_up';
  }

  bool update({
    required Duration timestamp,
    required double backgroundY,
    required bool backgroundMatched,
    required double hipY,
    double? leftFootY,
    double? rightFootY,
  }) {
    final now = timestamp.inMilliseconds;
    if (_samples.isNotEmpty &&
        (now <= _samples.last.$1 || now - _samples.last.$1 > 250)) {
      reset();
    }
    _samples.add((
      now,
      backgroundY,
      hipY,
      backgroundMatched,
      leftFootY,
      rightFootY,
    ));
    _samples.removeWhere((sample) => now - sample.$1 > 450);

    if (_samples.length < 5 ||
        _samples.where((sample) => sample.$4).length < 3) {
      diagnostic = 'insufficient samples=${_samples.length}';
      return false;
    }
    final meanBackground =
        _samples.map((sample) => sample.$2).reduce((a, b) => a + b) /
        _samples.length;
    final meanHip =
        _samples.map((sample) => sample.$3).reduce((a, b) => a + b) /
        _samples.length;
    var bgVariance = 0.0;
    var hipVariance = 0.0;
    var covariance = 0.0;
    for (final sample in _samples) {
      final bg = sample.$2 - meanBackground;
      final hip = sample.$3 - meanHip;
      bgVariance += bg * bg;
      hipVariance += hip * hip;
      covariance += bg * hip;
    }
    final bgStd = math.sqrt(bgVariance / _samples.length);
    final hipStd = math.sqrt(hipVariance / _samples.length);
    final denominator = math.sqrt(bgVariance * hipVariance);
    final correlation = denominator > 0 ? covariance / denominator : 0.0;
    // A camera translation moves both feet with the pelvis. Measure
    // relative travel separately so alternating steps cannot cancel out.
    double relativeRange(bool left) {
      var low = double.infinity;
      var high = double.negativeInfinity;
      for (final point in _samples) {
        final foot = left ? point.$5 : point.$6;
        if (foot == null) return double.infinity;
        final offset = foot - point.$3;
        low = math.min(low, offset);
        high = math.max(high, offset);
      }
      return high - low;
    }

    final travel = math.max(relativeRange(true), relativeRange(false));
    final guarded =
        (travel < .004 || hipStd > .0055) &&
        bgStd >= .0025 &&
        hipStd >= .004 &&
        correlation >= .65 &&
        hipStd < bgStd * 3.0 &&
        hipStd > bgStd * .4 &&
        travel <= math.min(.025, math.max(.016, hipStd * 1.8));
    diagnostic =
        'guard=$guarded correlation=${correlation.toStringAsFixed(2)} '
        'bg=$bgStd hip=$hipStd relative=$travel';
    return guarded;
  }
}
