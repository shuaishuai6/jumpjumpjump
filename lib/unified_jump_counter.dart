import 'dart:math' as math;

import 'jump_counter.dart';
import 'jump_pace_estimator.dart';
import 'visual_hop_tracker.dart';

/// A single counter for alternating steps and synchronized two-foot hops.
///
/// The movement detectors only propose events. Confirmation and counting
/// are shared so a frame cannot be counted by two detectors.
class UnifiedJumpCounter {
  JumpCounterState state = const JumpCounterState.initial();
  final JumpPaceEstimator _pace = JumpPaceEstimator();
  final List<_PosePoint> _history = [];
  final _RhythmTrack _alternating = _RhythmTrack();
  final _RhythmTrack _bilateral = _RhythmTrack();
  final _BilateralDetector _bilateralDetector = _BilateralDetector();
  Duration? _lastFrame;
  Duration? _lastAccepted;
  _JumpCandidate? _lastAcceptedCandidate;
  int _footSide = 0;
  bool _enabled = true;
  bool _guarded = false;
  bool _warning = false;
  bool _suppressEvents = false;
  Duration? _visualStillSince;
  Duration? _visualStillLast;
  String _visualStillnessDecision = 'clear';
  String _mode = 'waiting';
  String _reason = 'reset';
  String _candidateDetails = '-';
  String _acceptedBatch = '-';
  String _alternatingQualityDetails = '-';
  String _bilateralQualityDetails = '-';
  int _sequence = 0;

  int get sequence => _sequence;
  int get bilateralRevision => _bilateralDetector.revision;
  String get visualStillnessDecision => _visualStillnessDecision;
  String get diagnostics =>
      'seq=$_sequence mode=$_mode reason=$_reason '
      'alternating=(confirmed:${_alternating.confirmed},last:${_alternating.last?.inMilliseconds ?? -1}) '
      'bilateral=(confirmed:${_bilateral.confirmed},last:${_bilateral.last?.inMilliseconds ?? -1},interval:${_bilateral.rhythmInterval?.inMilliseconds ?? -1},${_bilateralDetector.diagnostics}) '
      'side=$_footSide candidate=$_candidateDetails altQuality=$_alternatingQualityDetails '
      'bilateralQuality=$_bilateralQualityDetails accepted=$_acceptedBatch '
      'count=${state.totalJumps}';

  void reset() {
    state = const JumpCounterState.initial();
    _pace.reset();
    _history.clear();
    _alternating.reset();
    _bilateral.reset();
    _bilateralDetector.reset();
    _lastFrame = null;
    _lastAccepted = null;
    _lastAcceptedCandidate = null;
    _footSide = 0;
    _mode = 'waiting';
    _reason = 'reset';
    _candidateDetails = '-';
    _acceptedBatch = '-';
    _alternatingQualityDetails = '-';
    _bilateralQualityDetails = '-';
    _sequence = 0;
    _visualStillSince = null;
    _visualStillLast = null;
    _visualStillnessDecision = 'clear';
  }

  void setCountingEnabled(bool enabled) {
    if (_enabled == enabled) return;
    _enabled = enabled;
    _clearMotion('counting_${enabled ? "enabled" : "disabled"}');
  }

  void setExternalCameraMotion({
    required bool guarded,
    required bool shouldWarn,
  }) {
    _guarded = guarded;
    _warning = shouldWarn;
    if (guarded) _clearMotion('camera_guard');
    state = state.copyWith(
      isCameraMotionGuarded: guarded,
      isCameraShaking: shouldWarn,
    );
  }

  void invalidatePose() {
    // Preserve the in-flight cycle over a transient missing inference. The
    // next valid timestamp applies the same bounded frame-gap check.
    _reason = 'missing_pose';
    state = state.copyWith(isPoseReliable: false, isFullBodyVisible: false);
  }

  /// Discards an ambiguous in-flight movement without changing either jump
  /// detector's rules or the count already accepted.
  void discardBackgroundMotion({String reason = 'background_camera_motion'}) {
    _clearMotion(reason);
  }

  /// Keep recent pose samples for the first real movement after stillness,
  /// while discarding candidate events formed from a visually static frame.
  void observeVisualStillness(JumpPoseSample sample) {
    _suppressEvents = true;
    try {
      update(sample);
    } finally {
      _suppressEvents = false;
    }
    _alternating.reset();
    _bilateral.reset();
    _bilateralDetector.reset();
    _footSide = 0;
    _mode = 'waiting';
    _reason = 'visual_stillness';
  }

  /// Stillness has lower priority than jump detection until it persists.
  /// Isolated visual matches must not erase an in-flight jump or its rhythm.
  JumpCounterState updateWithVisualStillness(
    JumpPoseSample sample, {
    required bool visuallyStill,
  }) {
    if (!visuallyStill) {
      _visualStillSince = null;
      _visualStillLast = null;
      _visualStillnessDecision = 'clear';
      return update(sample);
    }
    final since = _visualStillSince;
    final last = _visualStillLast;
    if (since == null ||
        last == null ||
        sample.timestamp <= last ||
        sample.timestamp - last > const Duration(milliseconds: 100)) {
      _visualStillSince = sample.timestamp;
    }
    _visualStillLast = sample.timestamp;
    final elapsed = sample.timestamp - _visualStillSince!;
    if (elapsed < const Duration(milliseconds: 80)) {
      _visualStillnessDecision = 'pending';
      return update(sample);
    }
    _visualStillnessDecision = 'suppressing';
    observeVisualStillness(sample);
    return state;
  }

  void _clearMotion(String reason) {
    _history.clear();
    _alternating.reset();
    _bilateral.reset();
    _bilateralDetector.reset();
    _lastFrame = null;
    _footSide = 0;
    _mode = 'waiting';
    _reason = reason;
    _visualStillSince = null;
    _visualStillLast = null;
    _visualStillnessDecision = 'clear';
  }

  JumpCounterState update(JumpPoseSample sample) {
    final left = sample.leftFootY;
    final right = sample.rightFootY;
    final hip = sample.hipY;
    final reliable =
        sample.confidence >= 0.45 &&
        sample.visibleLandmarkCount >= 8 &&
        sample.bodySpan >= 0.12 &&
        sample.bodySpan <= 1.0 &&
        sample.bodyWidth >= 0.04 &&
        sample.bodyWidth <= 0.98 &&
        sample.handsVisible &&
        sample.headVisible != false &&
        sample.kneesVisible != false &&
        sample.feetVisible != false &&
        sample.upperBodyVisible != false &&
        sample.torsoVisible != false &&
        sample.lowerBodyVisible != false &&
        left != null &&
        right != null &&
        hip != null;
    if (!reliable) {
      invalidatePose();
      return state;
    }
    state = state.copyWith(
      isPoseReliable: true,
      isFullBodyVisible: true,
      isCameraMotionGuarded: _guarded,
      isCameraShaking: _warning,
    );
    if (!_enabled || _guarded) {
      _clearMotion(!_enabled ? 'counting_disabled' : 'camera_guard');
      return state;
    }
    final ts = sample.timestamp;
    if (_lastAccepted != null &&
        ts - _lastAccepted! > const Duration(milliseconds: 2200) &&
        state.currentStreak > 0) {
      _lastAccepted = null;
      _pace.reset();
      state = state.copyWith(
        currentStreak: 0,
        currentBpm: 0,
        interruptions: state.interruptions + 1,
      );
    }
    final previous = _lastFrame;
    if (previous != null &&
        (ts <= previous || ts - previous > const Duration(milliseconds: 350))) {
      _clearMotion('frame_gap');
    }
    _lastFrame = ts;
    _history.add(
      _PosePoint(ts, left, right, hip, sample.bodyCenterX, sample.bodySpan),
    );
    _history.removeWhere((p) => ts - p.at > const Duration(milliseconds: 1200));
    if (_alternating.last != null &&
        ts - _alternating.last! > const Duration(milliseconds: 900)) {
      _alternating.reset();
      _footSide = 0;
    }
    if (_bilateral.last != null &&
        ts - _bilateral.last! > const Duration(milliseconds: 2400)) {
      _bilateral.reset();
    }

    final span = sample.bodySpan;
    final threshold = math.max(0.012, span * 0.03);
    final diff = left - right;
    final side = diff >= threshold
        ? 1
        : diff <= -threshold
        ? -1
        : 0;
    final alternatingCandidate =
        side != 0 && _footSide != 0 && side != _footSide
        ? _JumpCandidate('alternating', previous ?? ts, ts)
        : null;
    if (side != 0) _footSide = side;
    final localReversal = _localHop(ts);
    if (localReversal != null) {
      _bilateralDetector.reset();
      _submit(localReversal);
      return state;
    }
    final bilateral = _bilateralDetector.update(
      sample,
      _history,
      _mode == 'bilateral',
      _bilateral.rhythmInterval,
    );
    // Only arbitrate a live collision, not a late report of an older landing.
    // Do not consume a fresh side change when that candidate is ineligible.
    if (bilateral != null &&
        alternatingCandidate != null &&
        _overlapsAlternating(bilateral, through: ts)) {
      _submit(alternatingCandidate);
    } else if (bilateral != null) {
      _submit(bilateral);
    } else if (alternatingCandidate != null) {
      _submit(alternatingCandidate);
    }
    return state;
  }

  ({double x, double feet, double span})? get alternatingRegion {
    if (!_enabled ||
        _guarded ||
        _warning ||
        _mode != 'alternating' ||
        !_alternating.confirmed ||
        _alternating.rhythmInterval == null ||
        _visualStillnessDecision != 'clear' ||
        _history.isEmpty ||
        !state.isPoseReliable) {
      return null;
    }
    final p = _history.last;
    return (x: p.x, feet: math.max(p.left, p.right), span: p.span);
  }

  bool get wantsVisualHops =>
      _enabled &&
      !_guarded &&
      !_warning &&
      _mode == 'bilateral' &&
      _bilateral.rhythmInterval != null &&
      _history.length <= 18;

  // Called only after normal detection, never in place of a pose event.
  bool tryVisualHop(JumpPoseSample sample, VisualHopTracker tracker) {
    final now = sample.timestamp;
    final last = _bilateral.last;
    if (!wantsVisualHops ||
        last == null ||
        !state.isPoseReliable ||
        _lastFrame != now ||
        _visualStillnessDecision != 'clear' ||
        _history.length < 3 ||
        _history.length > 15 ||
        now - last < const Duration(milliseconds: 300) ||
        now - last > const Duration(milliseconds: 950)) {
      return false;
    }
    final end = _history.last;
    final points = _history
        .where(
          (p) =>
              p.at >= last && now - p.at <= const Duration(milliseconds: 430),
        )
        .toList();
    if (points.length < 3 ||
        points.any(
          (p) =>
              (p.left - p.right).abs() >= math.max(.012, p.span * .03) ||
              (p.x - end.x).abs() > .025,
        )) {
      return false;
    }
    final top = points.skip(1).reduce((a, b) => a.hip < b.hip ? a : b);
    if (now - top.at < const Duration(milliseconds: 30) ||
        end.hip - top.hip < end.span * .018) {
      return false;
    }
    final start = points
        .where((p) => p.at < top.at)
        .reduce((a, b) => a.hip > b.hip ? a : b);
    if (start.hip - top.hip < end.span * .018 ||
        (start.hip - end.hip).abs() > end.span * .045 ||
        !tracker.confirms(sample, start.at)) {
      return false;
    }
    _bilateralDetector.reset();
    _submit(_JumpCandidate('bilateral', start.at, now, localReversal: true));
    _bilateralQualityDetails = 'visual_reversal';
    return _lastAccepted == now;
  }

  double _range(Iterable<double> values) =>
      values.reduce(math.max) - values.reduce(math.min);

  void _submit(_JumpCandidate candidate) {
    if (_suppressEvents) return;
    _sequence++;
    _candidateDetails =
        '${candidate.kind}:${candidate.start.inMilliseconds}-${candidate.end.inMilliseconds}';
    _acceptedBatch = '-';
    if (candidate.kind == 'bilateral') {
      _submitBilateralCandidate(candidate);
      return;
    }
    _submitAlternatingCandidate(candidate);
  }

  void _submitAlternatingCandidate(_JumpCandidate candidate) {
    final track = _alternating;
    final previous = track.last;
    final gap = previous == null ? null : candidate.end - previous;
    if (gap != null && gap < const Duration(milliseconds: 120)) {
      _reason = 'alternating_too_close';
      return;
    }
    if (_mode != 'alternating' &&
        _bilateralDetector.hasSynchronizedLiftInFlight &&
        !_hasDominantSingleFootLift(candidate, minimumRatio: 2.5)) {
      _reason = 'alternating_suppressed_by_bilateral_cycle';
      return;
    }
    final establishedRhythm =
        track.confirmed &&
        gap != null &&
        gap <= const Duration(milliseconds: 650);
    if (gap == null || gap > const Duration(milliseconds: 650)) {
      track.reset();
    } else if (gap <= const Duration(milliseconds: 1500)) {
      track.rhythmInterval = gap;
    }
    if (!_hasReliableAlternatingEvent(
      candidate,
      establishedRhythm: establishedRhythm,
    )) {
      _reason = 'alternating_event_quality_rejected';
      return;
    }
    track.last = candidate.end;
    track.confirmed = true;
    if (_mode != 'alternating') {
      _bilateral.reset();
      _mode = 'alternating';
    }
    final accepted = _acceptCandidate(candidate);
    if (accepted) _acceptedBatch = '${candidate.end.inMilliseconds}';
    _reason = accepted ? 'alternating_counted' : 'alternating_merged';
  }

  bool _hasReliableAlternatingEvent(
    _JumpCandidate candidate, {
    required bool establishedRhythm,
  }) {
    final start = candidate.end - const Duration(milliseconds: 300);
    final cycle = _history
        .where((point) => point.at >= start && point.at <= candidate.end)
        .toList(growable: false);
    if (cycle.length < 2) {
      _alternatingQualityDetails = 'samples=${cycle.length}';
      return false;
    }

    final last = cycle.last;
    final scaleRange = _range(cycle.map((point) => point.span));
    final maximumScaleRange = math.max(0.10, last.span * 0.22);
    if (scaleRange > maximumScaleRange) {
      _alternatingQualityDetails =
          'scaleRange=${scaleRange.toStringAsFixed(4)}>${maximumScaleRange.toStringAsFixed(4)}';
      return false;
    }
    final horizontalRange = _range(cycle.map((point) => point.x));
    if (horizontalRange > 0.10) {
      _alternatingQualityDetails =
          'horizontal=${horizontalRange.toStringAsFixed(4)}';
      return false;
    }
    if (establishedRhythm) {
      _alternatingQualityDetails =
          'established=true scale=${scaleRange.toStringAsFixed(4)}';
      return true;
    }

    final leftLift =
        cycle.map((point) => point.left).reduce(math.max) - last.left;
    final rightLift =
        cycle.map((point) => point.right).reduce(math.max) - last.right;
    final dominantLift = math.max(leftLift, rightLift);
    final weakerLift = math.min(leftLift, rightLift);
    final minimumLift = math.max(0.015, last.span * 0.025);
    if (dominantLift < minimumLift) {
      _alternatingQualityDetails =
          'lift=${dominantLift.toStringAsFixed(4)} min=${minimumLift.toStringAsFixed(4)}';
      return false;
    }

    final sideSeparation = (last.left - last.right).abs();
    final minimumSeparation = math.max(0.012, last.span * 0.03);
    if (sideSeparation < minimumSeparation) {
      _alternatingQualityDetails =
          'separation=${sideSeparation.toStringAsFixed(4)}';
      return false;
    }
    final liftRatio = dominantLift / math.max(weakerLift, minimumLift * 0.25);
    if (liftRatio < 1.3) {
      _alternatingQualityDetails = 'liftRatio=${liftRatio.toStringAsFixed(2)}';
      return false;
    }

    final hipRange = _range(cycle.map((point) => point.hip));
    final minimumHipRange = math.max(0.008, last.span * 0.02);
    if (hipRange < minimumHipRange) {
      _alternatingQualityDetails =
          'hipRange=${hipRange.toStringAsFixed(4)}<${minimumHipRange.toStringAsFixed(4)}';
      return false;
    }
    _alternatingQualityDetails =
        'lift=${dominantLift.toStringAsFixed(4)} ratio=${liftRatio.toStringAsFixed(2)} '
        'hipRange=${hipRange.toStringAsFixed(4)} scale=${scaleRange.toStringAsFixed(4)}';
    return true;
  }

  bool _hasDominantSingleFootLift(
    _JumpCandidate candidate, {
    required double minimumRatio,
  }) {
    final start = candidate.end - const Duration(milliseconds: 300);
    final cycle = _history
        .where((point) => point.at >= start && point.at <= candidate.end)
        .toList(growable: false);
    if (cycle.length < 2) return false;
    final last = cycle.last;
    final leftLift =
        cycle.map((point) => point.left).reduce(math.max) - last.left;
    final rightLift =
        cycle.map((point) => point.right).reduce(math.max) - last.right;
    final dominantLift = math.max(leftLift, rightLift);
    final weakerLift = math.min(leftLift, rightLift);
    final minimumLift = math.max(0.015, last.span * 0.025);
    final minimumSeparation = math.max(0.012, last.span * 0.03);
    return dominantLift >= minimumLift &&
        (last.left - last.right).abs() >= minimumSeparation &&
        dominantLift / math.max(weakerLift, minimumLift * 0.25) >= minimumRatio;
  }

  // Small hops and sparse samples can miss the floor crossing. Require an observed
  // rise and descent, with the feet moving together relative to the hips.
  _JumpCandidate? _localHop(Duration now) {
    final last = _bilateral.last;
    final verySparse = _history.length <= 15;
    if (_mode != 'bilateral' ||
        last == null ||
        _bilateral.rhythmInterval == null ||
        now - last < Duration(milliseconds: verySparse ? 200 : 265) ||
        now - last > Duration(milliseconds: verySparse ? 1450 : 950)) {
      return null;
    }
    final dense = _history.length > 24;
    if (now - _history.first.at < const Duration(milliseconds: 900)) {
      return null;
    }
    if (!verySparse &&
        !dense &&
        _bilateral.rhythmInterval! > const Duration(milliseconds: 490) &&
        now - last > const Duration(milliseconds: 450)) {
      return null;
    }
    final points = _history
        .where(
          (p) =>
              p.at >= last &&
              now - p.at <= Duration(milliseconds: verySparse ? 485 : 405),
        )
        .toList();
    if (points.length < 3 || (!dense && points.length > 10)) return null;
    var top = points.reduce((a, b) => a.hip < b.hip ? a : b);
    if (verySparse) {
      // With only a few frames per hop, isolate the latest hip reversal.
      var apex = points.length - 1;
      while (apex > 0 && points[apex - 1].hip <= points[apex].hip) {
        apex--;
      }
      if (apex == 0 || apex == points.length - 1) return null;
      top = points[apex];
    }
    final hipThreshold = points.last.span * (verySparse ? .025 : .034);
    final end = points.last;
    if (top.at - last < const Duration(milliseconds: 85) ||
        now - top.at > Duration(milliseconds: verySparse ? 320 : 290) ||
        end.hip - top.hip < hipThreshold) {
      return null;
    }
    final start = points
        .where((p) => p.at < top.at)
        .fold(points.first, (a, b) => a.hip > b.hip ? a : b);
    if (start.hip - top.hip < hipThreshold || (start.x - end.x).abs() > .035) {
      return null;
    }
    if (dense) {
      // At intermediate frame rates require a longer separation to avoid
      // splitting the prior landing.
      if (_history.length < 30 &&
          now - last < const Duration(milliseconds: 360)) {
        return null;
      }
      // Require both sides of a local low hop, independently of the rolling floor.
      final hipTravel = math.max(start.hip, end.hip) - top.hip;
      final footTravel = math.max(
        math.max(start.left, end.left) - top.left,
        math.max(start.right, end.right) - top.right,
      );
      if (footTravel > hipTravel * .68 ||
          top.at - start.at < const Duration(milliseconds: 65) ||
          now - top.at < const Duration(milliseconds: 70) ||
          now - start.at < const Duration(milliseconds: 200) ||
          (start.hip - end.hip).abs() > end.span * .035 ||
          math.min(start.left, end.left) - top.left < end.span * .006 ||
          math.min(start.right, end.right) - top.right < end.span * .006 ||
          _range(points.map((p) => p.left - p.right)) > end.span * .035) {
        return null;
      }
    }
    final tolerance = verySparse ? end.span * .006 : 0.0;
    final left = math.max(start.left, end.left) - top.left;
    final right = math.max(start.right, end.right) - top.right;
    // A delayed landing can leave a short interval. Require a fresh rise
    // and return on both feet before accepting another event that soon.
    final bilateralTravel = math.min(
      math.min(start.left, end.left) - top.left,
      math.min(start.right, end.right) - top.right,
    );
    if (now - last < const Duration(milliseconds: 265) &&
        (start.at != last || bilateralTravel < end.span * .015)) {
      return null;
    }
    // Sparse sampling can miss the smaller ankle peak. Require both
    // ankles to reverse with the hip before relaxing peak symmetry.
    final weakPeak = math.min(left, right);
    final strongPeak = math.max(left, right);
    final clearCycle =
        verySparse &&
        bilateralTravel >= end.span * .004 &&
        weakPeak >= strongPeak * .18;
    final usualPeaks =
        weakPeak >= end.span * (verySparse ? .009 : .012) &&
        weakPeak >= strongPeak * (verySparse ? .35 : .45);
    if ((!usualPeaks && !clearCycle) ||
        bilateralTravel < -tolerance ||
        math.max(start.hip, end.hip) - top.hip - math.min(left, right) <
            end.span * .015) {
      return null;
    }
    return _JumpCandidate(
      'bilateral',
      start.at,
      now,
      leftPeak: left,
      rightPeak: right,
      localReversal: true,
    );
  }

  bool _overlapsAlternating(_JumpCandidate candidate, {Duration? through}) {
    final lastAccepted = _lastAcceptedCandidate;
    return _mode == 'alternating' &&
        _alternating.confirmed &&
        lastAccepted?.kind == 'alternating' &&
        candidate.start < lastAccepted!.end &&
        (through ?? candidate.end) - lastAccepted.end <
            const Duration(milliseconds: 220);
  }

  void _submitBilateralCandidate(_JumpCandidate candidate) {
    if (_overlapsAlternating(candidate)) {
      _reason = 'bilateral_overlapped_alternating';
      return;
    }

    final track = _bilateral;
    final previous = track.last;
    final gap = previous == null ? null : candidate.end - previous;
    if (gap != null && gap < const Duration(milliseconds: 120)) {
      _reason = 'bilateral_too_close';
      return;
    }
    if (candidate.localReversal) {
      _bilateralQualityDetails = 'local_reversal';
    } else if (!_hasReliableBilateralCycle(candidate)) {
      _reason = 'bilateral_event_quality_rejected';
      return;
    }

    if (gap == null || gap > const Duration(milliseconds: 1500)) {
      track.reset();
    } else {
      track.rhythmInterval = gap;
    }
    track.last = candidate.end;
    track.confirmed = true;
    if (_mode != 'bilateral') {
      _alternating.reset();
      _mode = 'bilateral';
    }

    final accepted = _acceptCandidate(candidate);
    if (accepted) _acceptedBatch = '${candidate.end.inMilliseconds}';
    _reason = accepted ? 'bilateral_counted' : 'bilateral_merged';
  }

  bool _hasReliableBilateralCycle(_JumpCandidate candidate) {
    // A slow inference can put the last grounded frame just outside
    // the usual window. Include that frame, never a whole earlier hop.
    var analysisStart = candidate.start - const Duration(milliseconds: 120);
    if (_mode == 'bilateral') {
      for (final point in _history.reversed) {
        if (point.at >= candidate.start) continue;
        if (point.at < analysisStart &&
            candidate.start - point.at <= const Duration(milliseconds: 180)) {
          analysisStart = point.at;
        }
        break;
      }
    }
    final cycle = _history
        .where(
          (point) => point.at >= analysisStart && point.at <= candidate.end,
        )
        .toList(growable: false);
    if (cycle.length < 2) return false;

    final leftPeak = candidate.leftPeak ?? 0;
    final rightPeak = candidate.rightPeak ?? 0;
    final smallestPeak = math.min(leftPeak, rightPeak);
    final largestPeak = math.max(leftPeak, rightPeak);
    final minimumFootLift = math.max(0.006, cycle.last.span * 0.015);
    if (largestPeak <= 0 || smallestPeak < minimumFootLift) {
      _bilateralQualityDetails =
          'peak=${smallestPeak.toStringAsFixed(4)}/${largestPeak.toStringAsFixed(4)} '
          'min=${minimumFootLift.toStringAsFixed(4)}';
      return false;
    }
    // A stale floor from the approach to the camera can look like
    // a long first jump even when neither foot actually moved.
    if (_mode == 'waiting' &&
        candidate.end - candidate.start > const Duration(milliseconds: 500)) {
      final localLift = math.min(
        _range(cycle.map((p) => p.left)),
        _range(cycle.map((p) => p.right)),
      );
      // Require actual torso travel for a prolonged first cycle. A stale
      // floor can otherwise turn standing foot jitter into a strong peak.
      if (localLift < minimumFootLift * 2.5 &&
          _range(cycle.map((p) => p.hip)) < cycle.last.span * .025) {
        _bilateralQualityDetails = 'stationary_start';
        return false;
      }
      if (localLift < minimumFootLift) {
        _bilateralQualityDetails = 'no_local_lift';
        return false;
      }
    }
    // A stale floor can exaggerate even a short first cycle after a stop.
    // Verify that both feet travelled locally before trusting strong peaks.
    if (_mode == 'waiting' &&
        smallestPeak >= math.max(.025, cycle.last.span * .06)) {
      final local = math.min(
        _range(cycle.map((p) => p.left)),
        _range(cycle.map((p) => p.right)),
      );
      if (local < smallestPeak * .5 && local < minimumFootLift * 2.5) {
        _bilateralQualityDetails = 'stale_floor';
        return false;
      }
    }
    final symmetry = smallestPeak / largestPeak;
    if (symmetry < 0.5) {
      _bilateralQualityDetails = 'symmetry=${symmetry.toStringAsFixed(2)}';
      return false;
    }

    // Clear, synchronized foot travel is sufficient event evidence even when
    // the hip landmark is noisy or partially occluded. The camera-motion
    // guard remains upstream, and weaker lifts still need torso correlation.
    final strongFootLift =
        smallestPeak >= math.max(0.025, cycle.last.span * 0.06);
    if (strongFootLift) {
      final horizontalRange = _range(cycle.map((point) => point.x));
      _bilateralQualityDetails =
          'strongFootLift=${smallestPeak.toStringAsFixed(4)} '
          'symmetry=${symmetry.toStringAsFixed(2)} '
          'horizontal=${horizontalRange.toStringAsFixed(4)}';
      return horizontalRange <= 0.10;
    }

    final hipRange = _range(cycle.map((point) => point.hip));
    final minimumHipRange = math.max(0.004, cycle.last.span * 0.02);
    if (hipRange < minimumHipRange) {
      _bilateralQualityDetails =
          'hipRange=${hipRange.toStringAsFixed(4)}<${minimumHipRange.toStringAsFixed(4)}';
      return false;
    }
    final meanFoot = cycle
        .map((point) => (point.left + point.right) / 2)
        .toList(growable: false);
    final meanFootAverage = meanFoot.reduce((a, b) => a + b) / meanFoot.length;
    final hipAverage =
        cycle.map((point) => point.hip).reduce((a, b) => a + b) / cycle.length;
    var covariance = 0.0;
    var footVariance = 0.0;
    var hipVariance = 0.0;
    for (var i = 0; i < cycle.length; i++) {
      final footOffset = meanFoot[i] - meanFootAverage;
      final hipOffset = cycle[i].hip - hipAverage;
      covariance += footOffset * hipOffset;
      footVariance += footOffset * footOffset;
      hipVariance += hipOffset * hipOffset;
    }
    final correlationDenominator = math.sqrt(footVariance * hipVariance);
    final torsoFootCorrelation = correlationDenominator <= 1e-9
        ? -1.0
        : covariance / correlationDenominator;
    if (torsoFootCorrelation < 0.35) {
      _bilateralQualityDetails =
          'torsoFootCorrelation=${torsoFootCorrelation.toStringAsFixed(2)}';
      return false;
    }
    final torsoCoupling = smallestPeak / hipRange;
    // After a break, a whole-body shift can move the feet and hips almost
    // identically. Ignore weak, highly coupled drift with lateral travel.
    if (_mode == 'waiting' &&
        state.totalJumps > 0 &&
        torsoFootCorrelation > .95 &&
        torsoCoupling > .75 &&
        symmetry > .9 &&
        hipRange < cycle.last.span * .05 &&
        _range(cycle.map((p) => p.x)) >= hipRange * .8) {
      _bilateralQualityDetails = 'idle_translation';
      return false;
    }
    // Low hops can have a large hip excursion from knee flexion. Only
    // relax the ratio during an existing run with a fresh, two-foot lift.
    final previous = _bilateral.last;
    final continuingHop =
        _mode == 'bilateral' &&
        previous != null &&
        candidate.end - previous >= const Duration(milliseconds: 240) &&
        candidate.end - previous <= const Duration(milliseconds: 1300) &&
        candidate.end - candidate.start >= const Duration(milliseconds: 150) &&
        ((smallestPeak >= minimumFootLift * 1.4 && symmetry >= 0.60) ||
            (smallestPeak >= minimumFootLift * 1.25 &&
                torsoFootCorrelation >= 0.75 &&
                hipRange >= minimumHipRange * 2)) &&
        torsoFootCorrelation >= 0.50;
    final synchronizedRecovery =
        cycle.length >= 7 &&
        symmetry >= .70 &&
        torsoFootCorrelation >= .65 &&
        hipRange >= minimumHipRange * 2 &&
        smallestPeak >= minimumFootLift * 1.2 &&
        _range(cycle.map((p) => p.left - p.right)) < cycle.last.span * .03;
    final minimumCoupling = continuingHop
        ? 0.17
        : synchronizedRecovery
        ? .28
        : 0.35;
    if (torsoCoupling < minimumCoupling) {
      _bilateralQualityDetails =
          'corr=${torsoFootCorrelation.toStringAsFixed(2)} torsoCoupling=${torsoCoupling.toStringAsFixed(2)}';
      return false;
    }
    final hipDrift = (cycle.first.hip - cycle.last.hip).abs();
    // Feet may land while the hips are still descending. Require a
    // visible reversal at the apex instead of accepting one-way bending.
    final hipTop = cycle.map((point) => point.hip).reduce(math.min);
    final hipReversed =
        continuingHop &&
        math.min(cycle.first.hip, cycle.last.hip) - hipTop >= hipRange * 0.12;
    if (hipDrift > hipRange * 0.65 && !hipReversed) {
      _bilateralQualityDetails =
          'hipDrift=${(hipDrift / hipRange).toStringAsFixed(2)}';
      return false;
    }
    final horizontalRange = _range(cycle.map((point) => point.x));
    if (horizontalRange > 0.10) {
      _bilateralQualityDetails =
          'horizontal=${horizontalRange.toStringAsFixed(4)}';
      return false;
    }
    _bilateralQualityDetails =
        'peak=${smallestPeak.toStringAsFixed(4)} symmetry=${symmetry.toStringAsFixed(2)} '
        'hipRange=${hipRange.toStringAsFixed(4)} correlation=${torsoFootCorrelation.toStringAsFixed(2)} '
        'coupling=${torsoCoupling.toStringAsFixed(2)}';
    return true;
  }

  bool _acceptCandidate(_JumpCandidate candidate) {
    final previous = _lastAcceptedCandidate;
    if (previous != null) {
      final gap = candidate.end - previous.end;
      // Reject duplicate or out-of-order detector events.
      if (gap <= Duration.zero || gap < const Duration(milliseconds: 120)) {
        return false;
      }
      if (candidate.kind != previous.kind &&
          candidate.start < previous.end &&
          gap < const Duration(milliseconds: 220)) {
        return false;
      }
    }
    _lastAcceptedCandidate = candidate;
    _accept(candidate.end);
    return true;
  }

  void _accept(Duration ts) {
    final previous = _lastAccepted;
    final interrupted =
        previous != null && ts - previous > const Duration(milliseconds: 2200);
    final streak = interrupted ? 1 : state.currentStreak + 1;
    _lastAccepted = ts;
    state = state.copyWith(
      totalJumps: state.totalJumps + 1,
      currentStreak: streak,
      longestStreak: math.max(state.longestStreak, streak),
      interruptions: state.interruptions + (interrupted ? 1 : 0),
      currentBpm: _pace.record(ts),
      lastJumpAt: ts,
      activity: JumpActivity.jumpRope,
      activityConfidence: 0.8,
    );
  }
}

class _JumpCandidate {
  const _JumpCandidate(
    this.kind,
    this.start,
    this.end, {
    this.localReversal = false,
    this.leftPeak,
    this.rightPeak,
  });
  final String kind;
  final Duration start;
  final Duration end;
  final bool localReversal;
  final double? leftPeak;
  final double? rightPeak;
}

class _RhythmTrack {
  Duration? last;
  Duration? rhythmInterval;
  bool confirmed = false;

  void reset() {
    last = null;
    rhythmInterval = null;
    confirmed = false;
  }
}

/// Tracks a two-foot hop independently of alternating-foot rhythm.
class _BilateralDetector {
  Duration? _started;
  Duration? _leftLiftedAt;
  Duration? _rightLiftedAt;
  double _leftPeak = 0;
  double _rightPeak = 0;
  double _lastLeftLift = 0;
  double _lastRightLift = 0;
  double _lastThreshold = 0;
  double _lastLeftReturn = 0;
  double _lastRightReturn = 0;
  double? _turnLeft;
  double? _turnRight;
  Duration? _turnAt;
  double _turnHip = 0;
  String _decision = 'waiting';
  String _lastCycle = '-';
  int revision = 0;

  bool get hasSynchronizedLiftInFlight {
    final leftAt = _leftLiftedAt;
    final rightAt = _rightLiftedAt;
    return _started != null &&
        leftAt != null &&
        rightAt != null &&
        (leftAt - rightAt).abs() <= const Duration(milliseconds: 180) &&
        math.min(_leftPeak, _rightPeak) >= _lastThreshold * 1.2;
  }

  String get diagnostics =>
      'phase:$_decision,start:${_started?.inMilliseconds ?? -1},'
      'left:${_lastLeftLift.toStringAsFixed(4)},'
      'right:${_lastRightLift.toStringAsFixed(4)},'
      'threshold:${_lastThreshold.toStringAsFixed(4)},'
      'leftReturn:${_lastLeftReturn.toStringAsFixed(4)},'
      'rightReturn:${_lastRightReturn.toStringAsFixed(4)},'
      'leftPeak:${_leftPeak.toStringAsFixed(4)},'
      'rightPeak:${_rightPeak.toStringAsFixed(4)},'
      'leftAt:${_leftLiftedAt?.inMilliseconds ?? -1},'
      'rightAt:${_rightLiftedAt?.inMilliseconds ?? -1},'
      'turnAt:${_turnAt?.inMilliseconds ?? -1},lastCycle:$_lastCycle';

  void reset() {
    _started = null;
    _leftLiftedAt = null;
    _rightLiftedAt = null;
    _leftPeak = 0;
    _rightPeak = 0;
    _turnLeft = null;
    _turnRight = null;
    _turnAt = null;
    _decision = 'waiting';
    _lastCycle = '-';
  }

  _JumpCandidate? update(
    JumpPoseSample sample,
    List<_PosePoint> history,
    bool continuing,
    Duration? interval,
  ) {
    final ts = sample.timestamp;
    final leftFloor = history.map((p) => p.left).reduce(math.max);
    final rightFloor = history.map((p) => p.right).reduce(math.max);
    final left = leftFloor - sample.leftFootY!;
    final right = rightFloor - sample.rightFootY!;
    final threshold = math.max(0.006, sample.bodySpan * 0.015);
    _lastLeftLift = left;
    _lastRightLift = right;
    _lastThreshold = threshold;
    if (_started == null && (left >= threshold || right >= threshold)) {
      _started = ts;
      _decision = 'rising';
    }
    final start = _started;
    if (start == null) return null;
    if (ts - start > const Duration(milliseconds: 900)) {
      reset();
      _decision = 'cycle_timeout';
      revision++;
      return null;
    }
    _leftPeak = math.max(_leftPeak, left);
    _rightPeak = math.max(_rightPeak, right);
    if (left >= threshold) _leftLiftedAt ??= ts;
    if (right >= threshold) _rightLiftedAt ??= ts;
    final leftAt = _leftLiftedAt;
    final rightAt = _rightLiftedAt;
    // A rolling floor is only an estimate: a landing may remain slightly
    // above the previous maximum when the camera or body position shifts.
    // Scale tolerance to each foot's observed lift, with an absolute cap.
    final leftReturn = math.max(
      threshold * 0.6,
      math.min(0.025, _leftPeak * 0.20),
    );
    final rightReturn = math.max(
      threshold * 0.6,
      math.min(0.025, _rightPeak * 0.20),
    );
    _lastLeftReturn = leftReturn;
    _lastRightReturn = rightReturn;
    // The rolling floor can lag behind a person moving in depth.
    // A short hop still has a local low point in BOTH feet and the hip.
    var settled = false;
    if (continuing &&
        interval != null &&
        interval <= const Duration(milliseconds: 550) &&
        ts - start >= const Duration(milliseconds: 120) &&
        ts - start <= const Duration(milliseconds: 410)) {
      final cycle = history.where((p) => p.at >= start);
      final hipDrop = sample.hipY! - cycle.map((p) => p.hip).reduce(math.min);
      final footDrop = math.min(
        sample.leftFootY! - cycle.map((p) => p.left).reduce(math.min),
        sample.rightFootY! - cycle.map((p) => p.right).reduce(math.min),
      );
      settled =
          hipDrop >= threshold * 3.5 &&
          footDrop >= threshold * .45 &&
          hipDrop - footDrop >= threshold * 1.5;
    }
    final bothReturned = left <= leftReturn && right <= rightReturn;
    // If the observed floor has shifted, use a pronounced descent followed
    // by a fresh rise as a cycle boundary, without inventing missed jumps.
    // If the user moves toward the camera, the old floor can remain
    // below both feet. Require a local landing in feet and pelvis together.
    var localLanding = false;
    if (continuing &&
        !bothReturned &&
        _leftPeak - left >= threshold &&
        _rightPeak - right >= threshold &&
        ts - start >= const Duration(milliseconds: 120)) {
      final recent = history.where(
        (p) => p.at >= start && ts - p.at <= const Duration(milliseconds: 300),
      );
      final descent = sample.hipY! - recent.map((p) => p.hip).reduce(math.min);
      localLanding =
          descent >= threshold * 2.5 &&
          descent - math.min(_leftPeak - left, _rightPeak - right) >= threshold;
    }
    if (leftAt != null &&
        rightAt != null &&
        _leftPeak >= threshold * 1.2 &&
        _rightPeak >= threshold * 1.2 &&
        (settled ||
            localLanding ||
            (left <= _leftPeak * 0.5 && right <= _rightPeak * 0.5)) &&
        (_turnAt == null || left + right < _turnLeft! + _turnRight!)) {
      _turnLeft = left;
      _turnRight = right;
      _turnAt = ts;
      _turnHip = sample.hipY!;
    }
    final turnedUp =
        !bothReturned &&
        _turnAt != null &&
        ts > _turnAt! &&
        math.max(left - _turnLeft!, right - _turnRight!) >=
            (sample.hipY! < _turnHip - threshold * 1.25 &&
                    continuing &&
                    interval != null
                ? threshold * .45
                : math.max(0.004, threshold * 0.75)) &&
        math.min(left - _turnLeft!, right - _turnRight!) >= -0.002;
    if (!bothReturned && !turnedUp) {
      _decision = leftAt != null && rightAt != null ? 'airborne' : 'rising';
      return null;
    }
    final end = turnedUp ? _turnAt! : ts;
    final torsoRange =
        history.map((p) => p.hip).reduce(math.max) -
        history.map((p) => p.hip).reduce(math.min);
    final recent = history.where(
      (p) => ts - p.at <= const Duration(milliseconds: 500),
    );
    final scaleRange =
        recent.map((p) => p.span).reduce(math.max) -
        recent.map((p) => p.span).reduce(math.min);
    final scaleStable = scaleRange <= math.max(0.10, sample.bodySpan * 0.22);
    final simultaneous =
        leftAt != null &&
        rightAt != null &&
        (leftAt - rightAt).abs() <= const Duration(milliseconds: 180);
    final strongSynchronizedLift =
        math.min(_leftPeak, _rightPeak) >=
        math.max(0.025, sample.bodySpan * 0.06);
    final valid =
        simultaneous &&
        scaleStable &&
        (torsoRange >= 0.004 || strongSynchronizedLift) &&
        end - start >= const Duration(milliseconds: 40);
    final details =
        '${start.inMilliseconds}-${end.inMilliseconds}:'
        '${_leftPeak.toStringAsFixed(4)}/${_rightPeak.toStringAsFixed(4)}:'
        '${leftAt == null || rightAt == null ? -1 : (leftAt - rightAt).abs().inMilliseconds}:'
        '${torsoRange.toStringAsFixed(4)}:'
        'strongFeet=$strongSynchronizedLift:'
        'scale=${scaleRange.toStringAsFixed(4)}:'
        'boundary=${turnedUp ? "turn" : "floor"}:${valid ? "ok" : "rejected"}';
    final leftPeak = _leftPeak;
    final rightPeak = _rightPeak;
    reset();
    _lastCycle = details;
    revision++;
    if (turnedUp) {
      // The current sample is already part of the next upward phase.
      _started = ts;
      _leftPeak = left;
      _rightPeak = right;
      if (left >= threshold) _leftLiftedAt = ts;
      if (right >= threshold) _rightLiftedAt = ts;
    }
    _decision = valid ? 'candidate' : 'incomplete_cycle';
    return valid
        ? _JumpCandidate(
            'bilateral',
            start,
            end,
            leftPeak: leftPeak,
            rightPeak: rightPeak,
          )
        : null;
  }
}

class _PosePoint {
  const _PosePoint(this.at, this.left, this.right, this.hip, this.x, this.span);
  final Duration at;
  final double left;
  final double right;
  final double hip;
  final double x;
  final double span;
}
