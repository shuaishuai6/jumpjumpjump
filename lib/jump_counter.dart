import 'dart:math' as math;

import 'alternating_rhythm_guard.dart';
import 'jump_event_arbiter.dart';
import 'jump_pace_estimator.dart';

class JumpPoseSample {
  const JumpPoseSample({
    required this.timestamp,
    required this.centerY,
    required this.confidence,
    this.bodySpan = 0.55,
    this.visibleLandmarkCount = 8,
    this.leftFootY,
    this.rightFootY,
    this.leftKneeY,
    this.rightKneeY,
    this.leftAnkleY,
    this.rightAnkleY,
    this.lowerBodyOffset = 0.0,
    this.bodyCenterX = 0.5,
    this.bodyWidth = 0.3,
    this.bodyTopY,
    this.bodyBottomY,
    this.handsVisible = true,
    this.headY,
    this.shoulderY,
    this.hipY,
    this.kneeY,
    this.headVisible,
    this.kneesVisible,
    this.feetVisible,
    this.upperBodyVisible,
    this.torsoVisible,
    this.lowerBodyVisible,
    this.leftShoulderX,
    this.rightShoulderX,
    this.leftAnkleX,
    this.rightAnkleX,
  });

  final Duration timestamp;

  /// Normalized vertical body-center position. Smaller values mean higher.
  final double centerY;

  final double confidence;
  final double bodySpan;
  final int visibleLandmarkCount;
  final double? leftFootY;
  final double? rightFootY;
  final double? leftKneeY;
  final double? rightKneeY;
  final double? leftAnkleY;
  final double? rightAnkleY;
  final double lowerBodyOffset;
  final double bodyCenterX;
  final double bodyWidth;
  final double? bodyTopY;
  final double? bodyBottomY;
  final bool handsVisible;

  /// Normalized vertical positions used to verify whole-body jump motion.
  final double? headY;
  final double? shoulderY;
  final double? hipY;
  final double? kneeY;
  final bool? headVisible;
  final bool? kneesVisible;
  final bool? feetVisible;
  final bool? upperBodyVisible;
  final bool? torsoVisible;
  final bool? lowerBodyVisible;
  final double? leftShoulderX;
  final double? rightShoulderX;
  final double? leftAnkleX;
  final double? rightAnkleX;
}

class _MotionGroundSample {
  const _MotionGroundSample(this.timestamp, this.left, this.right);
  final Duration timestamp;
  final double left;
  final double right;
}

class _FootEvidenceSample {
  const _FootEvidenceSample(this.time, this.left, this.right);
  final Duration time;
  final double left;
  final double right;
}

enum JumpActivity { unknown, jumpRope, walking, cameraShake }

enum _ReferenceCyclePhase { collecting, ready, airborne, returning }

enum _FootPhase { unknown, grounded, lifted }

class _AlternatingFootState {
  _FootPhase phase = _FootPhase.unknown;
  double clearance = 0;
  double? ankleHipBaseline;
  double? kneeHipBaseline;
  double ankleHipLift = 0;
  double kneeHipLift = 0;

  void reset() {
    phase = _FootPhase.unknown;
    clearance = 0;
    ankleHipBaseline = null;
    kneeHipBaseline = null;
    ankleHipLift = 0;
    kneeHipLift = 0;
  }
}

/// Tracks one foot independently between a confirmed contact and return.
class _IndependentFootCycle {
  bool armed = false;
  Duration? started;
  Duration? lastFrame;
  double? torsoBaseline;
  double? ankleHipBaseline;
  double? kneeHipBaseline;
  double peakTorso = 0;
  double peakRelative = 0;
  double peakClearance = 0;
  double peakOtherClearance = 0;
  String decision = 'waiting_contact';

  void reset() {
    armed = false;
    started = null;
    lastFrame = null;
    torsoBaseline = null;
    ankleHipBaseline = null;
    kneeHipBaseline = null;
    peakTorso = 0;
    peakRelative = 0;
    peakClearance = 0;
    peakOtherClearance = 0;
    decision = 'waiting_contact';
  }
}

class JumpCounterState {
  const JumpCounterState({
    required this.totalJumps,
    required this.currentStreak,
    required this.longestStreak,
    required this.interruptions,
    required this.currentBpm,
    required this.isPoseReliable,
    required this.isFullBodyVisible,
    required this.isCameraMotionGuarded,
    required this.isCameraShaking,
    required this.activity,
    required this.activityConfidence,
    required this.lastJumpAt,
  });

  const JumpCounterState.initial()
    : totalJumps = 0,
      currentStreak = 0,
      longestStreak = 0,
      interruptions = 0,
      currentBpm = 0,
      isPoseReliable = false,
      isFullBodyVisible = false,
      isCameraMotionGuarded = false,
      isCameraShaking = false,
      activity = JumpActivity.unknown,
      activityConfidence = 0,
      lastJumpAt = null;

  final int totalJumps;
  final int currentStreak;
  final int longestStreak;
  final int interruptions;
  final int currentBpm;
  final bool isPoseReliable;
  final bool isFullBodyVisible;
  final bool isCameraMotionGuarded;
  final bool isCameraShaking;
  final JumpActivity activity;
  final double activityConfidence;
  final Duration? lastJumpAt;

  JumpCounterState copyWith({
    int? totalJumps,
    int? currentStreak,
    int? longestStreak,
    int? interruptions,
    int? currentBpm,
    bool? isPoseReliable,
    bool? isFullBodyVisible,
    bool? isCameraMotionGuarded,
    bool? isCameraShaking,
    JumpActivity? activity,
    double? activityConfidence,
    Duration? lastJumpAt,
  }) {
    return JumpCounterState(
      totalJumps: totalJumps ?? this.totalJumps,
      currentStreak: currentStreak ?? this.currentStreak,
      longestStreak: longestStreak ?? this.longestStreak,
      interruptions: interruptions ?? this.interruptions,
      currentBpm: currentBpm ?? this.currentBpm,
      isPoseReliable: isPoseReliable ?? this.isPoseReliable,
      isFullBodyVisible: isFullBodyVisible ?? this.isFullBodyVisible,
      isCameraMotionGuarded:
          isCameraMotionGuarded ?? this.isCameraMotionGuarded,
      isCameraShaking: isCameraShaking ?? this.isCameraShaking,
      activity: activity ?? this.activity,
      activityConfidence: activityConfidence ?? this.activityConfidence,
      lastJumpAt: lastJumpAt ?? this.lastJumpAt,
    );
  }
}

class JumpCounter {
  JumpCounter({
    this.minConfidence = 0.45,
    this.minVisibleLandmarks = 6,
    this.minBodySpan = 0.22,
    this.groundCalibrationFrameCount = 8,
    this.airborneClearanceRatio = 0.014,
    this.groundContactToleranceRatio = 0.008,
    // The captured small hop that was previously missed stayed airborne for
    // roughly 34 ms. Keep the two-frame airborne confirmation as the primary
    // noise filter, but do not reject that short real cycle on duration alone.
    this.minAirborneDuration = const Duration(milliseconds: 30),
    this.maxAirborneDuration = const Duration(milliseconds: 1800),
    this.minJumpInterval = const Duration(milliseconds: 250),
    this.maxJumpInterval = const Duration(milliseconds: 1800),
    this.pauseInterval = const Duration(milliseconds: 2200),
    this.minAmplitude = 0.035,
    this.smoothingFactor = 0.45,
    this.maxTransientPoseGap = const Duration(milliseconds: 180),
    this.walkingBodySpanChangeThreshold = 0.08,
    this.walkingBodySpanWindowSize = 8,
    this.walkingLockDuration = const Duration(milliseconds: 1500),
    this.requireFullBodyForCounting = false,
    this.referenceTakeoffRatio = 0.018,
    this.referenceReturnToleranceRatio = 0.045,
    this.referenceLandingConfirmFrames = 2,
    this.referenceRebaseSampleCount = 4,
    this.referenceRebaseDeltaRatio = 0.08,
    this.referenceStrongJumpLiftRatio = 0.06,
    this.softCameraGuardMaxFrames = 45,
  });

  final double minConfidence;
  final int minVisibleLandmarks;
  final double minBodySpan;
  final int groundCalibrationFrameCount;
  final double airborneClearanceRatio;
  final double groundContactToleranceRatio;
  final Duration minAirborneDuration;
  final Duration maxAirborneDuration;
  final Duration minJumpInterval;
  final Duration maxJumpInterval;
  final Duration pauseInterval;
  final double minAmplitude;
  final double smoothingFactor;
  final Duration maxTransientPoseGap;
  final double walkingBodySpanChangeThreshold;
  final int walkingBodySpanWindowSize;
  final Duration walkingLockDuration;
  final bool requireFullBodyForCounting;

  /// The new primary full-body cycle detector uses the pose immediately
  /// before takeoff as its reference instead of requiring a floor contact
  /// baseline. These values are normalized by torso/body span.
  final double referenceTakeoffRatio;
  final double referenceReturnToleranceRatio;
  final int referenceLandingConfirmFrames;

  /// After a count, do not blindly use the landing frame as the next
  /// reference. Collect a few local core positions and use a robust upper
  /// percentile so a transient high pose cannot become the baseline.
  final int referenceRebaseSampleCount;
  final double referenceRebaseDeltaRatio;

  /// A coordinated reference-cycle jump is strong enough to override a
  /// previously engaged walking lock when the peak is clearly meaningful.
  final double referenceStrongJumpLiftRatio;

  /// A soft Core Motion guard can be a short phone wobble. Preserve a valid
  /// pose candidate longer than a hard guard before discarding it.
  final int softCameraGuardMaxFrames;

  JumpCounterState state = const JumpCounterState.initial();
  bool _countingEnabled = true;
  bool _externalCameraShaking = false;
  bool _externalCameraWarning = false;
  int _externalGuardFrames = 0;
  bool _externalGuardReset = false;
  bool _lastCameraGuardSoftened = false;

  final _independentLeft = _IndependentFootCycle();
  final _independentRight = _IndependentFootCycle();
  final _alternatingLeft = _AlternatingFootState();
  final _alternatingRight = _AlternatingFootState();
  String _alternatingDecision = 'waiting';
  String _alternatingLastEvent = '-';
  String _lastCountSource = 'none';
  final JumpEventArbiter _eventArbiter = JumpEventArbiter();
  late final JumpPaceEstimator _paceEstimator = JumpPaceEstimator(
    maxGap: maxJumpInterval,
  );
  String _lastEventDecision = 'none';
  String _lastEventReason = 'none';
  int _candidateSequence = 0;
  String _lastCandidateDetails = '-';
  final List<(int, String)> _candidateTrace = [];
  int _footCycleSequence = 0;
  String _lastLeftFootCycle = '-';
  String _lastRightFootCycle = '-';
  Duration? _observedFootAt;
  Duration? _observedFootAnchorAt;
  int _observedFootSide = 0;
  int _observedFootCycles = 0;
  Duration? _alternatingLastSampleAt;
  Duration? _lastAlternatingLandingAt;
  int _lastAlternatingLandingFoot = 0;
  int _alternatingTransitions = 0;
  int _consecutiveReferenceCounts = 0;
  int _lockedAlternatingProof = 0;
  int _lockedAlternatingFoot = 0;
  Duration? _lockedAlternatingAt;
  bool _lockedAlternatingSawAirborne = false;
  double _alternatingPeakTorsoLift = 0;
  int _alternatingSupport = 0;
  Duration? _alternatingTakeoffAt;
  Duration? _alternatingSupportAt;
  bool _alternatingDirectSwitch = false;
  double? _alternatingTorsoBaseline;
  bool _alternatingBodyLift = false;

  double? _smoothedY;
  double? _previousY;
  double? _candidateApexY;
  Duration? _candidateApexAt;
  Duration? _lastAcceptedJumpAt;
  Duration? _lastReliableFrameAt;
  int _invalidPoseFrames = 0;
  final List<double> _groundLeftSamples = <double>[];
  final List<double> _groundRightSamples = <double>[];
  final List<_MotionGroundSample> _motionGroundSamples =
      <_MotionGroundSample>[];
  final List<_MotionGroundSample> _staleGroundSamples = <_MotionGroundSample>[];
  final List<double> _recentLeftFootSamples = <double>[];
  final List<double> _recentRightFootSamples = <double>[];
  final List<_FootEvidenceSample> _footEvidence = <_FootEvidenceSample>[];
  double _lastFootEvidenceRange = 0;
  final List<double> _lowerBodyOffsetWindow = <double>[];
  final List<double> _bodySpanWindow = <double>[];
  final List<_BodyBoxSample> _bodyBoxWindow = <_BodyBoxSample>[];
  Duration? _bodyDriftUntil;
  double? _groundLeftY;
  double? _groundRightY;
  Duration? _lastCompleteFeetAt;
  Duration? _airborneAt;
  int _airborneFrameStreak = 0;
  int _groundedFrameStreak = 0;
  int _previousUnilateralState = 0;
  int _walkingAlternations = 0;
  bool _walkingLock = false;
  Duration? _walkingLockUntil;
  int _offsetAlternations = 0;
  int _previousOffsetSign = 0;
  bool _movingUp = false;
  bool _awaitingLanding = false;
  double? _groundedHeadY;
  double? _groundedHipY;
  double? _groundedKneeY;
  double? _jumpBaselineHeadY;
  double? _jumpBaselineHipY;
  double? _jumpBaselineKneeY;
  double? _jumpBaselineFootHipGap;
  double? _jumpBaselineKneeHipGap;
  double _maxHeadLift = 0.0;
  double _maxHipLift = 0.0;
  double _maxKneeLift = 0.0;
  double _maxFootHipLift = 0.0;
  double _maxKneeHipLift = 0.0;
  bool _lastBothAirborne = false;
  bool _lastBothGrounded = false;
  bool _lastSoftGrounded = false;
  double _lastLeftClearance = 0.0;
  double _lastRightClearance = 0.0;
  double _maxLeftClearance = 0.0;
  double _maxRightClearance = 0.0;
  double _lastGroundNoise = 0.0;
  double _lastAdaptiveClearanceThreshold = 0.0;
  double _lastContactTolerance = 0.0;
  double _lastLandingTolerance = 0.0;
  double _lastRelativeFootHipLift = 0.0;
  double _lastRelativeLiftThreshold = 0.0;
  double _lastSynchronizedClearance = 0.0;
  double? _lastFootHipGap;
  Duration? _diagnosticTimestamp;
  double? _previousDiagnosticCenterY;
  double? _previousDiagnosticHeadY;
  double? _previousDiagnosticShoulderY;
  double? _previousDiagnosticHipY;
  double? _previousDiagnosticKneeY;
  double? _previousDiagnosticLeftFootY;
  double? _previousDiagnosticRightFootY;
  Duration _lastMotionDelta = Duration.zero;
  double _lastCenterDelta = 0.0;
  double _lastHeadDelta = 0.0;
  double _lastShoulderDelta = 0.0;
  double _lastHipDelta = 0.0;
  double _lastKneeDelta = 0.0;
  double _lastLeftFootDelta = 0.0;
  double _lastRightFootDelta = 0.0;
  double _lastMotionScore = 0.0;
  int _lastMotionGroupCount = 0;
  int _lastMotionActiveGroupCount = 0;
  int _lastMotionUpGroups = 0;
  int _lastMotionDownGroups = 0;
  int _lastMotionDirection = 0;
  bool _lastMotionActive = false;
  bool _multiPartInputsObserved = false;
  bool _multiPartJumpMotionSeen = false;
  double _lastCompletedFootAmplitude = 0.0;
  double _lastCompletedFootHipLift = 0.0;
  double _lastCompletedBodyLift = 0.0;
  double? _referenceCoreY;
  double? _previousReferenceCoreY;
  Duration? _referenceAirborneAt;
  final List<double> _referenceBaselineSamples = <double>[];
  final List<double> _referenceCoreHistory = <double>[];
  bool _referenceNeedsStableRebase = false;
  _ReferenceCyclePhase _referencePhase = _ReferenceCyclePhase.collecting;
  double _referencePeakLift = 0.0;
  int _referenceUpStreak = 0;
  int _referenceDownStreak = 0;
  int _referenceReturnStreak = 0;
  bool _referenceSawCoordinatedLift = false;
  double _lastReferenceCoreY = 0.0;
  double _lastReferenceLift = 0.0;
  double _lastReferenceTakeoffThreshold = 0.0;
  double _lastReferenceReturnTolerance = 0.0;
  String _lastDecision = '等待下肢数据';
  String _referenceDecision = 'not_evaluated';
  String _groundCalibrationDecision = 'not_started';
  String _groundResetReason = 'initial';
  int _groundResetSequence = 0;
  int _groundMotionClearCount = 0;
  int _groundCalibrationSequence = 0;
  bool _referenceEvaluated = false;
  bool _alternatingEvaluated = false;

  String diagnosticsFor(JumpPoseSample sample) {
    final head = _formatDiagnostic(sample.headY);
    final shoulder = _formatDiagnostic(sample.shoulderY);
    final hip = _formatDiagnostic(sample.hipY);
    final knee = _formatDiagnostic(sample.kneeY);
    final leftFoot = _formatDiagnostic(sample.leftFootY);
    final rightFoot = _formatDiagnostic(sample.rightFootY);
    final leftGround = _formatDiagnostic(_groundLeftY);
    final rightGround = _formatDiagnostic(_groundRightY);
    final airborneAt = _airborneAt?.inMilliseconds.toString() ?? '-';
    final airborneMs = _airborneAt == null
        ? '-'
        : '${math.max(0, sample.timestamp.inMilliseconds - _airborneAt!.inMilliseconds)}';
    final lastJumpAt = _lastAcceptedJumpAt;
    final intervalMs = lastJumpAt == null
        ? '-'
        : '${sample.timestamp.inMilliseconds - lastJumpAt.inMilliseconds}';
    return 'ts=${sample.timestamp.inMilliseconds}ms '
        'dt=${_lastMotionDelta.inMilliseconds}ms '
        'body=(head:$head shoulder:$shoulder hip:$hip knee:$knee '
        'foot:$leftFoot/$rightFoot center:${_formatDiagnostic(sample.centerY)} '
        'span:${_formatDiagnostic(sample.bodySpan)} '
        'width:${_formatDiagnostic(sample.bodyWidth)}) '
        'motionDelta=(center:${_formatDiagnostic(_lastCenterDelta)} '
        'head:${_formatDiagnostic(_lastHeadDelta)} '
        'shoulder:${_formatDiagnostic(_lastShoulderDelta)} '
        'hip:${_formatDiagnostic(_lastHipDelta)} '
        'knee:${_formatDiagnostic(_lastKneeDelta)} '
        'foot:${_formatDiagnostic(_lastLeftFootDelta)}/'
        '${_formatDiagnostic(_lastRightFootDelta)}) '
        'score:${_formatDiagnostic(_lastMotionScore)} '
        'groups:$_lastMotionGroupCount/$_lastMotionActiveGroupCount '
        'up:$_lastMotionUpGroups down:$_lastMotionDownGroups '
        'direction:$_lastMotionDirection active:$_lastMotionActive '
        'seen:$_multiPartJumpMotionSeen inputs:$_multiPartInputsObserved) '
        'ground=(base:$leftGround/$rightGround '
        'noise:${_formatDiagnostic(_lastGroundNoise)} '
        'threshold:${_formatDiagnostic(_lastAdaptiveClearanceThreshold)} '
        'contactTol:${_formatDiagnostic(_lastContactTolerance)} '
        'landingTol:${_formatDiagnostic(_lastLandingTolerance)}) '
        'clearance=(${_formatDiagnostic(_lastLeftClearance)},'
        '${_formatDiagnostic(_lastRightClearance)} '
        'sync:${_formatDiagnostic(_lastSynchronizedClearance)} '
        'footHipGap:${_formatDiagnostic(_lastFootHipGap)} '
        'relativeFootHip:${_formatDiagnostic(_lastRelativeFootHipLift)}/'
        '${_formatDiagnostic(_lastRelativeLiftThreshold)}) '
        'amplitude=(footNow:${_formatDiagnostic(_lastSynchronizedClearance)} '
        'footPeak:${_formatDiagnostic(math.min(_maxLeftClearance, _maxRightClearance))} '
        'bodyPeak:${_formatDiagnostic(math.max(_maxHeadLift, math.max(_maxHipLift, _maxKneeLift)))} '
        'lastFoot:${_formatDiagnostic(_lastCompletedFootAmplitude)} '
        'lastFootHip:${_formatDiagnostic(_lastCompletedFootHipLift)} '
        'lastBody:${_formatDiagnostic(_lastCompletedBodyLift)}) '
        'phase=(airborne:$_lastBothAirborne grounded:$_lastBothGrounded '
        'softGrounded:$_lastSoftGrounded '
        'airStreak:$_airborneFrameStreak groundStreak:$_groundedFrameStreak '
        'airAt:$airborneAt airborneMs:$airborneMs) '
        'lift=(head:${_formatDiagnostic(_maxHeadLift)} '
        'hip:${_formatDiagnostic(_maxHipLift)} '
        'knee:${_formatDiagnostic(_maxKneeLift)} '
        'footHip:${_formatDiagnostic(_maxFootHipLift)} '
        'kneeHip:${_formatDiagnostic(_maxKneeHipLift)}) '
        'candidate=(up:$_movingUp awaiting:$_awaitingLanding '
        'wholeBody:$_hasWholeBodyLift jumpLift:$_hasProductionJumpLift) '
        'cycle=(phase:${_referencePhase.name} '
        'core:${_formatDiagnostic(_referenceCoreY)} '
        'now:${_formatDiagnostic(_lastReferenceCoreY)} '
        'lift:${_formatDiagnostic(_lastReferenceLift)} '
        'takeoff:${_formatDiagnostic(_lastReferenceTakeoffThreshold)} '
        'returnTol:${_formatDiagnostic(_lastReferenceReturnTolerance)} '
        'up:$_referenceUpStreak down:$_referenceDownStreak '
        'return:$_referenceReturnStreak peak:${_formatDiagnostic(_referencePeakLift)}) '
        'guard=(drift:$isBodyDrifting walking:$_walkingLock '
        'camera:$_externalCameraShaking '
        'cameraMode:$cameraGuardMode) '
        'interval=(paced:${_isPacedInterval(sample.timestamp)} ms:$intervalMs) '
        'counting=$_countingEnabled decision=$_lastDecision';
  }

  /// Compact per-processed-frame trace; the outer logger is debug-only.
  String get alternatingDiagnostics {
    final at = _alternatingTakeoffAt?.inMilliseconds.toString() ?? '-';
    return 'support=$_alternatingSupport takeoff=$at '
        'left=${_alternatingLeft.phase.name}:${_formatDiagnostic(_alternatingLeft.clearance)} '
        'right=${_alternatingRight.phase.name}:${_formatDiagnostic(_alternatingRight.clearance)} '
        'ankleHip=${_formatDiagnostic(_alternatingLeft.ankleHipLift)}/${_formatDiagnostic(_alternatingRight.ankleHipLift)} '
        'kneeHip=${_formatDiagnostic(_alternatingLeft.kneeHipLift)}/${_formatDiagnostic(_alternatingRight.kneeHipLift)} '
        'torsoLift=${_formatDiagnostic(_alternatingPeakTorsoLift)} '
        'transitions=$_alternatingTransitions lastFoot=$_lastAlternatingLandingFoot '
        'footCycles=${_independentLeft.decision}/${_independentRight.decision} '
        'walking=$_walkingLock proof=$_lockedAlternatingProof/$_lockedAlternatingSawAirborne rhythm=${_hasVerifiedAlternatingRhythm(_lastReliableFrameAt ?? Duration.zero)} refCounts=$_consecutiveReferenceCounts drift=$isBodyDrifting camera=$_externalCameraShaking '
        'source=$_lastCountSource result=$_alternatingDecision event=$_alternatingLastEvent';
  }

  /// Changes only on diagnostic events, not on every motion frame.
  String get traceEventKey =>
      '$_groundResetSequence/$_groundCalibrationSequence/'
      '$_walkingLock/$_externalCameraShaking/$isBodyDrifting/'
      '$_countingEnabled/$_alternatingLastEvent/$_candidateSequence/$_footCycleSequence';

  int get footCycleSequence => _footCycleSequence;
  String get footCycleDiagnostics =>
      'left=$_lastLeftFootCycle right=$_lastRightFootCycle';

  int get candidateSequence => _candidateSequence;
  String get candidateDiagnostics => _lastCandidateDetails;
  List<(int, String)> candidateTraceSince(int sequence) =>
      _candidateTrace.where((entry) => entry.$1 > sequence).toList();

  /// Per-frame diagnostic snapshot. This does not affect the state machine.
  String decisionDiagnostics(JumpPoseSample? sample, Duration timestamp) {
    final baseline = _referenceCoreY;
    final candidate = _referenceCoreHistory.isEmpty
        ? null
        : _percentile(_referenceCoreHistory, 0.75);
    final rebaseDelta = sample == null
        ? null
        : math.max(0.04, sample.bodySpan * referenceRebaseDeltaRatio);
    final diff = baseline == null || candidate == null
        ? null
        : candidate - baseline;
    final softDelta = sample == null
        ? null
        : math.max(0.022, sample.bodySpan * 0.06);
    final softVotes = baseline == null || softDelta == null
        ? 0
        : _referenceCoreHistory
              .where((value) => value >= baseline + softDelta * 0.55)
              .length;
    final thresholdSamples = baseline == null || rebaseDelta == null
        ? 0
        : _referenceCoreHistory
              .where((v) => v >= baseline + rebaseDelta * 0.55)
              .length;
    final noCountMs = _lastAcceptedJumpAt == null
        ? -1
        : (timestamp - _lastAcceptedJumpAt!).inMilliseconds;
    final lockMs = _walkingLockUntil == null
        ? -1
        : (_walkingLockUntil! - timestamp).inMilliseconds;
    return 'refEval=$_referenceEvaluated refDecision=$_referenceDecision '
        'phase=${_referencePhase.name} ref=${_formatDiagnostic(baseline)} '
        'core=${_formatDiagnostic(sample == null ? null : _referenceCoreYFor(sample))} '
        'lift=${_formatDiagnostic(_lastReferenceLift)} '
        'takeoff=${_formatDiagnostic(_lastReferenceTakeoffThreshold)} '
        'peak=${_formatDiagnostic(_referencePeakLift)} '
        'up=$_referenceUpStreak down=$_referenceDownStreak return=$_referenceReturnStreak '
        'rebase=$_referenceNeedsStableRebase rebaseFrames=${_referenceBaselineSamples.length}/$referenceRebaseSampleCount '
        'history=${_referenceCoreHistory.length} candidate=${_formatDiagnostic(candidate)} '
        'rebaseDiff=${_formatDiagnostic(diff)} rebaseThreshold=${_formatDiagnostic(rebaseDelta)} '
        'rebaseVotes=$thresholdSamples '
        'softRebaseThreshold=${_formatDiagnostic(softDelta)} softRebaseVotes=$softVotes '
        'softRebaseEligible=${!_externalCameraShaking && !isBodyDrifting && !_walkingLock && _referenceAirborneAt == null} '
        'ground=${_formatDiagnostic(_groundLeftY)}/${_formatDiagnostic(_groundRightY)} '
        'groundFrames=${_groundLeftSamples.length}/$groundCalibrationFrameCount '
        'motionGroundFrames=${_motionGroundSamples.length} staleGroundFrames=${_staleGroundSamples.length} '
        'groundDecision=$_groundCalibrationDecision groundReset=$_groundResetReason '
        'groundResetSeq=$_groundResetSequence groundMotionClears=$_groundMotionClearCount '
        'groundCalibrations=$_groundCalibrationSequence '
        'hasParts=${sample != null && _hasMultiPartInputs(sample)} '
        'poseBody=${sample != null && _looksLikeFullBody(sample)} '
        'altEval=$_alternatingEvaluated altDecision=$_alternatingDecision '
        'lock=$_walkingLock lockMs=$lockMs walkAlternations=$_walkingAlternations '
        'offsetAlternations=$_offsetAlternations camera=$_externalCameraShaking '
        'guardFrames=$_externalGuardFrames guardReset=$_externalGuardReset '
        'drift=$isBodyDrifting invalidFrames=$_invalidPoseFrames '
        'upGroups=$_lastMotionUpGroups downGroups=$_lastMotionDownGroups '
        'activeGroups=$_lastMotionActiveGroupCount motion=${_formatDiagnostic(_lastMotionScore)} '
        'counting=$_countingEnabled noCountMs=$noCountMs source=$_lastCountSource eventDecision=$_lastEventDecision candidate=$_lastCandidateDetails candidateSeq=$_candidateSequence';
  }

  void _setReferenceDecision(String decision) {
    _referenceDecision = decision;
    _lastDecision = decision;
  }

  String _formatDiagnostic(double? value) {
    return value == null ? '-' : value.toStringAsFixed(3);
  }

  bool get isBodyDrifting {
    final until = _bodyDriftUntil;
    final lastFrame = _lastReliableFrameAt;
    return until != null && lastFrame != null && lastFrame < until;
  }

  String get lastDecision => _lastDecision;

  /// Short, stable diagnostic line for the primary full-body cycle detector.
  /// Keep this separate from diagnosticsFor(), whose legacy metrics are much
  /// longer and may be wrapped or truncated by the Flutter console.
  String get referenceCycleDiagnostics {
    return 'phase=${_referencePhase.name} '
        'ref=${_formatDiagnostic(_referenceCoreY)} '
        'core=${_formatDiagnostic(_lastReferenceCoreY)} '
        'lift=${_formatDiagnostic(_lastReferenceLift)} '
        'takeoff=${_formatDiagnostic(_lastReferenceTakeoffThreshold)} '
        'returnTol=${_formatDiagnostic(_lastReferenceReturnTolerance)} '
        'up=$_referenceUpStreak down=$_referenceDownStreak '
        'return=$_referenceReturnStreak '
        'peak=${_formatDiagnostic(_referencePeakLift)} '
        'footRange=${_formatDiagnostic(_lastFootEvidenceRange)} '
        'rebase=$_referenceNeedsStableRebase';
  }

  /// True when at least two different body-part groups moved beyond the
  /// normalized motion deadband in the latest valid pose frame.
  bool get isMotionActive => _lastMotionActive;

  double get motionScore => _lastMotionScore;

  int get motionGroupCount => _lastMotionGroupCount;

  int get motionActiveGroupCount => _lastMotionActiveGroupCount;

  int get motionDirection => _lastMotionDirection;

  bool get multiPartJumpMotionSeen => _multiPartJumpMotionSeen;

  bool get cameraGuardSoftened => _lastCameraGuardSoftened;

  String get cameraGuardMode {
    if (!_externalCameraShaking) return 'none';
    return _lastCameraGuardSoftened ? 'soft' : 'hard';
  }

  void reset() {
    _paceEstimator.reset();
    _eventArbiter.reset();
    _lastEventDecision = 'reset';
    _lastEventReason = 'reset';
    _candidateSequence = 0;
    _lastCandidateDetails = '-';
    _candidateTrace.clear();
    _footCycleSequence = 0;
    _lastLeftFootCycle = '-';
    _lastRightFootCycle = '-';
    _resetObservedFootRhythm();
    _groundResetReason = 'counter_reset';
    _groundResetSequence = 0;
    _groundMotionClearCount = 0;
    _groundCalibrationSequence = 0;
    _groundCalibrationDecision = 'not_started';
    _referenceDecision = 'not_evaluated';
    _referenceEvaluated = false;
    _alternatingEvaluated = false;
    _resetIndependentFootCycles();
    _resetAlternatingCycle();
    _lastAlternatingLandingAt = null;
    _lastAlternatingLandingFoot = 0;
    _alternatingTransitions = 0;
    _consecutiveReferenceCounts = 0;
    _resetLockedAlternatingProof();
    _lastCountSource = 'none';
    state = const JumpCounterState.initial();
    _countingEnabled = true;
    _externalCameraShaking = false;
    _externalCameraWarning = false;
    _externalGuardFrames = 0;
    _externalGuardReset = false;
    _lastCameraGuardSoftened = false;
    _smoothedY = null;
    _previousY = null;
    _candidateApexY = null;
    _candidateApexAt = null;
    _lastAcceptedJumpAt = null;
    _lastReliableFrameAt = null;
    _invalidPoseFrames = 0;
    _groundLeftSamples.clear();
    _groundRightSamples.clear();
    _motionGroundSamples.clear();
    _staleGroundSamples.clear();
    _recentLeftFootSamples.clear();
    _recentRightFootSamples.clear();
    _footEvidence.clear();
    _lowerBodyOffsetWindow.clear();
    _bodySpanWindow.clear();
    _bodyBoxWindow.clear();
    _bodyDriftUntil = null;
    _groundLeftY = null;
    _groundRightY = null;
    _lastCompleteFeetAt = null;
    _airborneAt = null;
    _airborneFrameStreak = 0;
    _groundedFrameStreak = 0;
    _previousUnilateralState = 0;
    _walkingAlternations = 0;
    _walkingLock = false;
    _walkingLockUntil = null;
    _offsetAlternations = 0;
    _previousOffsetSign = 0;
    _movingUp = false;
    _awaitingLanding = false;
    _groundedHeadY = null;
    _groundedHipY = null;
    _groundedKneeY = null;
    _jumpBaselineHeadY = null;
    _jumpBaselineHipY = null;
    _jumpBaselineKneeY = null;
    _jumpBaselineFootHipGap = null;
    _jumpBaselineKneeHipGap = null;
    _maxHeadLift = 0.0;
    _maxHipLift = 0.0;
    _maxKneeLift = 0.0;
    _maxFootHipLift = 0.0;
    _maxKneeHipLift = 0.0;
    _lastBothAirborne = false;
    _lastBothGrounded = false;
    _lastSoftGrounded = false;
    _lastLeftClearance = 0.0;
    _lastRightClearance = 0.0;
    _maxLeftClearance = 0.0;
    _maxRightClearance = 0.0;
    _lastGroundNoise = 0.0;
    _lastAdaptiveClearanceThreshold = 0.0;
    _lastContactTolerance = 0.0;
    _lastLandingTolerance = 0.0;
    _lastRelativeFootHipLift = 0.0;
    _lastRelativeLiftThreshold = 0.0;
    _lastSynchronizedClearance = 0.0;
    _lastFootHipGap = null;
    _diagnosticTimestamp = null;
    _previousDiagnosticCenterY = null;
    _previousDiagnosticHeadY = null;
    _previousDiagnosticShoulderY = null;
    _previousDiagnosticHipY = null;
    _previousDiagnosticKneeY = null;
    _previousDiagnosticLeftFootY = null;
    _previousDiagnosticRightFootY = null;
    _lastMotionDelta = Duration.zero;
    _lastCenterDelta = 0.0;
    _lastHeadDelta = 0.0;
    _lastShoulderDelta = 0.0;
    _lastHipDelta = 0.0;
    _lastKneeDelta = 0.0;
    _lastLeftFootDelta = 0.0;
    _lastRightFootDelta = 0.0;
    _lastMotionScore = 0.0;
    _lastMotionGroupCount = 0;
    _lastMotionActiveGroupCount = 0;
    _lastMotionUpGroups = 0;
    _lastMotionDownGroups = 0;
    _lastMotionDirection = 0;
    _lastMotionActive = false;
    _multiPartInputsObserved = false;
    _multiPartJumpMotionSeen = false;
    _lastCompletedFootAmplitude = 0.0;
    _lastCompletedFootHipLift = 0.0;
    _lastCompletedBodyLift = 0.0;
    _resetReferenceCycle();
    _lastDecision = '等待下肢数据';
  }

  void setCountingEnabled(bool enabled) {
    if (_countingEnabled == enabled) return;
    _paceEstimator.reset();
    state = state.copyWith(currentBpm: 0);
    _countingEnabled = enabled;
    _resetObservedFootRhythm();
    _eventArbiter.reset();
    _lastEventDecision = enabled ? 'counting_enabled' : 'counting_disabled';
    _groundResetReason = enabled ? 'counting_enabled' : 'counting_disabled';
    _groundResetSequence++;
    _groundCalibrationDecision = 'not_started';
    _resetIndependentFootCycles();
    _resetAlternatingCycle();
    _lastAlternatingLandingAt = null;
    _lastAlternatingLandingFoot = 0;
    _alternatingTransitions = 0;
    _consecutiveReferenceCounts = 0;
    _clearJumpCandidate();
    _smoothedY = null;
    _previousY = null;
    _candidateApexY = null;
    _candidateApexAt = null;
    _airborneAt = null;
    _airborneFrameStreak = 0;
    _groundedFrameStreak = 0;
    _groundLeftSamples.clear();
    _groundRightSamples.clear();
    _motionGroundSamples.clear();
    _staleGroundSamples.clear();
    _recentLeftFootSamples.clear();
    _recentRightFootSamples.clear();
    _footEvidence.clear();
    _groundLeftY = null;
    _groundRightY = null;
    _lastCompleteFeetAt = null;
    _invalidPoseFrames = 0;
    _groundedHeadY = null;
    _groundedHipY = null;
    _groundedKneeY = null;
    _walkingLock = false;
    _walkingLockUntil = null;
    _walkingAlternations = 0;
    _offsetAlternations = 0;
    _previousOffsetSign = 0;
    _movingUp = false;
    _awaitingLanding = false;
    _jumpBaselineHeadY = null;
    _jumpBaselineHipY = null;
    _jumpBaselineKneeY = null;
    _jumpBaselineFootHipGap = null;
    _jumpBaselineKneeHipGap = null;
    _maxHeadLift = 0.0;
    _maxHipLift = 0.0;
    _maxKneeLift = 0.0;
    _maxFootHipLift = 0.0;
    _maxKneeHipLift = 0.0;
    _lastBothAirborne = false;
    _lastBothGrounded = false;
    _lastSoftGrounded = false;
    _lastLandingTolerance = 0.0;
    _diagnosticTimestamp = null;
    _previousDiagnosticCenterY = null;
    _previousDiagnosticHeadY = null;
    _previousDiagnosticShoulderY = null;
    _previousDiagnosticHipY = null;
    _previousDiagnosticKneeY = null;
    _previousDiagnosticLeftFootY = null;
    _previousDiagnosticRightFootY = null;
    _lastMotionDelta = Duration.zero;
    _lastCenterDelta = 0.0;
    _lastHeadDelta = 0.0;
    _lastShoulderDelta = 0.0;
    _lastHipDelta = 0.0;
    _lastKneeDelta = 0.0;
    _lastLeftFootDelta = 0.0;
    _lastRightFootDelta = 0.0;
    _lastMotionScore = 0.0;
    _lastMotionGroupCount = 0;
    _lastMotionActiveGroupCount = 0;
    _lastMotionUpGroups = 0;
    _lastMotionDownGroups = 0;
    _lastMotionDirection = 0;
    _lastMotionActive = false;
    _multiPartInputsObserved = false;
    _multiPartJumpMotionSeen = false;
    _lastCompletedFootAmplitude = 0.0;
    _lastCompletedFootHipLift = 0.0;
    _lastCompletedBodyLift = 0.0;
    _resetReferenceCycle();
    _lastDecision = enabled ? '等待下肢数据' : '计数未开启';
    _lastCameraGuardSoftened = false;
  }

  void setExternalCameraMotion({
    required bool guarded,
    required bool shouldWarn,
  }) {
    final startedGuarding = guarded && !_externalCameraShaking;
    _externalCameraShaking = guarded;
    _externalCameraWarning = shouldWarn;
    if (startedGuarding) {
      _externalGuardFrames = 0;
      _externalGuardReset = false;
      // Preserve an in-flight jump so a short Core Motion blip cannot erase
      // its landing. The production foot-contact path uses _airborneAt while
      // the legacy body-centre path uses _awaitingLanding.
      if (!_awaitingLanding &&
          _airborneAt == null &&
          !_hasRecentUpwardMotionEvidence() &&
          !_hasReferenceCycleEvidence()) {
        _resetAfterCameraMotion(clearBodyDrift: true);
      }
    } else if (!guarded) {
      _externalGuardFrames = 0;
      _externalGuardReset = false;
    }
    if (guarded) {
      _lastDecision = shouldWarn ? '手机明显晃动，暂停计数' : '设备姿态变化，重新校准';
    }
    state = state.copyWith(
      isCameraMotionGuarded: guarded,
      isCameraShaking: shouldWarn,
      activity: guarded ? JumpActivity.cameraShake : JumpActivity.unknown,
      activityConfidence: guarded ? 1.0 : 0.0,
    );
  }

  /// Compatibility for tests and callers that still use the old single-state
  /// API. A legacy shake is both guarded and visible.
  void setExternalCameraShaking(bool shaking) {
    setExternalCameraMotion(guarded: shaking, shouldWarn: shaking);
  }

  /// Clears motion state when the pose stream loses the lower body. Keeping
  /// calibration intact lets detection resume without reinitializing the UI.
  void invalidatePose() {
    _referenceEvaluated = false;
    _alternatingEvaluated = false;
    _referenceDecision = 'invalid_pose';
    _invalidPoseFrames++;
    _lastDecision = '姿态关键点暂时缺失';
    // Preserve a phase candidate through a short detector dropout. Motion
    // blur can hide a foot for a few frames; clearing on the first miss turns
    // that into a missed repetition.
    if (_invalidPoseFrames > 5) {
      _footEvidence.clear();
      _resetObservedFootRhythm();
      _resetIndependentFootCycles();
      _resetAlternatingCycle();
      _motionGroundSamples.clear();
      _staleGroundSamples.clear();
      _clearJumpCandidate();
      _airborneAt = null;
      _airborneFrameStreak = 0;
      _groundedFrameStreak = 0;
      _resetJumpBodyLift();
      _resetReferenceCycle(rebuildBaseline: true);
      _smoothedY = null;
      _previousY = null;
    }
    state = state.copyWith(
      isPoseReliable: false,
      isFullBodyVisible: false,
      activity: JumpActivity.unknown,
      activityConfidence: 0.0,
    );
  }

  JumpCounterState update(JumpPoseSample sample) {
    _referenceEvaluated = false;
    _alternatingEvaluated = false;
    _referenceDecision = 'not_evaluated';
    if (sample.confidence < minConfidence ||
        sample.visibleLandmarkCount < minVisibleLandmarks ||
        sample.bodySpan < minBodySpan) {
      invalidatePose();
      _lastDecision = '人体关键点质量不足';
      return state;
    }

    _lastReliableFrameAt = sample.timestamp;
    _updateDiagnosticMotion(sample);
    if (_hasMultiPartInputs(sample)) {
      _multiPartInputsObserved = true;
    }
    final fullBodyVisible = _looksLikeFullBody(sample);
    final continuePoseDuringCameraGuard =
        _externalCameraShaking && _shouldContinuePoseDuringCameraGuard(sample);
    _lastCameraGuardSoftened = continuePoseDuringCameraGuard;
    if (_externalCameraShaking && !continuePoseDuringCameraGuard) {
      _externalGuardFrames++;
      // A sustained guard is no longer a transient blip; discard the stale
      // candidate after roughly 800 ms. Preserve a confirmed in-flight
      // candidate through the first 400 ms so a short Core Motion burst does
      // not erase the landing frame.
      final resetAfterFrames = _externalCameraWarning
          ? 24
          : softCameraGuardMaxFrames;
      if (_externalGuardFrames >= 12 &&
          _externalGuardFrames < resetAfterFrames &&
          !_externalGuardReset &&
          !_hasRecentAirborneEvidence()) {
        _resetAfterCameraMotion(clearBodyDrift: true);
        _externalGuardReset = true;
      } else if (_externalGuardFrames >= resetAfterFrames &&
          !_externalGuardReset) {
        _resetAfterCameraMotion(clearBodyDrift: true);
        _externalGuardReset = true;
      }
      state = state.copyWith(
        isPoseReliable: true,
        isFullBodyVisible: fullBodyVisible,
        isCameraMotionGuarded: true,
        isCameraShaking: _externalCameraWarning,
        activity: JumpActivity.cameraShake,
        activityConfidence: 1.0,
      );
      return state;
    }
    if (_walkingLock &&
        _walkingLockUntil != null &&
        sample.timestamp >= _walkingLockUntil!) {
      _walkingLock = false;
      _walkingLockUntil = null;
      // Do not carry the old walking suspicion into a new observation window.
      // Otherwise the same unilateral posture immediately locks again.
      _walkingAlternations = 0;
      _previousUnilateralState = 0;
      _offsetAlternations = 0;
      _previousOffsetSign = 0;
    }
    _bodyBoxWindow.add(
      _BodyBoxSample(
        centerX: sample.bodyCenterX,
        centerY: sample.centerY,
        width: sample.bodyWidth,
      ),
    );
    if (_bodyBoxWindow.length > 6) {
      _bodyBoxWindow.removeAt(0);
    }
    final bodyDrifting = _updateBodyDrift(sample.timestamp);
    _bodySpanWindow.add(sample.bodySpan);
    if (_bodySpanWindow.length > walkingBodySpanWindowSize) {
      _bodySpanWindow.removeAt(0);
    }
    _lowerBodyOffsetWindow.add(sample.lowerBodyOffset);
    if (_lowerBodyOffsetWindow.length > 8) {
      _lowerBodyOffsetWindow.removeAt(0);
    }
    _updateOffsetWalkingLock(sample.lowerBodyOffset, sample.timestamp);
    _updateBodySpanWalkingLock(sample.timestamp);
    if (requireFullBodyForCounting &&
        (sample.leftFootY == null || sample.rightFootY == null)) {
      final lastCompleteFeetAt = _lastCompleteFeetAt;
      final withinTransientGap =
          lastCompleteFeetAt != null &&
          sample.timestamp - lastCompleteFeetAt <= maxTransientPoseGap;
      if (withinTransientGap) {
        _alternatingDecision = 'missing_foot_hold';
        _invalidPoseFrames++;
        _lastDecision = '短暂缺少双脚，保持跳跃候选';
        state = state.copyWith(
          isPoseReliable: true,
          isFullBodyVisible: false,
          activity: _activityFor(_externalCameraShaking),
          activityConfidence: _activityConfidence(_externalCameraShaking),
        );
        return state;
      }
      _lastDecision = '缺少双脚关键点';
      invalidatePose();
      return state;
    }
    if (sample.leftFootY != null && sample.rightFootY != null) {
      _invalidPoseFrames = 0;
      _lastCompleteFeetAt = sample.timestamp;
      _footEvidence.add(
        _FootEvidenceSample(
          sample.timestamp,
          sample.leftFootY!,
          sample.rightFootY!,
        ),
      );
      _footEvidence.removeWhere(
        (point) =>
            sample.timestamp - point.time > const Duration(milliseconds: 450),
      );
    }
    if (bodyDrifting) {
      _alternatingDecision = 'body_drift';
      _resetAlternatingCycle();
      state = state.copyWith(
        isPoseReliable: true,
        isFullBodyVisible: fullBodyVisible,
        isCameraMotionGuarded: true,
        isCameraShaking: _externalCameraWarning,
        activity: JumpActivity.cameraShake,
        activityConfidence: 1.0,
      );
      return state;
    }
    final cameraMotionGuarded = _externalCameraShaking || _isCameraShaking();
    final referenceCycleActive = _usesReferenceCycle(sample);
    _updateAlternatingCycle(sample, cameraMotionGuarded: cameraMotionGuarded);
    _updateIndependentFootCycles(
      sample,
      cameraMotionGuarded: cameraMotionGuarded,
    );
    _updateReferenceCycle(sample, cameraMotionGuarded: cameraMotionGuarded);
    if (sample.leftFootY != null && sample.rightFootY != null) {
      _updateGroundCycle(sample, suppressCounting: referenceCycleActive);
    }
    // A soft external guard remains visible to the UI, but it does not block
    // a count when the pose stream shows coordinated jump motion. Internal
    // body-drift detection remains a hard block.
    final cameraShaking =
        (_externalCameraShaking && !_lastCameraGuardSoftened) ||
        _isCameraShaking();
    final countingPoseValid =
        !requireFullBodyForCounting ||
        (fullBodyVisible &&
            sample.leftFootY != null &&
            sample.rightFootY != null);

    final y = _smooth(sample.centerY);
    final previous = _previousY;
    _previousY = y;

    if (previous == null) {
      _lastDecision = '建立动作基线';
      state = state.copyWith(
        isPoseReliable: true,
        isFullBodyVisible: fullBodyVisible,
        isCameraMotionGuarded: cameraMotionGuarded,
        isCameraShaking: _externalCameraWarning,
        activity: _activityFor(cameraMotionGuarded),
        activityConfidence: _activityConfidence(cameraMotionGuarded),
      );
      return state;
    }

    // Walking is a higher-level safety state. Do not let a jump candidate
    // created before the lock survive and get counted during the walk.
    if (_walkingLock) {
      state = state.copyWith(
        isPoseReliable: true,
        isFullBodyVisible: fullBodyVisible,
        isCameraMotionGuarded: cameraMotionGuarded,
        isCameraShaking: _externalCameraWarning,
        activity: cameraMotionGuarded
            ? JumpActivity.cameraShake
            : JumpActivity.walking,
        activityConfidence: cameraMotionGuarded ? 1.0 : 0.9,
      );
      return state;
    }

    final delta = y - previous;
    final lastJumpAt = _lastAcceptedJumpAt;

    if (lastJumpAt != null &&
        sample.timestamp - lastJumpAt > pauseInterval &&
        state.currentStreak > 0) {
      _lastAcceptedJumpAt = null;
      _paceEstimator.reset();
      state = state.copyWith(
        currentStreak: 0,
        interruptions: state.interruptions + 1,
        currentBpm: 0,
      );
      _awaitingLanding = false;
      _movingUp = false;
    }

    if (delta < -0.004) {
      _movingUp = true;
      if (!_awaitingLanding || y < (_candidateApexY ?? double.infinity)) {
        _candidateApexY = y;
        _candidateApexAt = sample.timestamp;
      }
      _awaitingLanding = true;
      _lastDecision = '检测到上行候选';
    }

    if (_awaitingLanding && _movingUp && delta > 0.004) {
      final apexY = _candidateApexY;
      final apexAt = _candidateApexAt;
      if (apexY != null && apexAt != null) {
        final dropFromApex = y - apexY;
        if (!requireFullBodyForCounting &&
            countingPoseValid &&
            dropFromApex >= minAmplitude &&
            !_walkingLock) {
          if (!cameraShaking && !_isCameraJittering() && _countingEnabled) {
            _submitJumpCandidate(
              JumpEvent(
                kind: JumpEventKind.body,
                start: apexAt,
                end: sample.timestamp,
              ),
              source: 'body',
            );
          } else if (cameraShaking) {
            _lastDecision = '手机晃动，拒绝计数';
          } else if (!_countingEnabled) {
            _lastDecision = '计数未开启';
          }
        }
      }
    }

    state = state.copyWith(
      isPoseReliable: _lastReliableFrameAt != null,
      isFullBodyVisible: fullBodyVisible,
      isCameraMotionGuarded: cameraMotionGuarded,
      isCameraShaking: _externalCameraWarning,
      activity: _activityFor(cameraMotionGuarded),
      activityConfidence: _activityConfidence(cameraMotionGuarded),
    );
    return state;
  }

  void _clearJumpCandidate() {
    _movingUp = false;
    _awaitingLanding = false;
    _candidateApexY = null;
    _candidateApexAt = null;
    _maxLeftClearance = 0.0;
    _maxRightClearance = 0.0;
  }

  void _resetAfterCameraMotion({
    bool clearBodyDrift = false,
    String reason = 'camera_guard',
  }) {
    _eventArbiter.reset();
    _lastEventDecision = 'camera_reset';
    _groundResetReason = reason;
    _groundResetSequence++;
    _groundCalibrationDecision = 'reset';
    _resetIndependentFootCycles();
    _resetAlternatingCycle();
    _clearJumpCandidate();
    _airborneAt = null;
    _resetJumpBodyLift();
    _smoothedY = null;
    _previousY = null;
    _groundLeftSamples.clear();
    _groundRightSamples.clear();
    _motionGroundSamples.clear();
    _staleGroundSamples.clear();
    _recentLeftFootSamples.clear();
    _recentRightFootSamples.clear();
    _footEvidence.clear();
    _resetObservedFootRhythm();
    _groundLeftY = null;
    _groundRightY = null;
    _groundedHeadY = null;
    _groundedHipY = null;
    _groundedKneeY = null;
    _resetReferenceCycle(rebuildBaseline: true);
    _airborneFrameStreak = 0;
    _groundedFrameStreak = 0;
    _lastBothAirborne = false;
    _lastBothGrounded = false;
    if (clearBodyDrift) {
      _bodyBoxWindow.clear();
      _bodySpanWindow.clear();
      _lowerBodyOffsetWindow.clear();
      _bodyDriftUntil = null;
    }
  }

  void _updateOffsetWalkingLock(double lowerBodyOffset, Duration timestamp) {
    const offsetThreshold = 0.28;
    if (lowerBodyOffset.abs() < offsetThreshold) {
      return;
    }
    // A jump can briefly swing the lower-body box from side to side. Once
    // several body parts move together, this is jump evidence rather than a
    // walking gait; do not clear the airborne candidate here.
    if (_hasCoordinatedVerticalMotion() || _airborneAt != null) return;

    final sign = lowerBodyOffset.isNegative ? -1 : 1;
    if (_previousOffsetSign != 0 && sign != _previousOffsetSign) {
      _offsetAlternations++;
      if (_offsetAlternations >= 2) {
        _engageWalkingLock(timestamp);
      }
    }
    _previousOffsetSign = sign;
  }

  void _updateBodySpanWalkingLock(Duration timestamp) {
    if (_walkingLock) return;
    if (_bodySpanWindow.length < walkingBodySpanWindowSize) return;
    // Perspective changes during a jump can make the body span grow or
    // shrink monotonically for several frames. Walking suppression is only
    // useful when there is no coordinated whole-body jump evidence.
    if (_hasCoordinatedVerticalMotion() || _airborneAt != null) return;

    final first = _bodySpanWindow.first;
    final last = _bodySpanWindow.last;
    if ((last - first).abs() < walkingBodySpanChangeThreshold) return;

    var increasing = 0;
    var decreasing = 0;
    for (var index = 1; index < _bodySpanWindow.length; index++) {
      final delta = _bodySpanWindow[index] - _bodySpanWindow[index - 1];
      if (delta >= 0) {
        increasing++;
      } else {
        decreasing++;
      }
    }
    final trendChanges = _bodySpanWindow.length - 1;
    if (increasing >= trendChanges || decreasing >= trendChanges) {
      _engageWalkingLock(timestamp, reason: '躯体持续缩放，暂停计数');
    }
  }

  bool _hasVerifiedAlternatingRhythm(Duration timestamp) {
    return hasAlternatingRhythmEvidence(
      now: timestamp,
      lastFoot: _lastAlternatingLandingAt,
      lastCount: _lastAcceptedJumpAt,
      transitions: _alternatingTransitions,
      referenceCounts: _consecutiveReferenceCounts,
      lowerBodyOffset: _lowerBodyOffsetWindow.isEmpty
          ? null
          : _lowerBodyOffsetWindow.last,
      guarded: _externalCameraShaking || isBodyDrifting,
    );
  }

  void _resetObservedFootRhythm() {
    _observedFootAt = null;
    _observedFootAnchorAt = null;
    _observedFootSide = 0;
    _observedFootCycles = 0;
  }

  bool _hasObservedFootRhythm(Duration timestamp) {
    final last = _observedFootAt;
    return last != null &&
        timestamp >= last &&
        timestamp - last <= const Duration(milliseconds: 700) &&
        _observedFootAnchorAt != null &&
        timestamp - _observedFootAnchorAt! <= const Duration(seconds: 2) &&
        _observedFootCycles >= 3 &&
        !_externalCameraShaking &&
        !isBodyDrifting;
  }

  void _observeFootCycle(
    Duration timestamp,
    int side,
    bool valid, {
    required bool independentMotion,
  }) {
    if (!valid) return;
    final previous = _observedFootAt;
    final gap = previous == null ? null : timestamp - previous;
    final consecutive =
        gap != null &&
        gap >= const Duration(milliseconds: 250) &&
        gap <= const Duration(milliseconds: 750) &&
        side == _observedFootSide;
    if (!consecutive) {
      final lastCount = _lastAcceptedJumpAt;
      final seeded =
          lastCount != null &&
          timestamp >= lastCount &&
          timestamp - lastCount <= const Duration(milliseconds: 900) &&
          !_walkingLock &&
          _lastCountSource != 'foot_observed';
      _observedFootCycles = seeded ? 1 : 0;
      _observedFootAnchorAt = seeded ? lastCount : null;
    } else if (_observedFootCycles > 0) {
      _observedFootCycles++;
      // Continue a trusted rhythm only while fresh torso or opposite-foot
      // evidence supports it. A sequence of isolated leg lifts cannot renew
      // its own anchor indefinitely.
      if (independentMotion && _hasObservedFootRhythm(timestamp)) {
        _observedFootAnchorAt = timestamp;
      }
    }
    _observedFootAt = timestamp;
    _observedFootSide = side;
  }

  void _engageWalkingLock(Duration timestamp, {String reason = '检测到走动，暂停计数'}) {
    if (_walkingLock) return;
    // The walking detector runs after the reference-cycle detector. If the
    // latest frame already contains coordinated whole-body jump evidence,
    // do not erase that in-flight cycle just because one heuristic sees a
    // gait-like alternation.
    if (_hasRecentJumpEvidence(timestamp) ||
        _hasObservedFootRhythm(timestamp) ||
        _hasReferenceCycleEvidence() ||
        _hasCoordinatedVerticalMotion() ||
        _hasVerifiedAlternatingRhythm(timestamp)) {
      _lastDecision = '检测到走动，但保留整体起跳周期';
      return;
    }
    _walkingLock = true;
    _walkingLockUntil = timestamp + walkingLockDuration;
    _clearJumpCandidate();
    _airborneAt = null;
    _resetJumpBodyLift();
    _resetReferenceCycle(rebuildBaseline: true);
    _lastDecision = reason;
  }

  bool _hasRecentJumpEvidence(Duration timestamp) {
    final lastCount = _lastAcceptedJumpAt;
    return lastCount != null &&
        timestamp >= lastCount &&
        timestamp - lastCount <= const Duration(milliseconds: 500) &&
        _footEvidenceMotion() >= 0.025 &&
        _lowerBodyOffsetWindow.isNotEmpty &&
        _lowerBodyOffsetWindow.last.abs() < 0.20;
  }

  double _footEvidenceMotion() {
    if (_footEvidence.length < 2) return 0;
    final left = _footEvidence.map((p) => p.left);
    final right = _footEvidence.map((p) => p.right);
    return math.max(
      left.reduce(math.max) - left.reduce(math.min),
      right.reduce(math.max) - right.reduce(math.min),
    );
  }

  bool _isCameraJittering() {
    return _externalCameraShaking || isBodyDrifting;
  }

  bool _isCameraShaking() {
    return _externalCameraShaking || isBodyDrifting;
  }

  bool _updateBodyDrift(Duration timestamp) {
    if (_bodyBoxWindow.length < 5) return isBodyDrifting;

    final centerXValues = _bodyBoxWindow.map((item) => item.centerX).toList();
    final centerYValues = _bodyBoxWindow.map((item) => item.centerY).toList();
    final widthValues = _bodyBoxWindow.map((item) => item.width).toList();
    final bodySpanValues = _bodySpanWindow
        .skip(math.max(0, _bodySpanWindow.length - 6))
        .toList();
    final centerXRange = _range(centerXValues);
    final centerYRange = _range(centerYValues);
    final widthRange = _range(widthValues);

    // A jump usually moves the body centre in one direction and then back.
    // Rapid oscillation, scale changes, or horizontal image-wide movement is
    // more characteristic of a hand-held camera moving in the user's hand.
    final horizontalDrift =
        centerXRange >= 0.065 && _directionChanges(centerXValues) >= 1;
    final strongScaleDrift =
        widthRange >= 0.11 || _range(bodySpanValues) >= 0.10;
    final verticalDrift =
        centerYRange >= 0.095 &&
        _directionChanges(centerYValues) >= 2 &&
        (_range(bodySpanValues) >= 0.035 || widthRange >= 0.04);
    final coordinatedJump = _hasCoordinatedVerticalMotion();
    // The old vertical-only branch treated the normal up/down arc of a jump
    // as camera movement. With multi-part pose input, require independent
    // horizontal/strong-scale evidence before entering the hard camera guard.
    // Keep the vertical fallback for legacy callers that only provide a body
    // centre and box.
    final cameraLikeDrift =
        horizontalDrift ||
        strongScaleDrift ||
        (verticalDrift && !coordinatedJump && !_multiPartInputsObserved);
    if (coordinatedJump &&
        isBodyDrifting &&
        !horizontalDrift &&
        !strongScaleDrift) {
      // A previous vertical-only false positive can leave a 500 ms guard
      // window active. Coordinated jump evidence is enough to cancel that
      // stale guard before it drops another landing frame.
      _bodyDriftUntil = null;
      return false;
    }
    if (!cameraLikeDrift ||
        (coordinatedJump && !horizontalDrift && !strongScaleDrift)) {
      return isBodyDrifting;
    }

    _bodyDriftUntil = timestamp + const Duration(milliseconds: 500);
    _resetAfterCameraMotion(reason: 'body_drift');
    _lastDecision = '画面整体漂移，暂停计数';
    return true;
  }

  double _range(List<double> values) {
    if (values.isEmpty) return 0.0;
    return values.reduce(math.max) - values.reduce(math.min);
  }

  int _directionChanges(List<double> values) {
    var changes = 0;
    var previousSign = 0;
    for (var index = 1; index < values.length; index++) {
      final delta = values[index] - values[index - 1];
      if (delta.abs() < 0.006) continue;
      final sign = delta.isNegative ? -1 : 1;
      if (previousSign != 0 && sign != previousSign) changes++;
      previousSign = sign;
    }
    return changes;
  }

  bool _looksLikeFullBody(JumpPoseSample sample) {
    if (sample.visibleLandmarkCount < 8) return false;
    if (sample.bodySpan < 0.12 || sample.bodySpan > 1.0) return false;
    // A side-facing or narrow pose can legitimately be below 0.05 of the
    // frame width. The reliable landmark count and body span already guard
    // against partial bodies, so keep a smaller floor for this signal.
    if (sample.bodyWidth < 0.04 || sample.bodyWidth > 0.98) return false;
    if (!sample.handsVisible) return false;
    if (sample.headVisible == false) return false;
    if (sample.kneesVisible == false) return false;
    if (sample.feetVisible == false) return false;
    if (sample.upperBodyVisible == false) return false;
    if (sample.torsoVisible == false) return false;
    if (sample.lowerBodyVisible == false) return false;
    final topY = sample.bodyTopY;
    final bottomY = sample.bodyBottomY;
    if (topY != null && (topY < 0.0 || topY > 1.0)) return false;
    if (bottomY != null && (bottomY < 0.0 || bottomY > 1.0)) return false;
    return true;
  }

  bool _usesReferenceCycle(JumpPoseSample sample) {
    return requireFullBodyForCounting &&
        _hasMultiPartInputs(sample) &&
        _looksLikeFullBody(sample);
  }

  /// Counts a full-body jump as a closed vertical motion cycle:
  /// reference position -> coordinated upward motion -> descent -> return.
  ///
  /// A local foot motion window corroborates each accepted body cycle.
  void _updateReferenceCycle(
    JumpPoseSample sample, {
    required bool cameraMotionGuarded,
  }) {
    if (!_usesReferenceCycle(sample)) {
      _referenceDecision = 'missing_full_body_inputs';
      return;
    }
    _referenceEvaluated = true;
    _referenceDecision = 'no_phase_change';

    final coreY = _referenceCoreYFor(sample);
    final previousCoreY = _previousReferenceCoreY;
    _previousReferenceCoreY = coreY;
    _lastReferenceCoreY = coreY;

    _referenceCoreHistory.add(coreY);
    if (_referenceCoreHistory.length > referenceRebaseSampleCount * 3) {
      _referenceCoreHistory.removeAt(0);
    }

    // A count can finish on a high pose that only looks like a landing
    // because the previous reference was already too high. Rebuild the next
    // reference from a short local window instead of latching that frame.
    if (_referenceNeedsStableRebase) {
      _referenceBaselineSamples.add(coreY);
      if (_referenceBaselineSamples.length < referenceRebaseSampleCount) {
        _lastReferenceLift = 0.0;
        _setReferenceDecision('等待参考姿态稳定，重建基线');
        return;
      }
      final baseline = _percentile(_referenceBaselineSamples, 0.75);
      _referenceCoreY = baseline;
      _previousReferenceCoreY = coreY;
      _referencePhase = _ReferenceCyclePhase.ready;
      _referenceNeedsStableRebase = false;
      _referenceBaselineSamples.clear();
      _referenceCoreHistory
        ..clear()
        ..add(coreY);
      _referenceAirborneAt = null;
      _referencePeakLift = 0.0;
      _referenceUpStreak = 0;
      _referenceDownStreak = 0;
      _referenceReturnStreak = 0;
      _referenceSawCoordinatedLift = false;
      _lastReferenceLift = 0.0;
      _setReferenceDecision('参考姿态稳定，完成基线重建');
      return;
    }

    if (_referenceCoreY == null) {
      _referenceCoreY = coreY;
      _referencePhase = _ReferenceCyclePhase.ready;
      _lastReferenceLift = 0.0;
      _setReferenceDecision('建立起跳前参考姿态');
      return;
    }

    final normalTakeoffThreshold = math.max(
      0.008,
      sample.bodySpan * referenceTakeoffRatio,
    );
    // Recover small real hops when both feet and several upper-body groups
    // rise together. Do not relax the reference threshold for gait, camera
    // shake, or when the floor hasn't been calibrated.
    final footThreshold = math.max(0.004, sample.bodySpan * 0.010);
    final smallHopEvidence =
        !_walkingLock &&
        !cameraMotionGuarded &&
        _groundLeftY != null &&
        _groundRightY != null &&
        sample.leftFootY != null &&
        sample.rightFootY != null &&
        _groundLeftY! - sample.leftFootY! >= footThreshold &&
        _groundRightY! - sample.rightFootY! >= footThreshold &&
        _lastMotionUpGroups >= 4 &&
        _lastMotionActiveGroupCount >= 4 &&
        _lastMotionScore >= 0.006;
    final takeoffThreshold = smallHopEvidence
        ? math.min(
            normalTakeoffThreshold,
            math.max(0.005, sample.bodySpan * 0.014),
          )
        : normalTakeoffThreshold;
    final returnTolerance = math.min(
      math.max(0.018, sample.bodySpan * referenceReturnToleranceRatio),
      0.045,
    );
    final lift = _referenceCoreY! - coreY;
    final movingUp =
        _lastMotionUpGroups >= 2 &&
        (_lastMotionDirection == -1 ||
            _lastMotionUpGroups > _lastMotionDownGroups) &&
        _lastMotionScore >= 0.0015;
    final movingDown =
        _lastMotionDownGroups >= 2 &&
        (_lastMotionDirection == 1 ||
            _lastMotionDownGroups > _lastMotionUpGroups) &&
        _lastMotionScore >= 0.0015;
    final movedDownFromPrevious =
        previousCoreY != null && coreY > previousCoreY;

    _lastReferenceLift = lift;
    _lastReferenceTakeoffThreshold = takeoffThreshold;
    _lastReferenceReturnTolerance = returnTolerance;

    if (movingUp) {
      _referenceUpStreak++;
    } else if (_referencePhase == _ReferenceCyclePhase.ready &&
        lift >= takeoffThreshold) {
      // The pose stream can hold the apex for one or more frames. Preserve
      // the upward onset while the body remains above the takeoff band so a
      // valid jump is not lost just because velocity is momentarily zero.
      _referenceUpStreak++;
      _referenceDownStreak = 0;
    } else if (_referencePhase == _ReferenceCyclePhase.ready) {
      _referenceUpStreak = 0;
    }
    if (movingDown) {
      _referenceDownStreak++;
    } else if (_referencePhase != _ReferenceCyclePhase.returning) {
      _referenceDownStreak = 0;
    }

    if (_referencePhase == _ReferenceCyclePhase.collecting) {
      _referencePhase = _ReferenceCyclePhase.ready;
    }

    if (_referencePhase == _ReferenceCyclePhase.ready) {
      if (_maybeRecoverStaleReference(
        coreY,
        sample.bodySpan,
        cameraMotionGuarded: cameraMotionGuarded,
      )) {
        _lastReferenceLift = 0.0;
        _setReferenceDecision('参考姿态偏高，已恢复基线');
        return;
      }
      // Follow slow posture/camera drift only while the person is quiet. Once
      // upward evidence starts, the reference is latched until the cycle ends.
      if (!movingUp && !_lastMotionActive && _lastMotionScore < 0.006) {
        _referenceCoreY = _referenceCoreY! + (coreY - _referenceCoreY!) * 0.08;
      }
      if (lift >= takeoffThreshold) {
        // Keep the first frame that reaches the takeoff band. This makes the
        // duration check measure the whole airborne candidate, including a
        // frame held at the apex, instead of starting at the second frame.
        _referenceAirborneAt ??= sample.timestamp;
      } else if (lift < takeoffThreshold * 0.7) {
        _referenceAirborneAt = null;
      }
      if (lift >= takeoffThreshold && _referenceUpStreak >= 2) {
        _referencePhase = _ReferenceCyclePhase.airborne;
        _referenceAirborneAt ??= sample.timestamp;
        _referencePeakLift = lift;
        _referenceReturnStreak = 0;
        _referenceSawCoordinatedLift = true;
        _setReferenceDecision('参考姿态检测到整体起跳');
      }
      return;
    }

    _referencePeakLift = math.max(_referencePeakLift, lift);
    if (movingUp || lift >= takeoffThreshold * 0.75) {
      _referenceSawCoordinatedLift = true;
    }

    final airborneAt = _referenceAirborneAt;
    if (airborneAt != null &&
        sample.timestamp - airborneAt >= maxAirborneDuration) {
      _setReferenceDecision('参考姿态周期超时，重新建立基线');
      _resetReferenceCycle(rebuildBaseline: true, baselineSeed: coreY);
      return;
    }

    if (_referencePhase == _ReferenceCyclePhase.airborne &&
        movingDown &&
        (movedDownFromPrevious || _referenceDownStreak >= 2)) {
      _referencePhase = _ReferenceCyclePhase.returning;
      _referenceReturnStreak = 0;
      _setReferenceDecision('参考姿态检测到回落');
    }

    if (_referencePhase != _ReferenceCyclePhase.returning) return;

    if (lift.abs() <= returnTolerance) {
      _referenceReturnStreak++;
    } else {
      _referenceReturnStreak = 0;
    }
    if (_referenceReturnStreak < referenceLandingConfirmFrames) {
      _setReferenceDecision('回到参考姿态，确认落地');
      return;
    }

    final durationValid =
        airborneAt != null &&
        sample.timestamp - airborneAt >= minAirborneDuration &&
        sample.timestamp - airborneAt <= const Duration(milliseconds: 900);
    _lastFootEvidenceRange = _footEvidenceMotion();
    final leftValues = _footEvidence.map((p) => p.left);
    final rightValues = _footEvidence.map((p) => p.right);
    final leftRange = _footEvidence.length < 2
        ? 0.0
        : leftValues.reduce(math.max) - leftValues.reduce(math.min);
    final rightRange = _footEvidence.length < 2
        ? 0.0
        : rightValues.reduce(math.max) - rightValues.reduce(math.min);
    final smallBilateralHop =
        _footEvidence.length >= 3 &&
        leftRange >= 0.006 &&
        rightRange >= 0.006 &&
        (leftRange - rightRange).abs() <= 0.001 &&
        (_footEvidence.first.left - _footEvidence.last.left).abs() <= 0.002 &&
        (_footEvidence.first.right - _footEvidence.last.right).abs() <= 0.002;
    final footEvidenceValid =
        _footEvidence.length >= 2 &&
        (_lastFootEvidenceRange >= 0.014 || smallBilateralHop);
    final cameraBlocked = cameraMotionGuarded || _isCameraJittering();
    if (!_referenceSawCoordinatedLift) {
      _setReferenceDecision('整体起跳证据不足');
    } else if (cameraBlocked) {
      _setReferenceDecision('手机姿态不稳定，暂停参考周期计数');
    } else if (_walkingLock &&
        !_shouldOverrideWalkingLockForReferenceCycle(sample)) {
      _setReferenceDecision('检测到走动，暂停参考周期计数');
    } else if (!_countingEnabled) {
      _setReferenceDecision('计数未开启');
    } else if (!durationValid) {
      _setReferenceDecision('参考周期时间异常');
    } else if (!footEvidenceValid ||
        (state.totalJumps == 0 &&
            _lastFootEvidenceRange < 0.025 &&
            !smallBilateralHop)) {
      _setReferenceDecision('参考周期缺少脚部动作证据');
    } else {
      final accepted = _submitJumpCandidate(
        JumpEvent(
          kind: JumpEventKind.body,
          start: airborneAt,
          end: sample.timestamp,
        ),
        source: 'reference',
      );
      if (accepted && _walkingLock) {
        _walkingLock = false;
        _walkingLockUntil = null;
      }
      _setReferenceDecision(
        accepted ? '参考姿态回落，计数 +1' : '参考候选合并或过滤:$_lastEventDecision',
      );
    }
    _resetReferenceCycle(rebuildBaseline: true, baselineSeed: coreY);
  }

  bool _maybeRecoverStaleReference(
    double coreY,
    double bodySpan, {
    required bool cameraMotionGuarded,
  }) {
    final reference = _referenceCoreY;
    if (reference == null || _referenceCoreHistory.length < 6) {
      return false;
    }
    final candidate = _percentile(_referenceCoreHistory, 0.75);
    final requiredDelta = math.max(0.04, bodySpan * referenceRebaseDeltaRatio);
    final delta = candidate - reference;
    final nearCandidateCount = _referenceCoreHistory
        .where((value) => value >= reference + requiredDelta * 0.55)
        .length;
    final originalRecovery =
        delta >= requiredDelta &&
        coreY >= reference + requiredDelta * 0.55 &&
        nearCandidateCount >= 3;
    // A smaller shift is only accepted when a full recent window consistently
    // supports it and no takeoff, walking or camera-guard is in progress.
    final smallDelta = math.max(0.022, bodySpan * 0.06);
    final smallVotes = _referenceCoreHistory
        .where((value) => value >= reference + smallDelta * 0.55)
        .length;
    final sustainedRecovery =
        !cameraMotionGuarded &&
        !_walkingLock &&
        _referenceAirborneAt == null &&
        _referenceCoreHistory.length >= 10 &&
        smallVotes >= 8 &&
        delta >= smallDelta &&
        coreY >= reference + smallDelta * 0.55;
    if (!originalRecovery && !sustainedRecovery) return false;

    _referenceCoreY = candidate;
    _previousReferenceCoreY = coreY;
    _referenceCoreHistory
      ..clear()
      ..add(coreY);
    _referenceAirborneAt = null;
    _referencePeakLift = 0.0;
    _referenceUpStreak = 0;
    _referenceDownStreak = 0;
    _referenceReturnStreak = 0;
    _referenceSawCoordinatedLift = false;
    return true;
  }

  double _referenceCoreYFor(JumpPoseSample sample) {
    final torso = <double>[];
    if (sample.shoulderY != null) torso.add(sample.shoulderY!);
    if (sample.hipY != null) torso.add(sample.hipY!);
    if (torso.isNotEmpty) {
      return torso.reduce((a, b) => a + b) / torso.length;
    }
    return sample.centerY;
  }

  void _resetReferenceCycle({
    double? seed,
    bool rebuildBaseline = false,
    double? baselineSeed,
  }) {
    _referenceCoreY = seed;
    _previousReferenceCoreY = seed;
    _referenceAirborneAt = null;
    _referenceBaselineSamples.clear();
    _referenceCoreHistory.clear();
    _referenceNeedsStableRebase = rebuildBaseline;
    if (baselineSeed != null) {
      _referenceBaselineSamples.add(baselineSeed);
      _referenceCoreHistory.add(baselineSeed);
    }
    _referencePhase = seed == null
        ? _ReferenceCyclePhase.collecting
        : _ReferenceCyclePhase.ready;
    _referencePeakLift = 0.0;
    _referenceUpStreak = 0;
    _referenceDownStreak = 0;
    _referenceReturnStreak = 0;
    _referenceSawCoordinatedLift = false;
    _lastReferenceCoreY = seed ?? 0.0;
    _lastReferenceLift = 0.0;
    _lastReferenceTakeoffThreshold = 0.0;
    _lastReferenceReturnTolerance = 0.0;
  }

  bool _hasReferenceCycleEvidence() {
    return _referencePhase == _ReferenceCyclePhase.airborne ||
        _referencePhase == _ReferenceCyclePhase.returning;
  }

  bool _shouldOverrideWalkingLockForReferenceCycle(JumpPoseSample sample) {
    if (_referencePhase != _ReferenceCyclePhase.returning ||
        !_referenceSawCoordinatedLift) {
      return false;
    }
    final strongLift = math.max(
      0.025,
      sample.bodySpan * referenceStrongJumpLiftRatio,
    );
    return _referencePeakLift >= strongLift;
  }

  void _resetAlternatingCycle() {
    _alternatingSupport = 0;
    _alternatingTakeoffAt = null;
    _alternatingSupportAt = null;
    _alternatingDirectSwitch = false;
    _alternatingTorsoBaseline = null;
    _alternatingBodyLift = false;
    _alternatingPeakTorsoLift = 0;
    _alternatingLastSampleAt = null;
    _alternatingLeft.reset();
    _alternatingRight.reset();
  }

  void _resetLockedAlternatingProof() {
    _lockedAlternatingProof = 0;
    _lockedAlternatingFoot = 0;
    _lockedAlternatingAt = null;
    _lockedAlternatingSawAirborne = false;
  }

  void _updateAlternatingFoot(
    _AlternatingFootState foot, {
    required double clearance,
    required double contact,
    required double lifted,
    required double? ankle,
    required double? knee,
    required double hip,
    required bool updateBaseline,
  }) {
    foot.clearance = clearance;
    if (clearance <= contact) {
      foot.phase = _FootPhase.grounded;
      if (updateBaseline) {
        if (ankle != null) foot.ankleHipBaseline = ankle - hip;
        if (knee != null) foot.kneeHipBaseline = knee - hip;
      }
    } else if (clearance >= lifted) {
      foot.phase = _FootPhase.lifted;
    }
    if (ankle != null && foot.ankleHipBaseline != null) {
      foot.ankleHipLift = math.max(
        foot.ankleHipLift,
        foot.ankleHipBaseline! - (ankle - hip),
      );
    }
    if (knee != null && foot.kneeHipBaseline != null) {
      foot.kneeHipLift = math.max(
        foot.kneeHipLift,
        foot.kneeHipBaseline! - (knee - hip),
      );
    }
  }

  void _updateAlternatingCycle(
    JumpPoseSample sample, {
    required bool cameraMotionGuarded,
  }) {
    _alternatingEvaluated = true;
    if (!requireFullBodyForCounting ||
        !_hasMultiPartInputs(sample) ||
        !_looksLikeFullBody(sample) ||
        _groundLeftY == null ||
        _groundRightY == null ||
        cameraMotionGuarded ||
        _isCameraJittering() ||
        !_countingEnabled) {
      _resetLockedAlternatingProof();
      _resetAlternatingCycle();
      _alternatingDecision = cameraMotionGuarded
          ? 'camera_guard'
          : 'unavailable';
      return;
    }
    final lastSample = _alternatingLastSampleAt;
    if (lastSample != null &&
        (sample.timestamp <= lastSample ||
            sample.timestamp - lastSample > maxTransientPoseGap)) {
      _resetAlternatingCycle();
      _resetLockedAlternatingProof();
      _alternatingDecision = 'sample_gap_reset';
    }
    _alternatingLastSampleAt = sample.timestamp;
    final left = _groundLeftY! - sample.leftFootY!;
    final right = _groundRightY! - sample.rightFootY!;
    // Small alternating hops in the camera occupy only a few normalized
    // pixels. Keep hysteresis and validate the cycle with torso and joint
    // evidence rather than requiring a large visible foot clearance.
    final contact = math.max(0.004, sample.bodySpan * 0.010);
    final lifted = math.max(0.007, sample.bodySpan * 0.018);
    final torso = _referenceCoreYFor(sample);
    _updateAlternatingFoot(
      _alternatingLeft,
      clearance: left,
      contact: contact,
      lifted: lifted,
      ankle: sample.leftAnkleY,
      knee: sample.leftKneeY,
      hip: sample.hipY!,
      updateBaseline: _alternatingTakeoffAt == null,
    );
    _updateAlternatingFoot(
      _alternatingRight,
      clearance: right,
      contact: contact,
      lifted: lifted,
      ankle: sample.rightAnkleY,
      knee: sample.rightKneeY,
      hip: sample.hipY!,
      updateBaseline: _alternatingTakeoffAt == null,
    );
    if (_alternatingTakeoffAt != null &&
        sample.timestamp - _alternatingTakeoffAt! >
            const Duration(milliseconds: 900)) {
      _resetAlternatingCycle();
      _alternatingDecision = 'takeoff_timeout';
      return;
    }
    if (_alternatingSupport == 0) {
      if (left <= contact && right >= lifted) {
        _alternatingSupport = 1;
      } else if (right <= contact && left >= lifted) {
        _alternatingSupport = 2;
      }
      if (_alternatingSupport != 0) {
        _alternatingTorsoBaseline = torso;
        _alternatingSupportAt = sample.timestamp;
        _alternatingDecision = 'support_acquired';
      } else {
        _alternatingDecision = 'waiting_support';
      }
      return;
    }
    final supportLift = _alternatingSupport == 1 ? left : right;
    final otherLift = _alternatingSupport == 1 ? right : left;
    // A brief airborne phase can fall between camera frames. Keep the
    // support-onset baseline and require real torso and joint movement when
    // accepting a direct change of supporting foot.
    _alternatingPeakTorsoLift = math.max(
      _alternatingPeakTorsoLift,
      _alternatingTorsoBaseline! - torso,
    );
    if (_alternatingSupportAt != null &&
        sample.timestamp - _alternatingSupportAt! >
            const Duration(milliseconds: 900) &&
        _alternatingTakeoffAt == null) {
      _resetAlternatingCycle();
      _alternatingDecision = 'support_timeout';
      return;
    }
    if (_alternatingTakeoffAt == null) {
      if (supportLift >= lifted && otherLift >= lifted) {
        _alternatingTakeoffAt = sample.timestamp;
        _alternatingDecision = 'takeoff';
      } else if (supportLift <= contact && otherLift >= lifted) {
        _alternatingTorsoBaseline = math.max(_alternatingTorsoBaseline!, torso);
        _alternatingDecision = 'waiting_takeoff';
      } else if (otherLift <= contact && supportLift >= lifted) {
        _alternatingTakeoffAt = _alternatingSupportAt;
        _alternatingDirectSwitch = true;
        _alternatingDecision = 'direct_support_switch';
      } else if (otherLift <= contact && supportLift <= contact) {
        // A brief double-contact frame does not prove that the old support
        // changed. Keep the bounded support window and wait for the next
        // movement; the existing support timeout still clears stale state.
        _alternatingDecision = 'waiting_double_contact';
      } else if (otherLift <= contact) {
        _resetAlternatingCycle();
        _alternatingDecision = 'support_changed_without_takeoff';
      }
    }
    if (_alternatingTakeoffAt == null) return;
    _alternatingPeakTorsoLift = math.max(
      _alternatingPeakTorsoLift,
      _alternatingTorsoBaseline! - torso,
    );
    if (_alternatingPeakTorsoLift >= math.max(0.004, sample.bodySpan * 0.011)) {
      _alternatingBodyLift = true;
    }
    if (supportLift <= contact || otherLift <= contact) {
      final started = _alternatingTakeoffAt!;
      final landingFoot = left <= contact && right > contact
          ? 1
          : right <= contact && left > contact
          ? 2
          : 0;
      final prior = _lastAlternatingLandingAt;
      final cadence = prior == null ? null : sample.timestamp - prior;
      final durationValid = sample.timestamp - started >= minAirborneDuration;
      final supportFoot = _alternatingSupport == 1
          ? _alternatingLeft
          : _alternatingRight;
      final relativeAvailable =
          supportFoot.ankleHipBaseline != null ||
          supportFoot.kneeHipBaseline != null;
      final relativeLift = math.max(
        supportFoot.ankleHipLift,
        supportFoot.kneeHipLift,
      );
      final relativeValid =
          !relativeAvailable ||
          relativeLift >= sample.bodySpan * 0.004 ||
          _alternatingPeakTorsoLift >= sample.bodySpan * 0.025;
      // A direct foot switch has no observed airborne frame. Demand stronger
      // torso evidence and real joint-relative lift to avoid counting steps.
      final directSwitchValid =
          !_alternatingDirectSwitch ||
          (relativeAvailable &&
              relativeLift >= sample.bodySpan * 0.008 &&
              _alternatingPeakTorsoLift >=
                  math.max(0.006, sample.bodySpan * 0.016));
      final validMotion =
          _alternatingBodyLift &&
          durationValid &&
          relativeValid &&
          directSwitchValid &&
          landingFoot != 0;
      var recoveredWalkingLock = false;
      if (!_walkingLock) {
        _resetLockedAlternatingProof();
      } else if (validMotion && sample.lowerBodyOffset.abs() < 0.20) {
        final previous = _lockedAlternatingAt;
        final gap = previous == null ? null : sample.timestamp - previous;
        final alternating =
            gap != null &&
            gap >= const Duration(milliseconds: 160) &&
            gap <= const Duration(milliseconds: 750) &&
            _lockedAlternatingFoot != _alternatingSupport;
        if (!alternating) {
          _lockedAlternatingProof = 0;
          _lockedAlternatingSawAirborne = false;
        }
        _lockedAlternatingProof++;
        _lockedAlternatingFoot = _alternatingSupport;
        _lockedAlternatingAt = sample.timestamp;
        _lockedAlternatingSawAirborne |= !_alternatingDirectSwitch;
        // Airborne frames can be missed at camera frame rate. Direct switches
        // already require both torso and joint-relative motion above; require
        // an extra alternating cycle before using them to recover.
        if (_lockedAlternatingProof >=
            (_lockedAlternatingSawAirborne ? 3 : 4)) {
          _walkingLock = false;
          _walkingLockUntil = null;
          _walkingAlternations = 0;
          _previousUnilateralState = 0;
          _offsetAlternations = 0;
          _previousOffsetSign = 0;
          recoveredWalkingLock = true;
        }
      } else {
        _resetLockedAlternatingProof();
      }
      final reason = !_alternatingBodyLift
          ? 'no_torso_lift'
          : !durationValid
          ? 'airtime_short'
          : _walkingLock
          ? 'walking_lock'
          : 'counted';
      var finalReason = reason == 'counted' && !relativeValid
          ? 'no_leg_relative_lift'
          : reason == 'counted' && !directSwitchValid
          ? 'direct_switch_evidence_low'
          : reason;
      if (finalReason == 'counted') {
        final kind = _alternatingSupport == 1
            ? JumpEventKind.left
            : JumpEventKind.right;
        final accepted = _submitJumpCandidate(
          JumpEvent(kind: kind, start: started, end: sample.timestamp),
          source: 'alternating',
        );
        if (!accepted) finalReason = _lastEventReason;
      }
      _alternatingLastEvent =
          'reason:$finalReason,support:$_alternatingSupport,hopFoot:${_alternatingSupport == 1 ? "left" : "right"},landing:$landingFoot,airMs:${(sample.timestamp - started).inMilliseconds},torso:${_formatDiagnostic(_alternatingPeakTorsoLift)},relative:${_formatDiagnostic(relativeLift)},relativeAvailable:$relativeAvailable,direct:$_alternatingDirectSwitch,interval:${cadence?.inMilliseconds ?? -1},lockRecovered:$recoveredWalkingLock';
      if (finalReason == 'counted') {
        _lastDecision = '交替跳落地，计数 +1';
        if (landingFoot != 0 &&
            _lastAlternatingLandingFoot != 0 &&
            landingFoot != _lastAlternatingLandingFoot &&
            cadence != null &&
            cadence <= maxJumpInterval) {
          _alternatingTransitions++;
        } else if (cadence == null || cadence > maxJumpInterval) {
          _alternatingTransitions = 0;
        }
        _lastAlternatingLandingAt = sample.timestamp;
        _lastAlternatingLandingFoot = landingFoot;
        if (recoveredWalkingLock) _alternatingTransitions = 1;
      }
      final rearmSupport =
          landingFoot != 0 &&
          (finalReason == 'counted' ||
              finalReason == 'merged_with_body' ||
              finalReason == 'simultaneous_feet' ||
              (finalReason == 'duplicate_same_source' && validMotion) ||
              finalReason == 'interval_short' ||
              (finalReason == 'walking_lock' && validMotion));
      _resetAlternatingCycle();
      if (rearmSupport) {
        // This landing is simultaneously the next foot's support frame.
        // Preserve it so continuous left-right hops are not paired together.
        _alternatingSupport = landingFoot;
        _alternatingSupportAt = sample.timestamp;
        _alternatingLastSampleAt = sample.timestamp;
        _alternatingTorsoBaseline = torso;
        final foot = landingFoot == 1 ? _alternatingLeft : _alternatingRight;
        _updateAlternatingFoot(
          foot,
          clearance: landingFoot == 1 ? left : right,
          contact: contact,
          lifted: lifted,
          ankle: landingFoot == 1 ? sample.leftAnkleY : sample.rightAnkleY,
          knee: landingFoot == 1 ? sample.leftKneeY : sample.rightKneeY,
          hip: sample.hipY!,
          updateBaseline: true,
        );
      }
      _alternatingDecision = finalReason;
    }
  }

  void _resetIndependentFootCycles() {
    _independentLeft.reset();
    _independentRight.reset();
  }

  void _updateIndependentFootCycles(
    JumpPoseSample sample, {
    required bool cameraMotionGuarded,
  }) {
    if (!requireFullBodyForCounting ||
        !_countingEnabled ||
        cameraMotionGuarded ||
        _isCameraJittering() ||
        !_hasMultiPartInputs(sample) ||
        !_looksLikeFullBody(sample) ||
        _groundLeftY == null ||
        _groundRightY == null) {
      _resetIndependentFootCycles();
      return;
    }
    _updateIndependentFoot(
      _independentLeft,
      sample,
      left: true,
      shadow: _walkingLock,
    );
    _updateIndependentFoot(
      _independentRight,
      sample,
      left: false,
      shadow: _walkingLock,
    );
  }

  void _updateIndependentFoot(
    _IndependentFootCycle foot,
    JumpPoseSample sample, {
    required bool left,
    required bool shadow,
  }) {
    final previous = foot.lastFrame;
    if (previous != null &&
        (sample.timestamp <= previous ||
            sample.timestamp - previous > maxTransientPoseGap)) {
      foot.reset();
    }
    foot.lastFrame = sample.timestamp;
    final y = left ? sample.leftFootY! : sample.rightFootY!;
    final floor = left ? _groundLeftY! : _groundRightY!;
    final ankle = left ? sample.leftAnkleY : sample.rightAnkleY;
    final knee = left ? sample.leftKneeY : sample.rightKneeY;
    final hip = sample.hipY!;
    final torso = _referenceCoreYFor(sample);
    final clearance = floor - y;
    final otherClearance = left
        ? _groundRightY! - sample.rightFootY!
        : _groundLeftY! - sample.leftFootY!;
    final contact = math.max(0.004, sample.bodySpan * 0.010);
    final lift = math.max(0.007, sample.bodySpan * 0.018);
    if (clearance <= contact) {
      final started = foot.started;
      if (started != null) {
        final timeValid =
            sample.timestamp - started >= minAirborneDuration &&
            sample.timestamp - started <= const Duration(milliseconds: 900);
        final observedValid =
            timeValid &&
            foot.peakClearance >= math.max(0.018, sample.bodySpan * 0.05) &&
            foot.peakRelative >= math.max(0.025, sample.bodySpan * 0.07) &&
            sample.lowerBodyOffset.abs() < 0.20;
        _observeFootCycle(
          sample.timestamp,
          left ? 1 : 2,
          observedValid,
          independentMotion:
              foot.peakTorso >= math.max(0.004, sample.bodySpan * 0.011) ||
              foot.peakOtherClearance >=
                  math.max(0.003, sample.bodySpan * 0.008),
        );
        final observedRhythm =
            observedValid &&
            _observedFootSide == (left ? 1 : 2) &&
            _hasObservedFootRhythm(sample.timestamp);
        final singleFootRhythm =
            (_hasVerifiedAlternatingRhythm(sample.timestamp) ||
                observedRhythm) &&
            foot.peakRelative >= math.max(0.015, sample.bodySpan * 0.04);
        final motionValid =
            (foot.peakTorso >= math.max(0.004, sample.bodySpan * 0.011) ||
                (observedRhythm && observedValid)) &&
            (foot.peakRelative >= sample.bodySpan * 0.004 ||
                foot.peakTorso >= sample.bodySpan * 0.025) &&
            (foot.peakOtherClearance >=
                    math.max(0.003, sample.bodySpan * 0.008) ||
                singleFootRhythm);
        final torsoThreshold = math.max(0.004, sample.bodySpan * 0.011);
        final otherThreshold = math.max(0.003, sample.bodySpan * 0.008);
        final rejectedSupportEvidence =
            _alternatingDecision == 'no_leg_relative_lift' ||
            _alternatingDecision == 'direct_switch_evidence_low' ||
            _alternatingDecision == 'no_torso_lift' ||
            _alternatingDecision == 'startup_short' ||
            _alternatingDecision == 'walking_lock';
        if (shadow && observedRhythm && observedValid) {
          _walkingLock = false;
          _walkingLockUntil = null;
          _walkingAlternations = 0;
          _previousUnilateralState = 0;
        }
        if (_walkingLock) {
          foot.decision = 'walking_shadow';
        } else if (timeValid &&
            motionValid &&
            foot.peakClearance >= lift &&
            (!rejectedSupportEvidence || observedRhythm)) {
          final accepted = _submitJumpCandidate(
            JumpEvent(
              kind: left ? JumpEventKind.left : JumpEventKind.right,
              start: started,
              end: sample.timestamp,
            ),
            source: observedRhythm ? 'foot_observed' : 'foot_cycle',
          );
          foot.decision = accepted ? 'counted' : _lastEventDecision;
        } else {
          foot.decision = 'evidence_low';
        }
        final detail =
            'start:${started.inMilliseconds},end:${sample.timestamp.inMilliseconds},ms:${(sample.timestamp - started).inMilliseconds},result:${foot.decision},torso:${_formatDiagnostic(foot.peakTorso)},torsoMin:${_formatDiagnostic(torsoThreshold)},rel:${_formatDiagnostic(foot.peakRelative)},lift:${_formatDiagnostic(foot.peakClearance)},liftMin:${_formatDiagnostic(lift)},other:${_formatDiagnostic(foot.peakOtherClearance)},otherMin:${_formatDiagnostic(otherThreshold)},singleRhythm:$singleFootRhythm,observedRhythm:$observedRhythm,observedCycles:$_observedFootCycles,span:${_formatDiagnostic(sample.bodySpan)},timeOk:$timeValid,motionOk:$motionValid,altBlock:$rejectedSupportEvidence';
        if (left) {
          _lastLeftFootCycle = detail;
        } else {
          _lastRightFootCycle = detail;
        }
        _footCycleSequence++;
      } else {
        foot.decision = 'contact';
      }
      foot.armed = true;
      foot.started = null;
      foot.torsoBaseline = torso;
      foot.ankleHipBaseline = ankle == null ? null : ankle - hip;
      foot.kneeHipBaseline = knee == null ? null : knee - hip;
      foot.peakTorso = 0;
      foot.peakRelative = 0;
      foot.peakClearance = 0;
      foot.peakOtherClearance = 0;
      return;
    }
    if (!foot.armed) {
      foot.decision = 'waiting_contact';
      return;
    }
    if (clearance >= lift) foot.started ??= sample.timestamp;
    if (foot.started == null) return;
    if (sample.timestamp - foot.started! > maxAirborneDuration) {
      foot.reset();
      foot.decision = 'timeout';
      return;
    }
    foot.peakClearance = math.max(foot.peakClearance, clearance);
    foot.peakOtherClearance = math.max(foot.peakOtherClearance, otherClearance);
    foot.peakTorso = math.max(foot.peakTorso, foot.torsoBaseline! - torso);
    if (ankle != null && foot.ankleHipBaseline != null) {
      foot.peakRelative = math.max(
        foot.peakRelative,
        foot.ankleHipBaseline! - (ankle - hip),
      );
    }
    if (knee != null && foot.kneeHipBaseline != null) {
      foot.peakRelative = math.max(
        foot.peakRelative,
        foot.kneeHipBaseline! - (knee - hip),
      );
    }
    foot.decision = 'in_flight';
  }

  bool _tryCalibrateGroundDuringMotion(JumpPoseSample sample) {
    if (!requireFullBodyForCounting ||
        !_countingEnabled ||
        _walkingLock ||
        _externalCameraShaking ||
        isBodyDrifting ||
        !_hasMultiPartInputs(sample) ||
        !_looksLikeFullBody(sample)) {
      _motionGroundSamples.clear();
      return false;
    }
    if (_motionGroundSamples.isNotEmpty &&
        (sample.timestamp <= _motionGroundSamples.last.timestamp ||
            sample.timestamp - _motionGroundSamples.last.timestamp >
                maxTransientPoseGap)) {
      _motionGroundSamples.clear();
    }
    _motionGroundSamples.add(
      _MotionGroundSample(
        sample.timestamp,
        sample.leftFootY!,
        sample.rightFootY!,
      ),
    );
    if (_motionGroundSamples.length > 36) _motionGroundSamples.removeAt(0);
    if (_motionGroundSamples.length < 18 ||
        sample.timestamp - _motionGroundSamples.first.timestamp <
            const Duration(milliseconds: 600)) {
      return false;
    }
    final left = _motionGroundSamples.map((x) => x.left).toList();
    final right = _motionGroundSamples.map((x) => x.right).toList();
    final leftFloor = _percentile(left, 0.85);
    final rightFloor = _percentile(right, 0.85);
    // One mistracked landmark must not establish the floor by itself.
    final tolerance = math.max(0.006, sample.bodySpan * 0.018);
    if (left.where((v) => v >= leftFloor - tolerance).length < 3 ||
        right.where((v) => v >= rightFloor - tolerance).length < 3) {
      return false;
    }
    _groundLeftY = leftFloor;
    _groundRightY = rightFloor;
    _groundCalibrationSequence++;
    _groundCalibrationDecision = 'calibrated_motion_window';
    _recentLeftFootSamples
      ..clear()
      ..add(leftFloor);
    _recentRightFootSamples
      ..clear()
      ..add(rightFloor);
    _groundedHeadY = sample.headY;
    _groundedHipY = sample.hipY;
    _groundedKneeY = sample.kneeY;
    _motionGroundSamples.clear();
    return true;
  }

  /// Rebuild a stale floor only after both independently moving feet remain
  /// away from it for a full reliable window. Never use one airborne frame.
  bool _tryRebaseStaleGround(JumpPoseSample sample) {
    if (!_countingEnabled ||
        !requireFullBodyForCounting ||
        _walkingLock ||
        _externalCameraShaking ||
        isBodyDrifting ||
        !_hasMultiPartInputs(sample) ||
        !_looksLikeFullBody(sample) ||
        _groundLeftY == null ||
        _groundRightY == null) {
      _staleGroundSamples.clear();
      return false;
    }
    final gap = math.max(0.025, sample.bodySpan * 0.05);
    // Start on a joint discrepancy, then keep the window even if an
    // occasional frame comes close to the old floor. The percentile checks
    // below require the discrepancy to persist across most of the window.
    if (_staleGroundSamples.isEmpty &&
        (_groundLeftY! - sample.leftFootY! < gap ||
            _groundRightY! - sample.rightFootY! < gap)) {
      return false;
    }
    if (_staleGroundSamples.isNotEmpty &&
        (sample.timestamp <= _staleGroundSamples.last.timestamp ||
            sample.timestamp - _staleGroundSamples.last.timestamp >
                maxTransientPoseGap)) {
      _staleGroundSamples.clear();
    }
    _staleGroundSamples.add(
      _MotionGroundSample(
        sample.timestamp,
        sample.leftFootY!,
        sample.rightFootY!,
      ),
    );
    if (_staleGroundSamples.length > 48) _staleGroundSamples.removeAt(0);
    if (_staleGroundSamples.length < 24 ||
        sample.timestamp - _staleGroundSamples.first.timestamp <
            const Duration(milliseconds: 900)) {
      return false;
    }
    final left = _staleGroundSamples.map((s) => s.left).toList();
    final right = _staleGroundSamples.map((s) => s.right).toList();
    final leftFloor = _percentile(left, 0.85);
    final rightFloor = _percentile(right, 0.85);
    final variation = math.max(0.009, sample.bodySpan * 0.02);
    final tolerance = math.max(0.006, sample.bodySpan * 0.018);
    if (left.reduce(math.max) - left.reduce(math.min) < variation ||
        right.reduce(math.max) - right.reduce(math.min) < variation ||
        left.where((v) => v >= leftFloor - tolerance).length < 4 ||
        right.where((v) => v >= rightFloor - tolerance).length < 4 ||
        _groundLeftY! - leftFloor < gap ||
        _groundRightY! - rightFloor < gap) {
      return false;
    }
    _groundLeftY = leftFloor;
    _groundRightY = rightFloor;
    _groundCalibrationSequence++;
    _groundCalibrationDecision = 'rebased_stale_motion';
    _groundResetReason = 'stale_floor';
    _groundResetSequence++;
    _recentLeftFootSamples
      ..clear()
      ..add(leftFloor);
    _recentRightFootSamples
      ..clear()
      ..add(rightFloor);
    _staleGroundSamples.clear();
    _resetIndependentFootCycles();
    _resetAlternatingCycle();
    _airborneAt = null;
    _resetJumpBodyLift();
    _groundedHeadY = sample.headY;
    _groundedHipY = sample.hipY;
    _groundedKneeY = sample.kneeY;
    return true;
  }

  bool _updateGroundCycle(
    JumpPoseSample sample, {
    required bool suppressCounting,
  }) {
    final leftY = sample.leftFootY!;
    final rightY = sample.rightFootY!;
    if (_groundLeftY == null || _groundRightY == null) {
      if (_tryCalibrateGroundDuringMotion(sample)) return false;
      // Do not calibrate the contact floor while the person is already moving
      // upward. Otherwise the first jump can become the new "ground".
      if (_lastMotionActive && _lastMotionScore > 0.012) {
        _groundCalibrationDecision = 'cleared_motion';
        _groundMotionClearCount++;
        _groundLeftSamples.clear();
        _groundRightSamples.clear();
        return false;
      }
      _groundCalibrationDecision = 'collecting';
      _groundLeftSamples.add(leftY);
      _groundRightSamples.add(rightY);
      if (_groundLeftSamples.length < groundCalibrationFrameCount) {
        return false;
      }
      // Do not let one noisy foot landmark define the contact floor. A high
      // percentile is still conservative for contact, but is more stable
      // than the absolute maximum for small hops.
      _groundCalibrationDecision = 'calibrated';
      _groundCalibrationSequence++;
      _motionGroundSamples.clear();
      _groundLeftY = _percentile(_groundLeftSamples, 0.75);
      _groundRightY = _percentile(_groundRightSamples, 0.75);
      _recentLeftFootSamples
        ..clear()
        ..addAll(_groundLeftSamples);
      _recentRightFootSamples
        ..clear()
        ..addAll(_groundRightSamples);
      _groundedHeadY = sample.headY ?? _groundedHeadY;
      _groundedHipY = sample.hipY ?? _groundedHipY;
      _groundedKneeY = sample.kneeY ?? _groundedKneeY;
      return false;
    }

    if (_tryRebaseStaleGround(sample)) return false;
    _groundCalibrationDecision = 'ready';
    // Only update the contact baseline after a confirmed grounded frame. If
    // airborne frames enter this window, the baseline follows the jumper up
    // and erases low-amplitude hops.
    final groundNoise = math.max(
      _standardDeviation(_recentLeftFootSamples),
      _standardDeviation(_recentRightFootSamples),
    );
    final clearanceThreshold = math.max(
      0.006,
      sample.bodySpan * airborneClearanceRatio,
    );
    // Ground noise can be temporarily inflated by pose jitter. Bound its
    // influence so a noisy window cannot create a 0.06+ clearance threshold
    // and leave the state machine airborne for several seconds.
    final maximumAdaptiveThreshold = math.max(0.014, sample.bodySpan * 0.04);
    final adaptiveClearanceThreshold = math.min(
      maximumAdaptiveThreshold,
      math.max(clearanceThreshold, groundNoise * 2.5),
    );
    // Keep a real hysteresis gap: a small hop should be allowed to cross the
    // airborne threshold without simultaneously being classified as grounded.
    final contactTolerance = math.min(
      adaptiveClearanceThreshold * 0.65,
      math.max(
        0.004,
        math.max(
          sample.bodySpan * groundContactToleranceRatio,
          math.min(groundNoise * 1.25, 0.010),
        ),
      ),
    );
    // Keep strict contact for baseline adaptation, but use a wider landing
    // band for ending an airborne cycle. Pose landmarks often settle a few
    // pixels above the calibrated floor, especially after a small hop.
    final landingTolerance = math.min(
      math.max(
        0.018,
        math.max(contactTolerance * 1.8, adaptiveClearanceThreshold * 1.25),
      ),
      math.max(0.022, sample.bodySpan * 0.05),
    );
    final longAirborne =
        _airborneAt != null &&
        sample.timestamp - _airborneAt! >= maxAirborneDuration;
    final timeoutLandingTolerance = math.min(
      math.max(
        0.022,
        math.max(landingTolerance, adaptiveClearanceThreshold * 1.6),
      ),
      math.max(0.026, sample.bodySpan * 0.06),
    );
    final leftClearance = _groundLeftY! - leftY;
    final rightClearance = _groundRightY! - rightY;
    final groundedHipY = _groundedHipY ?? sample.hipY;
    if (_jumpBaselineFootHipGap == null && groundedHipY != null) {
      _jumpBaselineFootHipGap =
          ((_groundLeftY! + _groundRightY!) / 2) - groundedHipY;
    }
    final currentFootHipGap = sample.hipY == null
        ? null
        : ((leftY + rightY) / 2) - sample.hipY!;
    final relativeFootHipLift =
        _jumpBaselineFootHipGap == null || currentFootHipGap == null
        ? 0.0
        : _jumpBaselineFootHipGap! - currentFootHipGap;
    final relativeLiftThreshold = math.max(
      0.004,
      math.max(sample.bodySpan * 0.006, math.min(groundNoise * 1.5, 0.012)),
    );
    final synchronizedClearance = math.min(leftClearance, rightClearance);
    final feetAreSynchronized = (leftClearance - rightClearance).abs() <= 0.04;
    _lastGroundNoise = groundNoise;
    _lastAdaptiveClearanceThreshold = adaptiveClearanceThreshold;
    _lastContactTolerance = contactTolerance;
    _lastLandingTolerance = longAirborne
        ? timeoutLandingTolerance
        : landingTolerance;
    _lastRelativeFootHipLift = relativeFootHipLift;
    _lastRelativeLiftThreshold = relativeLiftThreshold;
    _lastSynchronizedClearance = synchronizedClearance;
    _lastFootHipGap = currentFootHipGap;
    final bothAirborne =
        (leftClearance >= adaptiveClearanceThreshold &&
            rightClearance >= adaptiveClearanceThreshold) ||
        (relativeFootHipLift >= relativeLiftThreshold &&
            synchronizedClearance >= adaptiveClearanceThreshold * 0.5 &&
            feetAreSynchronized);
    final bothGrounded =
        leftClearance <= contactTolerance && rightClearance <= contactTolerance;
    final feetWithinLandingTolerance =
        leftClearance <= _lastLandingTolerance &&
        rightClearance <= _lastLandingTolerance;
    final landingMotionConfirmed =
        !_lastMotionActive ||
        _lastMotionDirection == 1 ||
        _lastMotionDownGroups >= 2;
    final softGrounded =
        _airborneAt != null &&
        (_airborneFrameStreak >= 2 ||
            _groundedFrameStreak > 0 ||
            longAirborne) &&
        feetWithinLandingTolerance &&
        feetAreSynchronized &&
        landingMotionConfirmed;
    _lastLeftClearance = leftClearance;
    _lastRightClearance = rightClearance;
    _lastBothAirborne = bothAirborne;
    _lastBothGrounded = bothGrounded;
    _lastSoftGrounded = softGrounded;

    if (bothAirborne && !softGrounded) {
      _airborneFrameStreak++;
      _groundedFrameStreak = 0;
      if (_airborneAt == null) {
        // Evidence belongs to the current airborne cycle. Keep the previous
        // cycle's value visible until a new cycle actually starts, then clear
        // it before collecting fresh multi-part motion evidence.
        _multiPartJumpMotionSeen = false;
        _airborneAt = sample.timestamp;
      }
      _recordMultiPartJumpEvidence();
      if (_airborneFrameStreak < 2) {
        _lastDecision = '双脚离地，确认中';
        return true;
      }
      _lastDecision = '双脚离地，等待落地';
      _maxLeftClearance = math.max(_maxLeftClearance, leftClearance);
      _maxRightClearance = math.max(_maxRightClearance, rightClearance);
      if (_jumpBaselineHeadY == null &&
          _jumpBaselineHipY == null &&
          _jumpBaselineKneeY == null) {
        _jumpBaselineHeadY = _groundedHeadY ?? sample.headY;
        _jumpBaselineHipY = _groundedHipY ?? sample.hipY;
        _jumpBaselineKneeY = _groundedKneeY ?? sample.kneeY;
      }
      final groundedHipY = _groundedHipY ?? sample.hipY;
      if (_jumpBaselineFootHipGap == null && groundedHipY != null) {
        final groundedFootY = (_groundLeftY! + _groundRightY!) / 2;
        _jumpBaselineFootHipGap = groundedFootY - groundedHipY;
        final groundedKneeY = _groundedKneeY ?? sample.kneeY;
        if (groundedKneeY != null) {
          _jumpBaselineKneeHipGap = groundedKneeY - groundedHipY;
        }
      }
      _updateJumpBodyLift(sample);
      _previousUnilateralState = 0;
      _walkingAlternations = 0;
      _offsetAlternations = 0;
      _previousOffsetSign = 0;
      return true;
    }

    _airborneFrameStreak = 0;
    if (bothGrounded || softGrounded) {
      _groundedFrameStreak++;
    } else {
      _groundedFrameStreak = 0;
    }

    final unilateralState =
        leftClearance <= contactTolerance &&
            rightClearance >= adaptiveClearanceThreshold
        ? 1
        : rightClearance <= contactTolerance &&
              leftClearance >= adaptiveClearanceThreshold
        ? 2
        : 0;
    if (unilateralState != 0) {
      if (_previousUnilateralState != 0 &&
          unilateralState != _previousUnilateralState) {
        _walkingAlternations++;
      }
      _previousUnilateralState = unilateralState;
      if (!_walkingLock &&
          _walkingAlternations >= 2 &&
          !_hasRecentJumpEvidence(sample.timestamp) &&
          !_hasObservedFootRhythm(sample.timestamp) &&
          !_hasVerifiedAlternatingRhythm(sample.timestamp) &&
          !_hasReferenceCycleEvidence() &&
          !_hasCoordinatedVerticalMotion()) {
        _walkingLock = true;
        _walkingLockUntil =
            sample.timestamp + const Duration(milliseconds: 1400);
      }
    }

    if ((bothGrounded || softGrounded) &&
        _airborneAt != null &&
        _groundedFrameStreak >= 2) {
      final airborneAt = _airborneAt!;
      _airborneAt = null;
      _lastCompletedFootAmplitude = math.min(
        _maxLeftClearance,
        _maxRightClearance,
      );
      _lastCompletedFootHipLift = _maxFootHipLift;
      _lastCompletedBodyLift = math.max(
        _maxHeadLift,
        math.max(_maxHipLift, _maxKneeLift),
      );
      final cameraShaking =
          (_externalCameraShaking && !_lastCameraGuardSoftened) ||
          _isCameraShaking();
      final airborneDurationValid =
          sample.timestamp - airborneAt >= minAirborneDuration;
      final pacedInterval = _isPacedInterval(sample.timestamp);
      final multiPartMotionValid =
          !requireFullBodyForCounting ||
          !_multiPartInputsObserved ||
          _multiPartJumpMotionSeen;
      if (!suppressCounting &&
          (!requireFullBodyForCounting ||
              (_looksLikeFullBody(sample) &&
                  sample.leftFootY != null &&
                  sample.rightFootY != null)) &&
          !_walkingLock &&
          !cameraShaking &&
          _countingEnabled &&
          airborneDurationValid &&
          multiPartMotionValid) {
        final accepted = _submitJumpCandidate(
          JumpEvent(
            kind: JumpEventKind.both,
            start: airborneAt,
            end: sample.timestamp,
          ),
          source: 'two_feet',
        );
        _lastDecision = !accepted
            ? '双脚候选合并或过滤:$_lastEventDecision'
            : pacedInterval
            ? '落地确认，计数 +1'
            : '落地确认，计数 +1，节奏重置';
      } else {
        _lastDecision = suppressCounting
            ? '参考姿态周期接管计数'
            : _walkingLock
            ? '交替落地，判定为走路'
            : cameraShaking
            ? '手机晃动，暂停计数'
            : !_countingEnabled
            ? '计数未开启'
            : !multiPartMotionValid
            ? '多部位运动证据不足'
            : !airborneDurationValid
            ? '滞空持续时间不足'
            : '落地条件未满足';
      }
      if (softGrounded) {
        _rebaseGroundAfterSoftLanding(sample);
      }
      _resetJumpBodyLift();
      _maxLeftClearance = 0.0;
      _maxRightClearance = 0.0;
    }
    if (bothGrounded && _isStationaryGroundFrame(sample)) {
      const contactWindowSize = 24;
      _recentLeftFootSamples.add(leftY);
      _recentRightFootSamples.add(rightY);
      if (_recentLeftFootSamples.length > contactWindowSize) {
        _recentLeftFootSamples.removeAt(0);
        _recentRightFootSamples.removeAt(0);
      }
      // Follow slow camera/person drift, but never adapt the floor during an
      // airborne phase.
      const baselineAdaptation = 0.08;
      _groundLeftY =
          _groundLeftY! + (leftY - _groundLeftY!) * baselineAdaptation;
      _groundRightY =
          _groundRightY! + (rightY - _groundRightY!) * baselineAdaptation;
      _groundedHeadY = sample.headY ?? _groundedHeadY;
      _groundedHipY = sample.hipY ?? _groundedHipY;
      _groundedKneeY = sample.kneeY ?? _groundedKneeY;
    }
    return true;
  }

  bool _isStationaryGroundFrame(JumpPoseSample sample) {
    final footDeltaLimit = math.max(0.006, sample.bodySpan * 0.018);
    final feetStable =
        _lastLeftFootDelta.abs() <= footDeltaLimit &&
        _lastRightFootDelta.abs() <= footDeltaLimit;
    final motionQuiet = !_lastMotionActive || _lastMotionScore <= 0.012;
    return feetStable && motionQuiet && !_lastBothAirborne;
  }

  void _rebaseGroundAfterSoftLanding(JumpPoseSample sample) {
    final leftY = sample.leftFootY;
    final rightY = sample.rightFootY;
    if (leftY == null || rightY == null) return;
    _groundLeftY = leftY;
    _groundRightY = rightY;
    _recentLeftFootSamples
      ..clear()
      ..add(leftY);
    _recentRightFootSamples
      ..clear()
      ..add(rightY);
    _groundedHeadY = sample.headY ?? _groundedHeadY;
    _groundedHipY = sample.hipY ?? _groundedHipY;
    _groundedKneeY = sample.kneeY ?? _groundedKneeY;
  }

  bool _hasCoordinatedVerticalMotion() {
    if (!_multiPartInputsObserved || !_lastMotionActive) return false;
    if (_lastMotionGroupCount < 3 || _lastMotionActiveGroupCount < 3) {
      return false;
    }
    if (_lastMotionScore < 0.006) return false;
    return _lastMotionDirection != 0 ||
        _lastMotionUpGroups >= 2 ||
        _lastMotionDownGroups >= 2;
  }

  bool _hasRecentUpwardMotionEvidence() {
    return _lastMotionActive &&
        _lastMotionGroupCount >= 3 &&
        _lastMotionActiveGroupCount >= 3 &&
        _lastMotionUpGroups >= 2 &&
        _lastMotionScore >= 0.008;
  }

  bool _hasRecentAirborneEvidence() {
    return _airborneAt != null ||
        _awaitingLanding ||
        _lastBothAirborne ||
        _hasReferenceCycleEvidence();
  }

  bool _shouldContinuePoseDuringCameraGuard(JumpPoseSample sample) {
    if (!requireFullBodyForCounting || !_hasMultiPartInputs(sample)) {
      return false;
    }
    final coordinatedMotion =
        _lastMotionActive &&
        _lastMotionGroupCount >= 4 &&
        _lastMotionActiveGroupCount >= 3 &&
        _lastMotionScore >= 0.008 &&
        (_lastMotionDirection != 0 ||
            _lastMotionUpGroups >= 2 ||
            _lastMotionDownGroups >= 2);
    if (!coordinatedMotion) return false;
    final clearanceEvidence =
        _lastBothAirborne ||
        _lastSynchronizedClearance >=
            math.max(0.005, _lastAdaptiveClearanceThreshold * 0.45);
    final upwardOnset =
        _lastMotionDirection == -1 &&
        _lastMotionUpGroups >= 3 &&
        _lastMotionScore >= 0.012;
    return clearanceEvidence || upwardOnset;
  }

  double _percentile(List<double> values, double percentile) {
    if (values.isEmpty) return 0.0;
    final sorted = [...values]..sort();
    final index = ((sorted.length - 1) * percentile).round();
    return sorted[index.clamp(0, sorted.length - 1)];
  }

  double _standardDeviation(List<double> values) {
    if (values.length < 2) return 0.0;
    final mean = values.reduce((a, b) => a + b) / values.length;
    final variance =
        values
            .map((value) => math.pow(value - mean, 2).toDouble())
            .reduce((a, b) => a + b) /
        values.length;
    return math.sqrt(variance);
  }

  void _updateDiagnosticMotion(JumpPoseSample sample) {
    final previousTimestamp = _diagnosticTimestamp;
    final delta = previousTimestamp == null
        ? Duration.zero
        : sample.timestamp - previousTimestamp;
    _lastMotionDelta = delta.isNegative ? Duration.zero : delta;
    _lastCenterDelta = _diagnosticDifference(
      sample.centerY,
      _previousDiagnosticCenterY,
    );
    _lastHeadDelta = _diagnosticDifference(
      sample.headY,
      _previousDiagnosticHeadY,
    );
    _lastShoulderDelta = _diagnosticDifference(
      sample.shoulderY,
      _previousDiagnosticShoulderY,
    );
    _lastHipDelta = _diagnosticDifference(sample.hipY, _previousDiagnosticHipY);
    _lastKneeDelta = _diagnosticDifference(
      sample.kneeY,
      _previousDiagnosticKneeY,
    );
    _lastLeftFootDelta = _diagnosticDifference(
      sample.leftFootY,
      _previousDiagnosticLeftFootY,
    );
    _lastRightFootDelta = _diagnosticDifference(
      sample.rightFootY,
      _previousDiagnosticRightFootY,
    );

    final partDeltas = <double>[];
    if (sample.headY != null && _previousDiagnosticHeadY != null) {
      partDeltas.add(_lastHeadDelta);
    }
    if (sample.shoulderY != null && _previousDiagnosticShoulderY != null) {
      partDeltas.add(_lastShoulderDelta);
    }
    if (sample.hipY != null && _previousDiagnosticHipY != null) {
      partDeltas.add(_lastHipDelta);
    }
    if (sample.kneeY != null && _previousDiagnosticKneeY != null) {
      partDeltas.add(_lastKneeDelta);
    }
    final footDeltas = <double>[];
    if (sample.leftFootY != null && _previousDiagnosticLeftFootY != null) {
      footDeltas.add(_lastLeftFootDelta);
    }
    if (sample.rightFootY != null && _previousDiagnosticRightFootY != null) {
      footDeltas.add(_lastRightFootDelta);
    }
    if (footDeltas.isNotEmpty) {
      partDeltas.add(footDeltas.reduce((a, b) => a + b) / footDeltas.length);
    }

    _lastMotionGroupCount = partDeltas.length;
    final motionScale = math.max(sample.bodySpan, minBodySpan);
    final deadband = math.max(0.0008, motionScale * 0.0018);
    _lastMotionActiveGroupCount = partDeltas
        .where((delta) => delta.abs() >= deadband)
        .length;
    _lastMotionUpGroups = partDeltas
        .where((delta) => delta <= -deadband)
        .length;
    _lastMotionDownGroups = partDeltas
        .where((delta) => delta >= deadband)
        .length;
    _lastMotionScore = partDeltas.isEmpty
        ? 0.0
        : partDeltas.map((delta) => delta.abs()).reduce((a, b) => a + b) /
              partDeltas.length /
              motionScale;
    _lastMotionDirection =
        _lastMotionUpGroups >= 2 && _lastMotionUpGroups > _lastMotionDownGroups
        ? -1
        : _lastMotionDownGroups >= 2 &&
              _lastMotionDownGroups > _lastMotionUpGroups
        ? 1
        : 0;
    _lastMotionActive =
        partDeltas.length >= 2 &&
        _lastMotionActiveGroupCount >= 2 &&
        _lastMotionScore >= 0.0015;

    _previousDiagnosticCenterY = sample.centerY;
    _previousDiagnosticHeadY = sample.headY;
    _previousDiagnosticShoulderY = sample.shoulderY;
    _previousDiagnosticHipY = sample.hipY;
    _previousDiagnosticKneeY = sample.kneeY;
    _previousDiagnosticLeftFootY = sample.leftFootY;
    _previousDiagnosticRightFootY = sample.rightFootY;
    _diagnosticTimestamp = sample.timestamp;
  }

  bool _hasMultiPartInputs(JumpPoseSample sample) {
    return sample.headY != null &&
        sample.shoulderY != null &&
        sample.hipY != null &&
        sample.kneeY != null &&
        sample.leftFootY != null &&
        sample.rightFootY != null;
  }

  void _recordMultiPartJumpEvidence() {
    if (!_multiPartInputsObserved) return;
    if (_lastMotionActive &&
        _lastMotionGroupCount >= 3 &&
        _lastMotionUpGroups >= 2) {
      _multiPartJumpMotionSeen = true;
    }
  }

  double _diagnosticDifference(double? current, double? previous) {
    if (current == null || previous == null) return 0.0;
    return current - previous;
  }

  bool get _hasWholeBodyLift {
    final lifts = <double>[_maxHeadLift, _maxHipLift, _maxKneeLift];
    final available = <double>[];
    if (_jumpBaselineHeadY != null) available.add(lifts[0]);
    if (_jumpBaselineHipY != null) available.add(lifts[1]);
    if (_jumpBaselineKneeY != null) available.add(lifts[2]);
    if (available.isEmpty) {
      // Keep synthetic/unit-test samples and older callers compatible. The
      // camera pipeline always supplies at least head, hip and knee values.
      return true;
    }
    final movedParts = available.where((lift) => lift >= 0.018).length;
    final averageLift = available.reduce((a, b) => a + b) / available.length;
    return movedParts >= math.min(2, available.length) && averageLift >= 0.022;
  }

  bool get _hasProductionJumpLift {
    final baselineFootHipGap = _jumpBaselineFootHipGap;
    if (baselineFootHipGap != null) {
      final synchronizedClearance = math.min(
        _maxLeftClearance,
        _maxRightClearance,
      );
      final clearanceDifference = (_maxLeftClearance - _maxRightClearance)
          .abs();
      // Absolute foot movement is not enough: camera/pose drift moves the
      // whole person together. Require the feet to rise relative to the hip.
      return _maxFootHipLift >= 0.014 &&
          synchronizedClearance >= 0.014 &&
          clearanceDifference <= 0.04 &&
          (_maxKneeHipLift >= 0.004 || _maxFootHipLift >= 0.022);
    }

    // Keep synthetic/unit-test samples and older callers compatible when no
    // hip coordinate is available.
    if (_hasWholeBodyLift) return true;

    // Small hops may move the feet before the pose model reports enough hip
    // or knee lift. Accept only a synchronized two-foot clearance as the
    // conservative fallback; walking and camera shake are gated elsewhere.
    final synchronizedClearance = math.min(
      _maxLeftClearance,
      _maxRightClearance,
    );
    final clearanceDifference = (_maxLeftClearance - _maxRightClearance).abs();
    return synchronizedClearance >= 0.014 && clearanceDifference <= 0.04;
  }

  void _updateJumpBodyLift(JumpPoseSample sample) {
    _maxHeadLift = math.max(
      _maxHeadLift,
      _lift(_jumpBaselineHeadY, sample.headY),
    );
    _maxHipLift = math.max(_maxHipLift, _lift(_jumpBaselineHipY, sample.hipY));
    _maxKneeLift = math.max(
      _maxKneeLift,
      _lift(_jumpBaselineKneeY, sample.kneeY),
    );
    final hipY = sample.hipY;
    final footY = sample.leftFootY == null || sample.rightFootY == null
        ? null
        : (sample.leftFootY! + sample.rightFootY!) / 2;
    final footHipGap = hipY == null || footY == null ? null : footY - hipY;
    if (_jumpBaselineFootHipGap != null && footHipGap != null) {
      _maxFootHipLift = math.max(
        _maxFootHipLift,
        _jumpBaselineFootHipGap! - footHipGap,
      );
    }
    final kneeHipGap = sample.kneeY == null || hipY == null
        ? null
        : sample.kneeY! - hipY;
    if (_jumpBaselineKneeHipGap != null && kneeHipGap != null) {
      _maxKneeHipLift = math.max(
        _maxKneeHipLift,
        _jumpBaselineKneeHipGap! - kneeHipGap,
      );
    }
  }

  double _lift(double? baseline, double? current) {
    if (baseline == null || current == null) return 0.0;
    return math.max(0.0, baseline - current);
  }

  void _resetJumpBodyLift() {
    _jumpBaselineHeadY = null;
    _jumpBaselineHipY = null;
    _jumpBaselineKneeY = null;
    _jumpBaselineFootHipGap = null;
    _jumpBaselineKneeHipGap = null;
    _maxHeadLift = 0.0;
    _maxHipLift = 0.0;
    _maxKneeLift = 0.0;
    _maxFootHipLift = 0.0;
    _maxKneeHipLift = 0.0;
  }

  double _smooth(double y) {
    final previous = _smoothedY;
    if (previous == null) {
      _smoothedY = y;
    } else {
      _smoothedY = previous + (y - previous) * smoothingFactor;
    }
    return _smoothedY!;
  }

  bool _isPacedInterval(Duration timestamp) {
    final lastJumpAt = _lastAcceptedJumpAt;
    if (lastJumpAt == null) return true;
    final interval = timestamp - lastJumpAt;
    return interval >= minJumpInterval && interval <= maxJumpInterval;
  }

  bool _submitJumpCandidate(JumpEvent event, {required String source}) {
    if (state.totalJumps == 0 &&
        (source == 'alternating' || source == 'foot_cycle') &&
        event.end - event.start < const Duration(milliseconds: 100)) {
      _candidateSequence++;
      _lastEventDecision = '${event.kind.name}:startup_short';
      _lastEventReason = 'startup_short';
      _lastCandidateDetails =
          'kind:${event.kind.name},start:${event.start.inMilliseconds},end:${event.end.inMilliseconds},source:$source,result:startup_short,against:-';
      _candidateTrace.add((_candidateSequence, _lastCandidateDetails));
      if (_candidateTrace.length > 16) _candidateTrace.removeAt(0);
      return false;
    }
    final decision = _eventArbiter.submit(event);
    _candidateSequence++;
    _lastEventDecision = '${event.kind.name}:${decision.reason}';
    _lastEventReason = decision.reason;
    _lastCandidateDetails =
        'kind:${event.kind.name},start:${event.start.inMilliseconds},end:${event.end.inMilliseconds},source:$source,result:${decision.reason},against:${_eventArbiter.lastContext}';
    _candidateTrace.add((_candidateSequence, _lastCandidateDetails));
    if (_candidateTrace.length > 16) _candidateTrace.removeAt(0);
    if (decision.accepted) _acceptJump(event.end, source: source);
    return decision.accepted;
  }

  void _acceptJump(Duration timestamp, {String source = 'body'}) {
    _lastCountSource = source;
    if (source != 'foot_observed' && _observedFootCycles > 0) {
      _observedFootAnchorAt = timestamp;
    }
    final lastJumpAt = _lastAcceptedJumpAt;
    final interval = lastJumpAt == null ? null : timestamp - lastJumpAt;
    if (source == 'reference' &&
        interval != null &&
        interval > Duration.zero &&
        interval <= const Duration(milliseconds: 650)) {
      _consecutiveReferenceCounts++;
    } else {
      _consecutiveReferenceCounts = 0;
    }
    final pacedInterval = interval == null || interval <= maxJumpInterval;
    final currentStreak = pacedInterval ? state.currentStreak + 1 : 1;
    final bpm = _paceEstimator.record(timestamp);

    _lastAcceptedJumpAt = timestamp;
    _candidateApexY = null;
    _candidateApexAt = null;
    _movingUp = false;
    _awaitingLanding = false;

    state = state.copyWith(
      totalJumps: state.totalJumps + 1,
      currentStreak: currentStreak,
      longestStreak: currentStreak > state.longestStreak
          ? currentStreak
          : state.longestStreak,
      currentBpm: bpm,
      interruptions: pacedInterval
          ? state.interruptions
          : state.interruptions + 1,
      isPoseReliable: true,
      lastJumpAt: timestamp,
    );
  }

  JumpActivity _activityFor(bool cameraShaking) {
    if (cameraShaking) return JumpActivity.cameraShake;
    if (_walkingLock) return JumpActivity.walking;
    if (_awaitingLanding ||
        _airborneAt != null ||
        _referencePhase == _ReferenceCyclePhase.airborne ||
        _referencePhase == _ReferenceCyclePhase.returning) {
      return JumpActivity.jumpRope;
    }
    return JumpActivity.unknown;
  }

  double _activityConfidence(bool cameraShaking) {
    if (cameraShaking) return 1.0;
    if (_walkingLock) return 0.9;
    if (_awaitingLanding ||
        _airborneAt != null ||
        _referencePhase == _ReferenceCyclePhase.airborne ||
        _referencePhase == _ReferenceCyclePhase.returning) {
      return 0.65;
    }
    return 0.0;
  }
}

class _BodyBoxSample {
  const _BodyBoxSample({
    required this.centerX,
    required this.centerY,
    required this.width,
  });

  final double centerX;
  final double centerY;
  final double width;
}
