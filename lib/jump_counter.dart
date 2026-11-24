import 'dart:math' as math;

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

enum JumpActivity { unknown, jumpRope, walking, cameraShake }

enum _ReferenceCyclePhase { collecting, ready, airborne, returning }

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

  double? _smoothedY;
  double? _previousY;
  double? _candidateApexY;
  Duration? _candidateApexAt;
  Duration? _lastAcceptedJumpAt;
  Duration? _lastReliableFrameAt;
  int _invalidPoseFrames = 0;
  final List<double> _groundLeftSamples = <double>[];
  final List<double> _groundRightSamples = <double>[];
  final List<double> _recentLeftFootSamples = <double>[];
  final List<double> _recentRightFootSamples = <double>[];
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
        'interval=(countable:${_isValidInterval(sample.timestamp)} '
        'paced:${_isPacedInterval(sample.timestamp)} ms:$intervalMs) '
        'counting=$_countingEnabled decision=$_lastDecision';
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
    _recentLeftFootSamples.clear();
    _recentRightFootSamples.clear();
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
    _countingEnabled = enabled;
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
    _recentLeftFootSamples.clear();
    _recentRightFootSamples.clear();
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
    _invalidPoseFrames++;
    _lastDecision = '姿态关键点暂时缺失';
    // Preserve a phase candidate through a short detector dropout. Motion
    // blur can hide a foot for a few frames; clearing on the first miss turns
    // that into a missed repetition.
    if (_invalidPoseFrames > 5) {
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
    }
    if (bodyDrifting) {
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
        final validInterval = _isValidInterval(sample.timestamp);
        if (!requireFullBodyForCounting &&
            countingPoseValid &&
            dropFromApex >= minAmplitude &&
            validInterval &&
            !_walkingLock) {
          if (!cameraShaking && !_isCameraJittering() && _countingEnabled) {
            _acceptJump(sample.timestamp);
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

  void _resetAfterCameraMotion({bool clearBodyDrift = false}) {
    _clearJumpCandidate();
    _airborneAt = null;
    _resetJumpBodyLift();
    _smoothedY = null;
    _previousY = null;
    _groundLeftSamples.clear();
    _groundRightSamples.clear();
    _recentLeftFootSamples.clear();
    _recentRightFootSamples.clear();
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

  void _engageWalkingLock(Duration timestamp, {String reason = '检测到走动，暂停计数'}) {
    // The walking detector runs after the reference-cycle detector. If the
    // latest frame already contains coordinated whole-body jump evidence,
    // do not erase that in-flight cycle just because one heuristic sees a
    // gait-like alternation.
    if (_hasReferenceCycleEvidence() || _hasCoordinatedVerticalMotion()) {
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
    _resetAfterCameraMotion();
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
  /// This deliberately does not require a floor/contact baseline. The
  /// external Core Motion state is used as a camera-stability gate, while the
  /// pose stream supplies the movement and return-to-reference evidence.
  void _updateReferenceCycle(
    JumpPoseSample sample, {
    required bool cameraMotionGuarded,
  }) {
    if (!_usesReferenceCycle(sample)) return;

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
        _lastDecision = '等待参考姿态稳定，重建基线';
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
      _lastDecision = '参考姿态稳定，完成基线重建';
      return;
    }

    if (_referenceCoreY == null) {
      _referenceCoreY = coreY;
      _referencePhase = _ReferenceCyclePhase.ready;
      _lastReferenceLift = 0.0;
      _lastDecision = '建立起跳前参考姿态';
      return;
    }

    final takeoffThreshold = math.max(
      0.008,
      sample.bodySpan * referenceTakeoffRatio,
    );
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
      if (_maybeRecoverStaleReference(coreY, sample.bodySpan)) {
        _lastReferenceLift = 0.0;
        _lastDecision = '参考姿态偏高，已恢复基线';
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
        _lastDecision = '参考姿态检测到整体起跳';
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
      _lastDecision = '参考姿态周期超时，重新建立基线';
      _resetReferenceCycle(rebuildBaseline: true, baselineSeed: coreY);
      return;
    }

    if (_referencePhase == _ReferenceCyclePhase.airborne &&
        movingDown &&
        (movedDownFromPrevious || _referenceDownStreak >= 2)) {
      _referencePhase = _ReferenceCyclePhase.returning;
      _referenceReturnStreak = 0;
      _lastDecision = '参考姿态检测到回落';
    }

    if (_referencePhase != _ReferenceCyclePhase.returning) return;

    if (lift.abs() <= returnTolerance) {
      _referenceReturnStreak++;
    } else {
      _referenceReturnStreak = 0;
    }
    if (_referenceReturnStreak < referenceLandingConfirmFrames) {
      _lastDecision = '回到参考姿态，确认落地';
      return;
    }

    final durationValid =
        airborneAt != null &&
        sample.timestamp - airborneAt >= minAirborneDuration;
    final intervalValid = _isValidInterval(sample.timestamp);
    final cameraBlocked = cameraMotionGuarded || _isCameraJittering();
    if (!_referenceSawCoordinatedLift) {
      _lastDecision = '整体起跳证据不足';
    } else if (cameraBlocked) {
      _lastDecision = '手机姿态不稳定，暂停参考周期计数';
    } else if (_walkingLock &&
        !_shouldOverrideWalkingLockForReferenceCycle(sample)) {
      _lastDecision = '检测到走动，暂停参考周期计数';
    } else if (!_countingEnabled) {
      _lastDecision = '计数未开启';
    } else if (!durationValid) {
      _lastDecision = '参考周期滞空时间不足';
    } else if (!intervalValid) {
      _lastDecision = '参考周期间隔过短';
    } else {
      if (_walkingLock) {
        _walkingLock = false;
        _walkingLockUntil = null;
      }
      _acceptJump(sample.timestamp);
      _lastDecision = '参考姿态回落，计数 +1';
    }
    _resetReferenceCycle(rebuildBaseline: true, baselineSeed: coreY);
  }

  bool _maybeRecoverStaleReference(double coreY, double bodySpan) {
    final reference = _referenceCoreY;
    if (reference == null || _referenceCoreHistory.length < 6) {
      return false;
    }
    final candidate = _percentile(_referenceCoreHistory, 0.75);
    final requiredDelta = math.max(0.04, bodySpan * referenceRebaseDeltaRatio);
    final delta = candidate - reference;
    if (delta < requiredDelta || coreY < reference + requiredDelta * 0.55) {
      return false;
    }
    final nearCandidateCount = _referenceCoreHistory
        .where((value) => value >= reference + requiredDelta * 0.55)
        .length;
    if (nearCandidateCount < 3) return false;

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

  bool _updateGroundCycle(
    JumpPoseSample sample, {
    required bool suppressCounting,
  }) {
    final leftY = sample.leftFootY!;
    final rightY = sample.rightFootY!;
    if (_groundLeftY == null || _groundRightY == null) {
      // Do not calibrate the contact floor while the person is already moving
      // upward. Otherwise the first jump can become the new "ground".
      if (_lastMotionActive && _lastMotionScore > 0.012) {
        _groundLeftSamples.clear();
        _groundRightSamples.clear();
        return false;
      }
      _groundLeftSamples.add(leftY);
      _groundRightSamples.add(rightY);
      if (_groundLeftSamples.length < groundCalibrationFrameCount) {
        return false;
      }
      // Do not let one noisy foot landmark define the contact floor. A high
      // percentile is still conservative for contact, but is more stable
      // than the absolute maximum for small hops.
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
      if (_walkingAlternations >= 2 &&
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
      final intervalValid = _isValidInterval(sample.timestamp);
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
          intervalValid &&
          multiPartMotionValid) {
        _acceptJump(sample.timestamp);
        _lastDecision = pacedInterval ? '落地确认，计数 +1' : '落地确认，计数 +1，节奏重置';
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
            : !intervalValid
            ? '落地间隔过短'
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

  bool _isValidInterval(Duration timestamp) {
    final lastJumpAt = _lastAcceptedJumpAt;
    if (lastJumpAt == null) {
      return true;
    }
    final interval = timestamp - lastJumpAt;
    // The upper bound describes a rhythm break, not an invalid repetition.
    // A valid landing after a temporarily slow cycle must still be counted.
    return interval >= minJumpInterval;
  }

  bool _isPacedInterval(Duration timestamp) {
    final lastJumpAt = _lastAcceptedJumpAt;
    if (lastJumpAt == null) return true;
    final interval = timestamp - lastJumpAt;
    return interval >= minJumpInterval && interval <= maxJumpInterval;
  }

  void _acceptJump(Duration timestamp) {
    final lastJumpAt = _lastAcceptedJumpAt;
    final interval = lastJumpAt == null ? null : timestamp - lastJumpAt;
    final pacedInterval = interval == null || interval <= maxJumpInterval;
    final currentStreak = pacedInterval ? state.currentStreak + 1 : 1;
    final bpm =
        !pacedInterval || interval == null || interval.inMilliseconds == 0
        ? state.currentBpm
        : (60000 / interval.inMilliseconds).round();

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
      currentBpm: pacedInterval ? bpm : 0,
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
