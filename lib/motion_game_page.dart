import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:audioplayers/audioplayers.dart';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:video_player/video_player.dart';

import 'motion_game.dart';
import 'non_mirrored_camera_preview.dart';
import 'review_prompt_service.dart';
import 'training_history.dart';
import 'training_media.dart';
import 'personal_record_banner.dart';

const _gameBackground = Color(0xff07152c);
const _gamePanel = Color(0xff102443);
const _gameAccent = Color(0xffff7a1a);
const _gameCyan = Color(0xff42e8d1);
const _gameGreen = Color(0xffa8ef38);
const _gameMuted = Color(0xffa4b7d2);
const _resultBackground = Color(0xfff7f9fb);
const _resultPanel = Color(0xffffffff);
const _resultLine = Color(0xffe0e3e5);
const _resultBorder = Color(0xffe2e2e2);
const _resultText = Color(0xff191c1e);
const _resultMuted = Color(0xff5a4136);
const _resultOrange = Color(0xffff6b00);
const _fruitPreviewAsset = 'assets/motion_game/fruit_preview.mov';
const _pacDotOpenAsset = 'assets/motion_game/pacman_open.png';
const _pacDotClosedAsset = 'assets/motion_game/pacman_closed.png';
const _pacDotFoodAssets = <PacDotFoodType, String>{
  PacDotFoodType.avocado: 'assets/motion_game/fruit/avocado.png',
  PacDotFoodType.pineapple: 'assets/motion_game/fruit/pineapple.png',
  PacDotFoodType.watermelon: 'assets/motion_game/fruit/watermelon.png',
  PacDotFoodType.kiwifruit: 'assets/motion_game/fruit/kiwifruit.png',
  PacDotFoodType.dragonFruit: 'assets/motion_game/fruit/dragon_fruit.png',
  PacDotFoodType.persimmon: 'assets/motion_game/fruit/persimmon.png',
  PacDotFoodType.strawberry: 'assets/motion_game/fruit/strawberry.png',
  PacDotFoodType.cherries: 'assets/motion_game/fruit/cherries.png',
  PacDotFoodType.durian: 'assets/motion_game/fruit/durian.png',
  PacDotFoodType.blueberries: 'assets/motion_game/fruit/blueberries.png',
  PacDotFoodType.banana: 'assets/motion_game/fruit/banana.png',
  PacDotFoodType.orange: 'assets/motion_game/fruit/orange.png',
  PacDotFoodType.blueberryBunch: 'assets/motion_game/fruit/blueberry_bunch.png',
  PacDotFoodType.peach: 'assets/motion_game/fruit/peach.png',
  PacDotFoodType.mango: 'assets/motion_game/fruit/mango.png',
  PacDotFoodType.lemon: 'assets/motion_game/fruit/lemon.png',
  PacDotFoodType.coconut: 'assets/motion_game/fruit/coconut.png',
  PacDotFoodType.pear: 'assets/motion_game/fruit/pear.png',
  PacDotFoodType.apple: 'assets/motion_game/fruit/apple.png',
};

class PacDotTrailPoint {
  const PacDotTrailPoint({
    required this.x,
    required this.y,
    required this.opacity,
  });

  final double x;
  final double y;
  final double opacity;
}

class _PacDotTrailSample {
  const _PacDotTrailSample({
    required this.x,
    required this.y,
    required this.createdAt,
  });

  final double x;
  final double y;
  final DateTime createdAt;
}

(double, double) normalizeMotionAnchor({
  required double x,
  required double y,
  required double imageWidth,
  required double imageHeight,
  required bool mirrorX,
  bool allowOutside = false,
}) {
  if (imageWidth <= 0 || imageHeight <= 0) return (0.5, 0.5);

  final normalizedX = (x / imageWidth)
      .clamp(allowOutside ? -0.12 : 0.05, allowOutside ? 1.12 : 0.95)
      .toDouble();
  final normalizedY = (y / imageHeight)
      .clamp(allowOutside ? -0.12 : 0.16, allowOutside ? 1.12 : 0.86)
      .toDouble();
  return (mirrorX ? 1 - normalizedX : normalizedX, normalizedY);
}

PoseDetectionModel poseDetectionModelForMotionGame(MotionGameType gameType) {
  return gameType == MotionGameType.pacDots
      ? PoseDetectionModel.base
      : PoseDetectionModel.accurate;
}

enum MotionGameStatus {
  setup,
  initializing,
  ready,
  waitingForBody,
  countdown,
  levelTransition,
  playing,
  paused,
  finished,
  failed,
}

class MotionGameController extends ChangeNotifier {
  MotionGameController({
    this.durationSeconds = 60,
    this.speedBpm = 70,
    this.laneCount = 4,
    this.gameType = MotionGameType.rhythm,
  });

  int durationSeconds;
  int speedBpm;
  int laneCount;
  final MotionGameType gameType;

  MotionGameStatus status = MotionGameStatus.setup;
  String? errorMessage;
  int countdown = 0;
  Duration elapsed = Duration.zero;
  MotionGameEngine? engine;
  PacDotGameEngine? pacDotEngine;
  MotionGameResult? result;
  bool isPoseReliable = false;
  bool hasFullBody = false;
  bool hasBothFeet = false;
  bool isCameraGuarded = false;
  bool isCameraWarning = false;
  int? leftLane;
  int? rightLane;
  double? playerX;
  double? playerY;
  Duration? _pacDotMouthClosedUntil;

  CameraController? get cameraController => _cameraController;
  bool get isCameraReady =>
      _cameraController?.value.isInitialized == true && _poseDetector != null;
  bool get canStart => status == MotionGameStatus.setup;
  bool get hasBodyReady =>
      isPoseReliable &&
      hasFullBody &&
      (gameType == MotionGameType.pacDots || hasBothFeet) &&
      !isCameraGuarded;
  int get score => engine?.score ?? pacDotEngine?.score ?? 0;
  int get currentCombo =>
      engine?.currentCombo ?? pacDotEngine?.currentCombo ?? 0;
  int get hitCount => engine?.hitCount ?? pacDotEngine?.collectedCount ?? 0;
  int get missCount => engine?.missCount ?? pacDotEngine?.missCount ?? 0;
  int get maxCombo => engine?.maxCombo ?? pacDotEngine?.maxCombo ?? 0;
  int get pacDotLevel => pacDotEngine?.currentLevel ?? 0;
  int get pacDotLevelTarget => pacDotEngine?.levelTarget ?? 0;
  int get pacDotLevelCollected => pacDotEngine?.currentLevelCollected ?? 0;
  double get pacDotLevelProgress => pacDotEngine?.levelProgress ?? 0;
  bool get pacDotLevelFailed => pacDotEngine?.isLevelFailed ?? false;
  bool get pacDotCompleted => pacDotEngine?.isCompleted ?? false;
  bool get isPacDotLevelTransition =>
      gameType == MotionGameType.pacDots &&
      status == MotionGameStatus.levelTransition;
  bool get isPacDotLevelAnnouncement =>
      isPacDotLevelTransition && !_pacDotTransitionCountdownStarted;
  bool get isPacDotLevelStart =>
      isPacDotLevelTransition &&
      _pacDotTransitionCountdownStarted &&
      countdown == 0;

  static int pacDotLevelCountdownFor(Duration levelElapsed) {
    final remaining = PacDotGameEngine.levelDuration - levelElapsed;
    if (remaining <= Duration.zero || remaining > const Duration(seconds: 5)) {
      return 0;
    }
    final seconds = (remaining.inMilliseconds + 999) ~/ 1000;
    return seconds.clamp(1, 5).toInt();
  }

  int get pacDotLevelCountdown {
    if (gameType != MotionGameType.pacDots ||
        status != MotionGameStatus.playing ||
        pacDotEngine == null) {
      return 0;
    }
    return pacDotLevelCountdownFor(pacDotEngine!.levelElapsed);
  }

  bool get isPacDotLevelCountdown => pacDotLevelCountdown > 0;
  bool get isPacDotMouthClosed =>
      gameType == MotionGameType.pacDots &&
      _pacDotMouthClosedUntil != null &&
      elapsed < _pacDotMouthClosedUntil!;
  List<PacDotTrailPoint> get pacDotTrail {
    if (gameType != MotionGameType.pacDots || _pacDotTrail.isEmpty) {
      return const <PacDotTrailPoint>[];
    }

    final now = DateTime.now();
    _pacDotTrail.removeWhere(
      (sample) =>
          now.difference(sample.createdAt).inMilliseconds >=
          _pacDotTrailLifetimeMs,
    );
    return [
      for (final sample in _pacDotTrail)
        PacDotTrailPoint(
          x: sample.x,
          y: sample.y,
          opacity:
              (0.10 +
                      (1 -
                              now.difference(sample.createdAt).inMilliseconds /
                                  _pacDotTrailLifetimeMs) *
                          0.22)
                  .clamp(0.08, 0.32)
                  .toDouble(),
        ),
    ];
  }

  int? get playerLane {
    final left = leftLane;
    final right = rightLane;
    if (left == null || right == null) return null;
    return ((left + right) / 2).round().clamp(0, 3);
  }

  void setDurationSeconds(int value) {
    if (value <= 0 || status != MotionGameStatus.setup) return;
    durationSeconds = value;
    notifyListeners();
  }

  void setSpeedBpm(int value) {
    if (!motionGameSpeedOptions.contains(value) ||
        status != MotionGameStatus.setup) {
      return;
    }
    speedBpm = value;
    notifyListeners();
  }

  void setLaneCount(int value) {
    if (!motionGameLaneOptions.contains(value) ||
        status != MotionGameStatus.setup) {
      return;
    }
    laneCount = value;
    notifyListeners();
  }

  CameraController? _cameraController;
  PoseDetector? _poseDetector;
  late CameraDescription _cameraDescription;
  final _MotionGameMotionGuard _motionGuard = _MotionGameMotionGuard();
  Timer? _ticker;
  Timer? _bodyReadyTimer;
  Stopwatch? _stopwatch;
  bool _isProcessingFrame = false;
  bool _isDisposed = false;
  CameraImage? _pendingPacDotFrame;
  DateTime? _pendingPacDotFrameCapturedAt;
  (double, double)? _pacDotLastRawAnchor;
  (double, double)? _pacDotChestOffset;
  (double, double)? _pacDotChestToHipOffset;
  (double, double)? _pacDotVelocity;
  double? _pacDotShoulderWidth;
  bool? _pacDotLeftShoulderIsLowerX;
  final List<_PacDotTrailSample> _pacDotTrail = [];
  DateTime? _pacDotLastObservationAt;
  DateTime? _pacDotLastPredictionAt;
  double? _leftFootX;
  double? _rightFootX;
  int _countdownRunId = 0;
  final AudioPlayer _backgroundMusicPlayer = AudioPlayer();
  final AudioPlayer _countdownPlayer = AudioPlayer();
  final AudioPlayer _pacDotLevelTransitionVoicePlayer = AudioPlayer();
  final AudioPlayer _pacDotLevelCountdownPlayer = AudioPlayer();
  final AudioPlayer _hitSoundPlayer = AudioPlayer();
  bool _pacDotTransitionCountdownStarted = false;
  int _pacDotLevelCountdownAudioLevel = 0;
  int _pacDotLevelCountdownVoiceValue = 0;
  bool _reviewPromptScheduled = false;

  static const double _backgroundMusicVolume = 0.14;
  static const double _hitSoundVolume = 0.72;
  static const double _pacDotLevelCountdownPlaybackRate = 3.0;
  static const _pacDotLevelTransitionVoiceDuration = Duration(
    milliseconds: 2280,
  );
  static const double _pacDotCurrentSampleWeight = 0.86;
  static const double _pacDotMinLikelihood = 0.30;
  static const int _pacDotPredictionGraceMs = 420;
  static const double _pacDotMaxVelocity = 3.5;
  static const int _pacDotTrailLifetimeMs = 240;
  static const int _pacDotTrailMaxSamples = 5;

  Future<void> initialize() async {
    if (_isDisposed) return;
    _setStatus(MotionGameStatus.initializing);
    try {
      if (!Platform.isIOS) {
        throw StateError('体感游戏当前只支持 iOS');
      }

      _poseDetector = PoseDetector(
        options: PoseDetectorOptions(
          model: poseDetectionModelForMotionGame(gameType),
          mode: PoseDetectionMode.stream,
        ),
      );
      final cameras = await availableCameras();
      if (cameras.isEmpty) throw StateError('未找到可用摄像头');
      _cameraDescription = cameras.firstWhere(
        (camera) => camera.lensDirection == CameraLensDirection.front,
        orElse: () => cameras.first,
      );
      _cameraController = CameraController(
        _cameraDescription,
        ResolutionPreset.medium,
        enableAudio: false,
        fps: 30,
        imageFormatGroup: ImageFormatGroup.bgra8888,
      );
      await _cameraController!.initialize();
      await _cameraController!.startImageStream(_processFrame);
      await _motionGuard.start(_onMotionStateChanged);
      _setStatus(MotionGameStatus.ready);
    } catch (error) {
      errorMessage = _friendlyCameraError(error);
      _setStatus(MotionGameStatus.failed);
    }
  }

  String _friendlyCameraError(Object error) {
    if (error is CameraException &&
        (error.code.contains('AccessDenied') ||
            error.code.contains('accessDenied') ||
            error.code.contains('Denied'))) {
      return '请在 iPhone 设置中允许“跳跳跳绳”使用摄像头后重试。';
    }
    return error.toString();
  }

  Future<void> startGame() async {
    if (!canStart || _isDisposed) return;
    _bodyReadyTimer?.cancel();
    _bodyReadyTimer = null;
    _countdownRunId += 1;
    _resetPacDotTracking();
    countdown = 0;
    await initialize();
    if (_isDisposed || status != MotionGameStatus.ready) return;
    _enterBodyDetection();
  }

  void _enterBodyDetection() {
    if (_isDisposed) return;
    _setStatus(MotionGameStatus.waitingForBody);
    if (gameType == MotionGameType.pacDots) {
      unawaited(_playFruitUpperBodyPrompt());
    }
  }

  Future<void> _playFruitUpperBodyPrompt() async {
    if (_isDisposed ||
        gameType != MotionGameType.pacDots ||
        status != MotionGameStatus.waitingForBody) {
      return;
    }
    try {
      await _countdownPlayer.stop();
      await _countdownPlayer.setReleaseMode(ReleaseMode.release);
      await _countdownPlayer.setPlaybackRate(1.0);
      if (_isDisposed || status != MotionGameStatus.waitingForBody) return;
      await _countdownPlayer.play(
        AssetSource(TrainingAudioAssets.fruitUpperBodyPrompt),
        volume: 0.95,
      );
    } catch (_) {
      // The positioning prompt is optional and must never block detection.
    }
  }

  void _startCountdown() {
    if (_isDisposed || status != MotionGameStatus.waitingForBody) return;
    final runId = ++_countdownRunId;
    countdown = 3;
    _setStatus(MotionGameStatus.countdown);
    unawaited(_runCountdown(runId));
  }

  Future<void> _runCountdown(int runId) async {
    for (var value = 3; value >= 1; value--) {
      if (!_isCountdownActive(runId)) return;
      countdown = value;
      notifyListeners();
      final startedAt = DateTime.now();
      final asset = TrainingAudioAssets.countdownByValue[value];
      if (asset != null) {
        await _playCountdownAudio(asset, runId);
      }
      if (!_isCountdownActive(runId)) return;
      final remaining =
          const Duration(seconds: 1) - DateTime.now().difference(startedAt);
      if (remaining > Duration.zero) {
        await Future<void>.delayed(remaining);
      }
    }

    if (!_isCountdownActive(runId)) return;
    countdown = 0;
    notifyListeners();
    await _playCountdownAudio(TrainingAudioAssets.start, runId);
    if (!_isCountdownActive(runId)) return;
    await _beginPlaying();
  }

  void _startPacDotLevelTransition() {
    if (_isDisposed || status != MotionGameStatus.playing) return;
    _stopTicker();
    _stopwatch?.stop();
    unawaited(_stopPacDotLevelCountdownAudio());
    _countdownRunId += 1;
    _pacDotTransitionCountdownStarted = false;
    countdown = 0;
    unawaited(_backgroundMusicPlayer.pause());
    _setStatus(MotionGameStatus.levelTransition);
    final runId = _countdownRunId;
    unawaited(_runPacDotLevelTransition(runId));
  }

  Future<void> _runPacDotLevelTransition(int runId) async {
    if (!_isPacDotLevelTransitionActive(runId)) return;

    final voiceStarted = await _playPacDotLevelTransitionVoice(runId);
    if (!_isPacDotLevelTransitionActive(runId)) return;
    await Future<void>.delayed(
      voiceStarted
          ? _pacDotLevelTransitionVoiceDuration
          : const Duration(milliseconds: 900),
    );
    if (!_isPacDotLevelTransitionActive(runId)) return;

    _pacDotTransitionCountdownStarted = true;
    for (var value = 3; value >= 1; value--) {
      if (!_isPacDotLevelTransitionActive(runId)) return;
      countdown = value;
      notifyListeners();
      final startedAt = DateTime.now();
      final asset = TrainingAudioAssets.countdownByValue[value];
      if (asset != null) {
        await _playCountdownAudio(asset, runId);
      }
      if (!_isPacDotLevelTransitionActive(runId)) return;
      final remaining =
          const Duration(seconds: 1) - DateTime.now().difference(startedAt);
      if (remaining > Duration.zero) {
        await Future<void>.delayed(remaining);
      }
    }

    if (!_isPacDotLevelTransitionActive(runId)) return;
    countdown = 0;
    notifyListeners();
    await _playCountdownAudio(TrainingAudioAssets.start, runId);
    if (!_isPacDotLevelTransitionActive(runId)) return;
    await Future<void>.delayed(const Duration(milliseconds: 350));
    if (!_isPacDotLevelTransitionActive(runId)) return;

    _stopwatch?.start();
    unawaited(_backgroundMusicPlayer.resume());
    _setStatus(MotionGameStatus.playing);
    _startTicker();
  }

  Future<bool> _playPacDotLevelTransitionVoice(int runId) async {
    if (!_isPacDotLevelTransitionActive(runId)) return false;
    try {
      await _pacDotLevelTransitionVoicePlayer.stop();
      await _pacDotLevelTransitionVoicePlayer.setReleaseMode(
        ReleaseMode.release,
      );
      await _pacDotLevelTransitionVoicePlayer.setPlaybackRate(1.0);
      if (!_isPacDotLevelTransitionActive(runId)) return false;
      await _pacDotLevelTransitionVoicePlayer.play(
        AssetSource(TrainingAudioAssets.fruitNextLevel),
        volume: 0.95,
      );
      return true;
    } on Exception {
      // The transition voice is optional and must never block the next level.
      return false;
    }
  }

  bool _isCountdownActive(int runId) {
    return !_isDisposed &&
        status == MotionGameStatus.countdown &&
        runId == _countdownRunId;
  }

  bool _isPacDotLevelTransitionActive(int runId) {
    return !_isDisposed &&
        status == MotionGameStatus.levelTransition &&
        runId == _countdownRunId;
  }

  Future<void> _playCountdownAudio(String assetPath, int runId) async {
    if (!_isCountdownActive(runId) && !_isPacDotLevelTransitionActive(runId)) {
      return;
    }
    try {
      await _countdownPlayer.stop();
      if (!_isCountdownActive(runId) &&
          !_isPacDotLevelTransitionActive(runId)) {
        return;
      }
      await _countdownPlayer.play(AssetSource(assetPath), volume: 0.95);
    } on Exception {
      // Missing audio must never block the game countdown.
    }
  }

  void pause() {
    if (status != MotionGameStatus.playing) return;
    _stopTicker();
    _stopwatch?.stop();
    unawaited(_stopPacDotLevelCountdownAudio());
    unawaited(_backgroundMusicPlayer.pause());
    _setStatus(MotionGameStatus.paused);
  }

  void resume() {
    if (status != MotionGameStatus.paused || _isDisposed) return;
    _stopwatch?.start();
    _setStatus(MotionGameStatus.playing);
    unawaited(_backgroundMusicPlayer.resume());
    _startTicker();
  }

  Future<void> finishGame() async {
    if (status == MotionGameStatus.finished || _isDisposed) return;
    _bodyReadyTimer?.cancel();
    _bodyReadyTimer = null;
    _countdownRunId += 1;
    _stopTicker();
    _stopwatch?.stop();
    elapsed = _clampedElapsed;
    engine?.finish(elapsed);
    pacDotEngine?.finish(elapsed);
    final activeEngine = engine;
    if (activeEngine != null) {
      result = MotionGameResult(
        gameType: gameType,
        duration: elapsed,
        speedBpm: activeEngine.speedBpm,
        laneCount: activeEngine.laneCount,
        score: activeEngine.score,
        hitCount: activeEngine.hitCount,
        missCount: activeEngine.missCount,
        maxCombo: activeEngine.maxCombo,
        accuracy: activeEngine.accuracy,
        collectedCount: activeEngine.hitCount,
      );
    } else if (pacDotEngine != null) {
      final activePacDotEngine = pacDotEngine!;
      result = MotionGameResult(
        gameType: gameType,
        duration: elapsed,
        speedBpm: activePacDotEngine.speedBpm,
        laneCount: activePacDotEngine.laneCount,
        score: activePacDotEngine.score,
        hitCount: activePacDotEngine.collectedCount,
        missCount: activePacDotEngine.missCount,
        maxCombo: activePacDotEngine.maxCombo,
        accuracy: activePacDotEngine.accuracy,
        collectedCount: activePacDotEngine.collectedCount,
      );
    }
    _setStatus(MotionGameStatus.finished);
    if (!_reviewPromptScheduled) {
      _reviewPromptScheduled = true;
      final countedResult =
          engine?.hitCount ?? pacDotEngine?.collectedCount ?? 0;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        unawaited(
          ReviewPromptService.instance.markCountedAndMaybeRequest(
            countedResult,
          ),
        );
      });
    }
    await _stopAudio();
    await _stopCameraStream();
  }

  Future<void> retry() async {
    if (_isDisposed) return;
    _bodyReadyTimer?.cancel();
    _bodyReadyTimer = null;
    _countdownRunId += 1;
    await _stopAudio();
    await _stopCameraStream();
    await _poseDetector?.close();
    await _motionGuard.stop();
    _cameraController?.dispose();
    _cameraController = null;
    _poseDetector = null;
    result = null;
    engine = null;
    pacDotEngine = null;
    _pacDotMouthClosedUntil = null;
    _reviewPromptScheduled = false;
    elapsed = Duration.zero;
    countdown = 0;
    isPoseReliable = false;
    hasFullBody = false;
    hasBothFeet = false;
    leftLane = null;
    rightLane = null;
    playerX = null;
    playerY = null;
    _resetPacDotTracking();
    await initialize();
    if (!_isDisposed && status == MotionGameStatus.ready) {
      _enterBodyDetection();
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    _bodyReadyTimer?.cancel();
    _countdownRunId += 1;
    _stopTicker();
    unawaited(_disposeAudio());
    unawaited(_stopCameraStream());
    unawaited(_motionGuard.stop());
    unawaited(_poseDetector?.close());
    _cameraController?.dispose();
    super.dispose();
  }

  Future<void> _beginPlaying() async {
    if (_isDisposed || status != MotionGameStatus.countdown) return;
    if (gameType == MotionGameType.rhythm) {
      engine = MotionGameEngine(
        durationSeconds: durationSeconds,
        speedBpm: speedBpm,
        laneCount: laneCount,
      );
      pacDotEngine = null;
    } else {
      durationSeconds = PacDotGameEngine.sessionDuration.inSeconds;
      pacDotEngine = PacDotGameEngine(
        durationSeconds: durationSeconds,
        speedBpm: speedBpm,
      );
      engine = null;
    }
    result = null;
    _pacDotMouthClosedUntil = null;
    _pacDotTransitionCountdownStarted = false;
    _reviewPromptScheduled = false;
    await _startBackgroundMusic();
    if (_isDisposed || status != MotionGameStatus.countdown) return;
    elapsed = Duration.zero;
    _stopwatch = Stopwatch()..start();
    _setStatus(MotionGameStatus.playing);
    _startTicker();
  }

  void _startTicker() {
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(milliseconds: 50), (_) {
      if (_isDisposed || status != MotionGameStatus.playing) return;
      elapsed = _clampedElapsed;
      if (gameType == MotionGameType.rhythm) {
        if (!isCameraGuarded) {
          engine?.update(elapsed, leftLane: leftLane, rightLane: rightLane);
        }
      } else {
        _updatePacDotGameAtCurrentPosition();
      }
      final pacDotFinished =
          gameType == MotionGameType.pacDots &&
          (pacDotEngine?.isLevelFailed == true ||
              pacDotEngine?.isCompleted == true);
      if (pacDotFinished || elapsed >= Duration(seconds: durationSeconds)) {
        unawaited(finishGame());
      } else {
        notifyListeners();
      }
    });
  }

  void _updatePacDotGameAtCurrentPosition() {
    if (_isDisposed ||
        gameType != MotionGameType.pacDots ||
        status != MotionGameStatus.playing) {
      return;
    }
    final activePacDotEngine = pacDotEngine;
    if (activePacDotEngine == null) return;

    final scoringElapsed = _clampedElapsed;
    final previousHitCount = activePacDotEngine.collectedCount;
    final previousLevel = activePacDotEngine.currentLevel;
    activePacDotEngine.update(
      scoringElapsed,
      playerX: playerX,
      playerY: playerY,
    );
    elapsed = scoringElapsed;
    _syncPacDotLevelCountdownAudio();

    if (activePacDotEngine.currentLevel != previousLevel &&
        !activePacDotEngine.isCompleted) {
      _startPacDotLevelTransition();
      return;
    }
    if (activePacDotEngine.collectedCount > previousHitCount) {
      _pacDotMouthClosedUntil =
          scoringElapsed + const Duration(milliseconds: 260);
      unawaited(_playHitSound());
    }
  }

  void _stopTicker() {
    _ticker?.cancel();
    _ticker = null;
  }

  Duration get _clampedElapsed {
    final value = _stopwatch?.elapsed ?? elapsed;
    final limit = Duration(seconds: durationSeconds);
    return value > limit ? limit : value;
  }

  void _setStatus(MotionGameStatus next) {
    status = next;
    notifyListeners();
  }

  void _onMotionStateChanged(bool guarded, bool warning) {
    if (_isDisposed) return;
    isCameraGuarded = guarded;
    isCameraWarning = warning;
    if (guarded) {
      _cancelBodyReadyTimer();
      leftLane = null;
      rightLane = null;
      if (gameType != MotionGameType.pacDots) {
        playerX = null;
        playerY = null;
      }
    }
    notifyListeners();
  }

  Future<void> _processFrame(CameraImage image, {DateTime? capturedAt}) async {
    if (_isDisposed) return;
    final frameCapturedAt = capturedAt ?? DateTime.now();
    if (_isProcessingFrame) {
      if (gameType == MotionGameType.pacDots) {
        // Keep only the newest frame for the latency-sensitive game. Old
        // frames would make a large movement look like a delayed movement.
        _pendingPacDotFrame = image;
        _pendingPacDotFrameCapturedAt = frameCapturedAt;
      }
      return;
    }
    final detector = _poseDetector;
    final camera = _cameraController;
    if (detector == null || camera == null) return;
    _isProcessingFrame = true;
    try {
      final inputImage = _inputImageFromCameraImage(image, camera);
      if (inputImage == null) return;
      final poses = await detector.processImage(inputImage);
      if (_isDisposed) return;
      if (poses.isEmpty) {
        if (gameType == MotionGameType.pacDots) {
          _predictPacDotAnchor();
        }
        _cancelBodyReadyTimer();
        _setPoseState(reliable: false, fullBody: false, bothFeet: false);
        return;
      }

      final landmarks = poses.first.landmarks;
      final leftShoulder = _visibleForGame(
        landmarks[PoseLandmarkType.leftShoulder],
      );
      final rightShoulder = _visibleForGame(
        landmarks[PoseLandmarkType.rightShoulder],
      );
      final leftHip = _visibleForGame(landmarks[PoseLandmarkType.leftHip]);
      final rightHip = _visibleForGame(landmarks[PoseLandmarkType.rightHip]);
      final leftKnee = _visible(landmarks[PoseLandmarkType.leftKnee]);
      final rightKnee = _visible(landmarks[PoseLandmarkType.rightKnee]);
      final leftFoot = _footX(landmarks, left: true, image: image);
      final rightFoot = _footX(landmarks, left: false, image: image);
      final fullBody =
          leftHip != null &&
          rightHip != null &&
          leftKnee != null &&
          rightKnee != null &&
          leftFoot != null &&
          rightFoot != null;
      final upperBody =
          leftShoulder != null &&
          rightShoulder != null &&
          leftHip != null &&
          rightHip != null;
      final pacDotLandmarks = [
        leftShoulder,
        rightShoulder,
        leftHip,
        rightHip,
      ].whereType<PoseLandmark>().toList();
      final pacDotReliability = pacDotLandmarks.isEmpty
          ? 0.0
          : pacDotLandmarks
                    .map((point) => point.likelihood)
                    .reduce((a, b) => a + b) /
                pacDotLandmarks.length;
      final pacDotAnchorAvailable =
          leftShoulder != null ||
          rightShoulder != null ||
          (leftHip != null && rightHip != null);
      final bodyLandmarkReliability = gameType == MotionGameType.pacDots
          ? pacDotReliability
          : ((leftHip?.likelihood ?? 0) +
                    (rightHip?.likelihood ?? 0) +
                    (leftKnee?.likelihood ?? 0) +
                    (rightKnee?.likelihood ?? 0)) /
                4;
      final reliable = gameType == MotionGameType.pacDots
          ? pacDotAnchorAvailable &&
                bodyLandmarkReliability >= _pacDotMinLikelihood
          : fullBody && bodyLandmarkReliability >= 0.45;
      if (!reliable) {
        if (gameType == MotionGameType.pacDots) {
          _predictPacDotAnchor();
        }
        _cancelBodyReadyTimer();
        _setPoseState(reliable: false, fullBody: false, bothFeet: false);
        return;
      }

      if (gameType == MotionGameType.rhythm) {
        _leftFootX = _smooth(_leftFootX, leftFoot!);
        _rightFootX = _smooth(_rightFootX, rightFoot!);
        leftLane = _laneFor(_leftFootX!);
        rightLane = _laneFor(_rightFootX!);
      } else {
        leftLane = null;
        rightLane = null;
      }
      final bodyCenter = _bodyCenter(
        landmarks,
        image,
        minLikelihood: gameType == MotionGameType.pacDots
            ? _pacDotMinLikelihood
            : 0.45,
      );
      if (bodyCenter != null) {
        if (gameType == MotionGameType.pacDots) {
          _updatePacDotAnchor(bodyCenter, capturedAt: frameCapturedAt);
        } else {
          playerX = _smooth(playerX, bodyCenter.$1);
          playerY = _smooth(playerY, bodyCenter.$2);
        }
      }
      _setPoseState(
        reliable: true,
        fullBody: gameType == MotionGameType.pacDots ? upperBody : fullBody,
        bothFeet: gameType == MotionGameType.pacDots || fullBody,
      );
      if (status == MotionGameStatus.waitingForBody &&
          _bodyReadyTimer == null) {
        _bodyReadyTimer = Timer(const Duration(milliseconds: 600), () {
          _bodyReadyTimer = null;
          if (!_isDisposed &&
              status == MotionGameStatus.waitingForBody &&
              hasBodyReady) {
            _startCountdown();
          }
        });
      }
    } catch (_) {
      if (gameType == MotionGameType.pacDots) {
        _predictPacDotAnchor();
      }
      _cancelBodyReadyTimer();
      _setPoseState(reliable: false, fullBody: false, bothFeet: false);
    } finally {
      _isProcessingFrame = false;
      if (gameType == MotionGameType.pacDots) {
        final pendingFrame = _pendingPacDotFrame;
        final pendingFrameCapturedAt = _pendingPacDotFrameCapturedAt;
        _pendingPacDotFrame = null;
        _pendingPacDotFrameCapturedAt = null;
        if (pendingFrame != null && !_isDisposed) {
          unawaited(
            _processFrame(pendingFrame, capturedAt: pendingFrameCapturedAt),
          );
        }
      }
    }
  }

  InputImage? _inputImageFromCameraImage(
    CameraImage image,
    CameraController camera,
  ) {
    if (image.planes.isEmpty) return null;
    final format = InputImageFormatValue.fromRawValue(image.format.raw);
    if (format == null || format != InputImageFormat.bgra8888) return null;
    final rotation = InputImageRotationValue.fromRawValue(
      camera.description.sensorOrientation,
    );
    if (rotation == null) return null;
    final plane = image.planes.first;
    return InputImage.fromBytes(
      bytes: plane.bytes,
      metadata: InputImageMetadata(
        size: Size(image.width.toDouble(), image.height.toDouble()),
        rotation: rotation,
        format: format,
        bytesPerRow: plane.bytesPerRow,
      ),
    );
  }

  PoseLandmark? _visible(PoseLandmark? point) {
    if (point == null || point.likelihood < 0.45) return null;
    return point;
  }

  PoseLandmark? _visibleForGame(PoseLandmark? point) {
    if (gameType == MotionGameType.pacDots) {
      if (point == null || point.likelihood < _pacDotMinLikelihood) {
        return null;
      }
      return point;
    }
    return _visible(point);
  }

  double? _footX(
    Map<PoseLandmarkType, PoseLandmark> landmarks, {
    required bool left,
    required CameraImage image,
  }) {
    final points = [
      landmarks[left
          ? PoseLandmarkType.leftAnkle
          : PoseLandmarkType.rightAnkle],
      landmarks[left ? PoseLandmarkType.leftHeel : PoseLandmarkType.rightHeel],
      landmarks[left
          ? PoseLandmarkType.leftFootIndex
          : PoseLandmarkType.rightFootIndex],
    ].whereType<PoseLandmark>().where((point) => point.likelihood >= 0.45);
    final visible = points.toList();
    if (visible.isEmpty || image.width == 0) return null;
    final raw =
        visible.map((point) => point.x).reduce((a, b) => a + b) /
        visible.length /
        image.width;
    // The front-camera preview is horizontally flipped, so map the ML Kit
    // coordinate into the same left/right direction as the displayed preview.
    return _cameraDescription.lensDirection == CameraLensDirection.front
        ? 1 - raw
        : raw;
  }

  (double, double)? _bodyCenter(
    Map<PoseLandmarkType, PoseLandmark> landmarks,
    CameraImage image, {
    double minLikelihood = 0.45,
  }) {
    if (image.width == 0 || image.height == 0) return null;
    final leftShoulder = landmarks[PoseLandmarkType.leftShoulder];
    final rightShoulder = landmarks[PoseLandmarkType.rightShoulder];
    final visibleShoulders = [leftShoulder, rightShoulder]
        .whereType<PoseLandmark>()
        .where((point) => point.likelihood >= minLikelihood)
        .toList();
    final visibleHips =
        [
              landmarks[PoseLandmarkType.leftHip],
              landmarks[PoseLandmarkType.rightHip],
            ]
            .whereType<PoseLandmark>()
            .where((point) => point.likelihood >= minLikelihood)
            .toList();

    // A large movement can temporarily hide both shoulders while both hips
    // remain visible. Reconstruct a chest point from the cached torso offset
    // instead of freezing the character at its last successful observation.
    if (gameType == MotionGameType.pacDots && visibleShoulders.isEmpty) {
      if (visibleHips.length < 2) return null;
      final hipX =
          visibleHips.map((point) => point.x).reduce((a, b) => a + b) /
          visibleHips.length;
      final hipY =
          visibleHips.map((point) => point.y).reduce((a, b) => a + b) /
          visibleHips.length;
      final hipAnchor = normalizeMotionAnchor(
        x: hipX,
        y: hipY,
        imageWidth: image.width.toDouble(),
        imageHeight: image.height.toDouble(),
        mirrorX: _cameraDescription.lensDirection == CameraLensDirection.front,
        allowOutside: true,
      );
      final chestToHip = _pacDotChestToHipOffset ?? (0.0, -0.14);
      return (
        _clampPacDotCoordinate(hipAnchor.$1 + chestToHip.$1),
        _clampPacDotCoordinate(hipAnchor.$2 + chestToHip.$2),
      );
    }

    if (visibleShoulders.isEmpty) return null;

    final shoulderX = gameType == MotionGameType.pacDots
        ? _pacDotShoulderCenterX(
            leftShoulder: visibleShoulders.contains(leftShoulder)
                ? leftShoulder
                : null,
            rightShoulder: visibleShoulders.contains(rightShoulder)
                ? rightShoulder
                : null,
            imageWidth: image.width.toDouble(),
          )
        : visibleShoulders.map((point) => point.x).reduce((a, b) => a + b) /
              visibleShoulders.length;
    final shoulderY =
        visibleShoulders.map((point) => point.y).reduce((a, b) => a + b) /
        visibleShoulders.length;

    double rawX = shoulderX;
    double rawY = shoulderY;
    if (gameType == MotionGameType.pacDots) {
      final shoulderAnchor = normalizeMotionAnchor(
        x: shoulderX,
        y: shoulderY,
        imageWidth: image.width.toDouble(),
        imageHeight: image.height.toDouble(),
        mirrorX: _cameraDescription.lensDirection == CameraLensDirection.front,
        allowOutside: true,
      );
      if (visibleHips.length >= 2) {
        final hipX =
            visibleHips.map((point) => point.x).reduce((a, b) => a + b) /
            visibleHips.length;
        final hipY =
            visibleHips.map((point) => point.y).reduce((a, b) => a + b) /
            visibleHips.length;
        final hipAnchor = normalizeMotionAnchor(
          x: hipX,
          y: hipY,
          imageWidth: image.width.toDouble(),
          imageHeight: image.height.toDouble(),
          mirrorX:
              _cameraDescription.lensDirection == CameraLensDirection.front,
          allowOutside: true,
        );
        // Anchor the character on the chest instead of the geometric torso
        // center, matching the reference animation's chest placement.
        final hipBasedAnchor = normalizeMotionAnchor(
          x: shoulderX * 0.75 + hipX * 0.25,
          y: shoulderY + (hipY - shoulderY) * 0.28,
          imageWidth: image.width.toDouble(),
          imageHeight: image.height.toDouble(),
          mirrorX:
              _cameraDescription.lensDirection == CameraLensDirection.front,
          allowOutside: true,
        );
        final nextOffset = (
          hipBasedAnchor.$1 - shoulderAnchor.$1,
          hipBasedAnchor.$2 - shoulderAnchor.$2,
        );
        final previousOffset = _pacDotChestOffset;
        _pacDotChestOffset = previousOffset == null
            ? nextOffset
            : (
                previousOffset.$1 * 0.65 + nextOffset.$1 * 0.35,
                previousOffset.$2 * 0.65 + nextOffset.$2 * 0.35,
              );
        _pacDotChestToHipOffset = (
          hipBasedAnchor.$1 - hipAnchor.$1,
          hipBasedAnchor.$2 - hipAnchor.$2,
        );
      }

      final offset =
          _pacDotChestOffset ??
          (0.0, math.max(0.06, _shoulderWidth(visibleShoulders, image) * 0.35));
      return (
        _clampPacDotCoordinate(shoulderAnchor.$1 + offset.$1),
        _clampPacDotCoordinate(shoulderAnchor.$2 + offset.$2),
      );
    } else {
      final points = [
        landmarks[PoseLandmarkType.leftShoulder],
        landmarks[PoseLandmarkType.rightShoulder],
        landmarks[PoseLandmarkType.leftHip],
        landmarks[PoseLandmarkType.rightHip],
      ].whereType<PoseLandmark>().where((point) => point.likelihood >= 0.45);
      final visible = points.toList();
      if (visible.isEmpty) return null;
      rawX =
          visible.map((point) => point.x).reduce((a, b) => a + b) /
          visible.length;
      rawY =
          visible.map((point) => point.y).reduce((a, b) => a + b) /
          visible.length;
    }
    final mirrorX =
        _cameraDescription.lensDirection == CameraLensDirection.front;
    return normalizeMotionAnchor(
      x: rawX,
      y: rawY,
      imageWidth: image.width.toDouble(),
      imageHeight: image.height.toDouble(),
      mirrorX: mirrorX,
      allowOutside: gameType == MotionGameType.pacDots,
    );
  }

  double _pacDotShoulderCenterX({
    required PoseLandmark? leftShoulder,
    required PoseLandmark? rightShoulder,
    required double imageWidth,
  }) {
    if (leftShoulder != null && rightShoulder != null) {
      final width = (leftShoulder.x - rightShoulder.x).abs() / imageWidth;
      if (width > 0.01) {
        _pacDotShoulderWidth = width;
        _pacDotLeftShoulderIsLowerX = leftShoulder.x < rightShoulder.x;
      }
      return (leftShoulder.x + rightShoulder.x) / 2;
    }

    final single = leftShoulder ?? rightShoulder;
    if (single == null) return _pacDotLastRawAnchor?.$1 ?? imageWidth / 2;
    final width = (_pacDotShoulderWidth ?? 0.18) * imageWidth / 2;
    final leftIsLowerX = _pacDotLeftShoulderIsLowerX;
    if (leftIsLowerX == null) {
      return _pacDotLastRawAnchor?.$1 ?? single.x;
    }
    final isLeftShoulder = leftShoulder != null;
    final centerOffset = isLeftShoulder
        ? (leftIsLowerX ? width : -width)
        : (leftIsLowerX ? -width : width);
    return single.x + centerOffset;
  }

  double _shoulderWidth(List<PoseLandmark> shoulders, CameraImage image) {
    if (shoulders.length < 2 || image.width == 0) return 0.18;
    return (shoulders[0].x - shoulders[1].x).abs() / image.width;
  }

  void _updatePacDotAnchor(
    (double, double) next, {
    required DateTime capturedAt,
  }) {
    final now = DateTime.now();
    final previousVisibleX = playerX;
    final previousVisibleY = playerY;
    final previous = _pacDotLastRawAnchor;
    final previousAt = _pacDotLastObservationAt;
    var movement = 0.0;

    if (previous != null && previousAt != null) {
      final elapsedSeconds =
          (capturedAt.difference(previousAt).inMicroseconds / 1e6)
              .clamp(0.016, 0.25)
              .toDouble();
      final rawVelocity = (
        (next.$1 - previous.$1) / elapsedSeconds,
        (next.$2 - previous.$2) / elapsedSeconds,
      );
      final rawSpeed = math.sqrt(
        rawVelocity.$1 * rawVelocity.$1 + rawVelocity.$2 * rawVelocity.$2,
      );
      final velocityScale = rawSpeed > _pacDotMaxVelocity
          ? _pacDotMaxVelocity / rawSpeed
          : 1.0;
      final limitedVelocity = (
        rawVelocity.$1 * velocityScale,
        rawVelocity.$2 * velocityScale,
      );
      movement = math.sqrt(
        (next.$1 - previous.$1) * (next.$1 - previous.$1) +
            (next.$2 - previous.$2) * (next.$2 - previous.$2),
      );
      final oldVelocity = _pacDotVelocity;
      _pacDotVelocity = oldVelocity == null
          ? limitedVelocity
          : (
              oldVelocity.$1 * 0.35 + limitedVelocity.$1 * 0.65,
              oldVelocity.$2 * 0.35 + limitedVelocity.$2 * 0.65,
            );
    } else {
      _pacDotVelocity = (0, 0);
    }

    _pacDotLastRawAnchor = next;
    _pacDotLastObservationAt = capturedAt;
    _pacDotLastPredictionAt = capturedAt;

    // Let large movements catch up quickly while retaining a little filtering
    // for small movements, which keeps the character from visibly jittering.
    final recoveredAfterGap =
        previousAt != null &&
        capturedAt.difference(previousAt).inMilliseconds >= 220;
    final sampleWeight = recoveredAfterGap
        ? 1.0
        : movement >= 0.08
        ? 0.96
        : movement >= 0.03
        ? 0.91
        : _pacDotCurrentSampleWeight;
    playerX = _smooth(playerX, next.$1, currentSampleWeight: sampleWeight);
    playerY = _smooth(playerY, next.$2, currentSampleWeight: sampleWeight);
    _recordPacDotTrailPoint(previousVisibleX, previousVisibleY, now);
    _updatePacDotGameAtCurrentPosition();
    // ML Kit returns a pose after the camera frame was captured. Catch the
    // character up to the current wall-clock time immediately, instead of
    // waiting for the next camera frame and leaving the hitbox behind it.
    _predictPacDotAnchor(forceCurrent: true);
  }

  void _predictPacDotAnchor({bool forceCurrent = false}) {
    if (gameType != MotionGameType.pacDots) return;
    final observedAt = _pacDotLastObservationAt;
    final velocity = _pacDotVelocity;
    if (observedAt == null || velocity == null) return;

    final now = DateTime.now();
    final ageMs = now.difference(observedAt).inMilliseconds;
    if (ageMs <= 0 || ageMs > _pacDotPredictionGraceMs) return;
    final previousVisibleX = playerX;
    final previousVisibleY = playerY;
    final previousUpdateAt = _pacDotLastPredictionAt ?? observedAt;
    final elapsedSeconds =
        now.difference(previousUpdateAt).inMicroseconds / 1e6;
    if (elapsedSeconds <= 0) return;

    final decay = forceCurrent
        ? 1.0
        : (1 - ageMs / _pacDotPredictionGraceMs).clamp(0.0, 1.0).toDouble();
    playerX = _clampPacDotCoordinate(
      (playerX ?? _pacDotLastRawAnchor!.$1) +
          velocity.$1 * elapsedSeconds * decay,
    );
    playerY = _clampPacDotCoordinate(
      (playerY ?? _pacDotLastRawAnchor!.$2) +
          velocity.$2 * elapsedSeconds * decay,
    );
    _pacDotLastPredictionAt = now;
    _recordPacDotTrailPoint(previousVisibleX, previousVisibleY, now);
    _updatePacDotGameAtCurrentPosition();
  }

  double _clampPacDotCoordinate(double value) {
    return value.clamp(-0.12, 1.12).toDouble();
  }

  void _recordPacDotTrailPoint(double? x, double? y, DateTime createdAt) {
    if (gameType != MotionGameType.pacDots || x == null || y == null) return;

    _pacDotTrail.removeWhere(
      (sample) =>
          createdAt.difference(sample.createdAt).inMilliseconds >=
          _pacDotTrailLifetimeMs,
    );
    final last = _pacDotTrail.isEmpty ? null : _pacDotTrail.last;
    if (last != null) {
      final distance = math.sqrt(
        (x - last.x) * (x - last.x) + (y - last.y) * (y - last.y),
      );
      if (distance < 0.008) return;
    }
    _pacDotTrail.add(_PacDotTrailSample(x: x, y: y, createdAt: createdAt));
    while (_pacDotTrail.length > _pacDotTrailMaxSamples) {
      _pacDotTrail.removeAt(0);
    }
  }

  void _resetPacDotTracking() {
    if (gameType != MotionGameType.pacDots) return;
    _pendingPacDotFrame = null;
    _pendingPacDotFrameCapturedAt = null;
    _pacDotTrail.clear();
    _pacDotLastRawAnchor = null;
    _pacDotChestOffset = null;
    _pacDotChestToHipOffset = null;
    _pacDotShoulderWidth = null;
    _pacDotLeftShoulderIsLowerX = null;
    _pacDotVelocity = null;
    _pacDotLastObservationAt = null;
    _pacDotLastPredictionAt = null;
  }

  double _smooth(
    double? previous,
    double current, {
    double? currentSampleWeight,
  }) {
    if (previous == null) return current;
    final weight = currentSampleWeight ?? 0.65;
    return previous * (1 - weight) + current * weight;
  }

  int _laneFor(double x) {
    if (x <= 0) return 0;
    if (x >= 1) return laneCount - 1;
    return (x * laneCount).floor();
  }

  void _setPoseState({
    required bool reliable,
    required bool fullBody,
    required bool bothFeet,
  }) {
    isPoseReliable = reliable;
    hasFullBody = fullBody;
    hasBothFeet = bothFeet;
    if (!reliable) {
      leftLane = null;
      rightLane = null;
      _leftFootX = null;
      _rightFootX = null;
      if (gameType != MotionGameType.pacDots) {
        playerX = null;
        playerY = null;
      }
    }
    notifyListeners();
  }

  void _cancelBodyReadyTimer() {
    _bodyReadyTimer?.cancel();
    _bodyReadyTimer = null;
  }

  Future<void> _stopCameraStream() async {
    _pendingPacDotFrame = null;
    _pendingPacDotFrameCapturedAt = null;
    final camera = _cameraController;
    if (camera == null) return;
    if (camera.value.isStreamingImages) {
      try {
        await camera.stopImageStream();
      } on Exception {
        // The camera may already be released during route teardown.
      }
    }
  }

  Future<void> _playHitSound() async {
    if (_isDisposed || status != MotionGameStatus.playing) return;
    try {
      await _hitSoundPlayer.stop();
      if (_isDisposed || status != MotionGameStatus.playing) return;
      await _hitSoundPlayer.play(
        AssetSource(TrainingAudioAssets.jump),
        volume: _hitSoundVolume,
      );
    } on Exception {
      // Feedback audio is optional and must never interrupt scoring.
    }
  }

  void _syncPacDotLevelCountdownAudio() {
    final pacDot = pacDotEngine;
    if (pacDot == null) return;
    final countdown = pacDotLevelCountdown;
    if (countdown == 0 ||
        _pacDotLevelCountdownAudioLevel == pacDot.currentLevel) {
      if (countdown == 0) return;
    } else {
      _pacDotLevelCountdownAudioLevel = pacDot.currentLevel;
      _pacDotLevelCountdownVoiceValue = 0;
      unawaited(_startPacDotLevelCountdownAudio());
    }
    if (_pacDotLevelCountdownVoiceValue == countdown) return;
    _pacDotLevelCountdownVoiceValue = countdown;
    unawaited(_playPacDotLevelCountdownVoice(countdown, pacDot.currentLevel));
  }

  Future<void> _startPacDotLevelCountdownAudio() async {
    if (_isDisposed ||
        gameType != MotionGameType.pacDots ||
        status != MotionGameStatus.playing) {
      return;
    }
    try {
      await _pacDotLevelCountdownPlayer.stop();
      if (_isDisposed ||
          gameType != MotionGameType.pacDots ||
          status != MotionGameStatus.playing) {
        return;
      }
      await _pacDotLevelCountdownPlayer.setReleaseMode(ReleaseMode.loop);
      await _pacDotLevelCountdownPlayer.setPlaybackRate(
        _pacDotLevelCountdownPlaybackRate,
      );
      if (_isDisposed ||
          gameType != MotionGameType.pacDots ||
          status != MotionGameStatus.playing) {
        return;
      }
      await _pacDotLevelCountdownPlayer.play(
        AssetSource(TrainingAudioAssets.pacDotLevelTick),
        volume: 0.95,
      );
    } on Exception {
      // The countdown sound is optional and must never interrupt the game.
    }
  }

  Future<void> _stopPacDotLevelCountdownAudio() async {
    _pacDotLevelCountdownAudioLevel = 0;
    _pacDotLevelCountdownVoiceValue = 0;
    try {
      await _pacDotLevelCountdownPlayer.stop();
    } on Exception {
      // The player may already be released during route teardown.
    }
  }

  Future<void> _playPacDotLevelCountdownVoice(int value, int level) async {
    if (_isDisposed ||
        gameType != MotionGameType.pacDots ||
        status != MotionGameStatus.playing) {
      return;
    }
    final asset = TrainingAudioAssets.countdownByValue[value];
    if (asset == null) return;
    try {
      await _countdownPlayer.stop();
      await _countdownPlayer.setReleaseMode(ReleaseMode.release);
      await _countdownPlayer.setPlaybackRate(1.0);
      if (_isDisposed ||
          gameType != MotionGameType.pacDots ||
          status != MotionGameStatus.playing ||
          pacDotEngine?.currentLevel != level ||
          pacDotLevelCountdown != value) {
        return;
      }
      await _countdownPlayer.play(AssetSource(asset), volume: 0.95);
    } on Exception {
      // The countdown voice is optional and must never interrupt the game.
    }
  }

  Future<void> _startBackgroundMusic() async {
    try {
      await _backgroundMusicPlayer.setReleaseMode(ReleaseMode.loop);
      await _backgroundMusicPlayer.play(
        AssetSource(TrainingAudioAssets.backgroundMusic),
        volume: _backgroundMusicVolume,
      );
    } on Exception {
      // Missing BGM must never prevent the game from starting.
    }
  }

  Future<void> _stopAudio() async {
    await Future.wait([
      _backgroundMusicPlayer.stop(),
      _countdownPlayer.stop(),
      _pacDotLevelTransitionVoicePlayer.stop(),
      _stopPacDotLevelCountdownAudio(),
      _hitSoundPlayer.stop(),
    ]);
  }

  Future<void> _disposeAudio() async {
    try {
      await _stopAudio();
    } on Exception {
      // Continue disposing every player even if one stop operation fails.
    }
    await Future.wait([
      _backgroundMusicPlayer.dispose(),
      _countdownPlayer.dispose(),
      _pacDotLevelTransitionVoicePlayer.dispose(),
      _pacDotLevelCountdownPlayer.dispose(),
      _hitSoundPlayer.dispose(),
    ]);
  }
}

class _MotionGameMotionGuard {
  static const _channel = MethodChannel('jumping_rhythm/motion');

  Timer? _timer;

  Future<void> start(
    void Function(bool guarded, bool warning) onChanged,
  ) async {
    try {
      await _channel.invokeMethod<bool>('start');
      _timer?.cancel();
      _timer = Timer.periodic(const Duration(milliseconds: 220), (_) async {
        try {
          final state = await _channel.invokeMapMethod<String, Object?>(
            'getMotionState',
          );
          onChanged(
            state?['guarded'] as bool? ?? false,
            state?['warning'] as bool? ?? false,
          );
        } on Exception {
          // Pose reliability remains the fallback when Core Motion is absent.
        }
      });
    } on Exception {
      // Device motion is optional for gameplay.
    }
  }

  Future<void> stop() async {
    _timer?.cancel();
    _timer = null;
    try {
      await _channel.invokeMethod<void>('stop');
    } on Exception {
      // The native channel may be unavailable in widget tests.
    }
  }
}

class MotionGamePage extends StatefulWidget {
  const MotionGamePage({
    this.gameType = MotionGameType.pacDots,
    this.weightKg = 0,
    super.key,
  });

  final MotionGameType gameType;
  final double weightKg;

  @override
  State<MotionGamePage> createState() => _MotionGamePageState();
}

class _MotionGamePageState extends State<MotionGamePage>
    with WidgetsBindingObserver {
  int _durationSeconds = 60;
  int _speedBpm = 70;
  int _laneCount = 4;
  late MotionGameController _controller;
  bool _personalRecordCheckStarted = false;
  bool _isPersonalRecord = false;
  VideoPlayerController? _fruitPreviewController;
  Future<void>? _fruitPreviewInitialization;
  int _fruitPreviewLoadGeneration = 0;
  bool _fruitPreviewFailed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controller = MotionGameController(
      durationSeconds: _durationSeconds,
      gameType: widget.gameType,
    );
    _controller.addListener(_checkForPersonalRecord);
    if (_isPacDots) {
      _fruitPreviewInitialization = _initializeFruitPreview();
    }
  }

  bool get _isPacDots => widget.gameType == MotionGameType.pacDots;
  String get _gameTitle => _isPacDots ? '水果吃吃吃' : '节奏跳跳乐';
  String get _gameDescription =>
      _isPacDots ? '5关闯关，吃够水果再挑战下一关' : '跟着节奏踩格子，踩得准就得分';

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _fruitPreviewLoadGeneration += 1;
    unawaited(_fruitPreviewController?.dispose());
    _controller.removeListener(_checkForPersonalRecord);
    _controller.dispose();
    super.dispose();
  }

  void _checkForPersonalRecord() {
    final result = _controller.result;
    if (_controller.status != MotionGameStatus.finished ||
        result == null ||
        _personalRecordCheckStarted) {
      return;
    }
    _personalRecordCheckStarted = true;
    unawaited(_savePersonalRecord(result));
  }

  Future<void> _savePersonalRecord(MotionGameResult result) async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final category = result.gameType == MotionGameType.pacDots
          ? 'pac_dots'
          : 'rhythm_${_durationSeconds}_${result.speedBpm}_${result.laneCount}';
      final key = 'motion_game_personal_best_$category';
      final previousBest = preferences.getInt(key) ?? 0;
      final isNewRecord = result.score > previousBest && result.score > 0;
      if (isNewRecord) await preferences.setInt(key, result.score);
      if (!mounted) return;
      setState(() => _isPersonalRecord = isNewRecord);
    } catch (_) {
      // A local record lookup should never prevent the result screen opening.
    }
  }

  Future<void> _initializeFruitPreview() async {
    final generation = ++_fruitPreviewLoadGeneration;
    final controller = VideoPlayerController.asset(_fruitPreviewAsset);
    try {
      await controller.initialize();
      await controller.setLooping(true);
      await controller.setVolume(0);
      if (!mounted || generation != _fruitPreviewLoadGeneration) {
        await controller.dispose();
        return;
      }
      await controller.play();
      if (!mounted || generation != _fruitPreviewLoadGeneration) {
        await controller.dispose();
        return;
      }
      _fruitPreviewController = controller;
      setState(() {});
    } catch (_) {
      await controller.dispose();
      if (!mounted || generation != _fruitPreviewLoadGeneration) return;
      _fruitPreviewController = null;
      setState(() => _fruitPreviewFailed = true);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if ((state == AppLifecycleState.inactive ||
            state == AppLifecycleState.paused) &&
        _controller.status == MotionGameStatus.playing) {
      _controller.pause();
    }
  }

  @override
  Widget build(BuildContext context) {
    final canPop =
        _controller.status != MotionGameStatus.playing &&
        _controller.status != MotionGameStatus.paused;
    return PopScope<void>(
      canPop: canPop,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && !canPop) unawaited(_confirmFinish());
      },
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final usesLightSurface =
              _isPacDots &&
              (_controller.status == MotionGameStatus.setup ||
                  _controller.status == MotionGameStatus.ready ||
                  _controller.status == MotionGameStatus.finished);
          final systemUiStyle = usesLightSurface
              ? const SystemUiOverlayStyle(
                  statusBarColor: _resultBackground,
                  statusBarIconBrightness: Brightness.dark,
                  statusBarBrightness: Brightness.light,
                  systemNavigationBarColor: _resultBackground,
                  systemNavigationBarIconBrightness: Brightness.dark,
                  systemNavigationBarDividerColor: _resultBackground,
                )
              : const SystemUiOverlayStyle(
                  statusBarColor: _gameBackground,
                  statusBarIconBrightness: Brightness.light,
                  statusBarBrightness: Brightness.dark,
                  systemNavigationBarColor: _gameBackground,
                  systemNavigationBarIconBrightness: Brightness.light,
                  systemNavigationBarDividerColor: _gameBackground,
                );
          final pageBackground = usesLightSurface
              ? _resultBackground
              : _gameBackground;

          return AnnotatedRegion<SystemUiOverlayStyle>(
            value: systemUiStyle,
            child: _isPacDots && _controller.status == MotionGameStatus.finished
                ? _buildFruitResultPage(context)
                : Scaffold(
                    backgroundColor: pageBackground,
                    body: SafeArea(child: _buildBody(context)),
                  ),
          );
        },
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    switch (_controller.status) {
      case MotionGameStatus.setup:
      case MotionGameStatus.ready:
        return _buildSettings(context);
      case MotionGameStatus.initializing:
        return _buildLoading();
      case MotionGameStatus.failed:
        return _buildFailure(context);
      case MotionGameStatus.finished:
        return _buildResult(context);
      case MotionGameStatus.waitingForBody:
      case MotionGameStatus.countdown:
        return _buildDetectionStage(context);
      case MotionGameStatus.levelTransition:
      case MotionGameStatus.playing:
      case MotionGameStatus.paused:
        return _buildPlaying(context);
    }
  }

  Widget _buildLoading() {
    return const Center(child: CircularProgressIndicator(color: _gameAccent));
  }

  Widget _buildFailure(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.videocam_off_rounded,
              color: _gameAccent,
              size: 52,
            ),
            const SizedBox(height: 16),
            Text(
              '$_gameTitle暂时无法启动',
              style: TextStyle(
                color: Colors.white,
                fontSize: 22,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _controller.errorMessage ?? '请检查摄像头权限后重试。',
              textAlign: TextAlign.center,
              style: const TextStyle(color: _gameMuted, height: 1.5),
            ),
            const SizedBox(height: 22),
            FilledButton(
              onPressed: () => unawaited(_controller.retry()),
              style: FilledButton.styleFrom(backgroundColor: _gameAccent),
              child: const Text('重试'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('返回'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSettings(BuildContext context) {
    if (_isPacDots) return _buildFruitPreGamePage(context);

    return Column(
      children: [
        _buildHeader(
          title: _gameTitle,
          onBack: () => Navigator.of(context).pop(),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildSettingsIntro(),
                const SizedBox(height: 14),
                _buildSettingsPanel(),
                const SizedBox(height: 14),
                _buildDetectionTip(),
                const SizedBox(height: 22),
                SizedBox(
                  height: 56,
                  child: FilledButton(
                    key: const Key('motion-game-start-button'),
                    onPressed: _controller.canStart
                        ? () => unawaited(_startSelectedGame())
                        : null,
                    style: FilledButton.styleFrom(
                      backgroundColor: _gameAccent,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(28),
                      ),
                    ),
                    child: const Text(
                      '开始识别',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildFruitPreGamePage(BuildContext context) {
    return Scaffold(
      backgroundColor: _resultBackground,
      appBar: AppBar(
        backgroundColor: _resultBackground,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title: const Text('录制前提醒'),
        centerTitle: true,
        leading: IconButton(
          tooltip: '返回',
          icon: const Icon(Icons.arrow_back_ios_new_rounded),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                '动作准备',
                style: TextStyle(
                  color: _resultMuted,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 5),
              const Text(
                '跟着示例动作移动',
                style: TextStyle(
                  color: _resultText,
                  fontSize: 24,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 18),
              Expanded(child: _buildFruitPreviewCard()),
              const SizedBox(height: 14),
              const Text(
                '站到画面中央，保持上半身入框',
                style: TextStyle(
                  color: _resultText,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 5),
              const Text(
                '点击开始后会自动检测上半身，准备好就开始吃水果',
                style: TextStyle(
                  color: _resultMuted,
                  fontSize: 14,
                  height: 1.45,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 12),
              _buildFruitChallengeSummaryLight(),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  key: const Key('motion-game-start-button'),
                  onPressed: _controller.canStart
                      ? () => unawaited(_startSelectedGame())
                      : null,
                  icon: const Icon(Icons.videocam_rounded),
                  label: const Text('确认，开始游戏'),
                  style: FilledButton.styleFrom(
                    backgroundColor: _resultOrange,
                    foregroundColor: Colors.white,
                    minimumSize: const Size.fromHeight(56),
                    shape: const StadiumBorder(),
                    textStyle: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFruitPreviewCard() {
    final controller = _fruitPreviewController;
    final isLoading =
        _fruitPreviewInitialization != null &&
        controller == null &&
        !_fruitPreviewFailed;
    return DecoratedBox(
      key: const Key('fruit-pre-game-page'),
      decoration: BoxDecoration(
        color: _resultPanel,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _resultBorder),
        boxShadow: const [
          BoxShadow(
            color: Color(0x10000000),
            blurRadius: 12,
            offset: Offset(0, 5),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final showsVideo =
                controller != null && controller.value.isInitialized;
            return Stack(
              fit: StackFit.expand,
              children: [
                const ColoredBox(color: Color(0xfff1f3f5)),
                if (showsVideo)
                  Center(
                    child: AspectRatio(
                      aspectRatio: controller.value.aspectRatio,
                      child: VideoPlayer(
                        controller,
                        key: const Key('fruit-example-video'),
                      ),
                    ),
                  )
                else if (_fruitPreviewFailed)
                  _buildFruitPreviewFallback()
                else if (isLoading)
                  const Center(
                    child: CircularProgressIndicator(color: _resultOrange),
                  ),
                if (showsVideo)
                  Positioned(
                    left: 14,
                    right: 14,
                    bottom: 14,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.58),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 9,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.play_circle_outline_rounded,
                              color: Colors.white,
                              size: 18,
                            ),
                            SizedBox(width: 7),
                            Text(
                              '示例动作循环播放',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildFruitPreviewFallback() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: 240,
              child: ColorFiltered(
                colorFilter: const ColorFilter.mode(
                  _resultText,
                  BlendMode.srcIn,
                ),
                child: Image.asset(
                  'assets/motion_game/fruit_body_outline.png',
                  key: const Key('fruit-action-preview-outline'),
                  fit: BoxFit.contain,
                ),
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              '示例视频暂时无法播放，请按提示准备',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: _resultMuted,
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFruitChallengeSummaryLight() {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xfffff4ec),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _resultOrange.withValues(alpha: 0.45)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            const Icon(Icons.flag_rounded, color: _resultOrange, size: 20),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: const [
                  Text(
                    '5 关闯关 · 每关 60 秒',
                    style: TextStyle(
                      color: _resultText,
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  SizedBox(height: 3),
                  Text(
                    '目标：24 / 36 / 48 / 60 / 72 个水果',
                    style: TextStyle(
                      color: _resultMuted,
                      fontSize: 12,
                      height: 1.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSettingsIntro() {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: _gamePanel,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: _gameCyan.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: SizedBox(
                    width: 54,
                    height: 54,
                    child: Icon(
                      _isPacDots
                          ? Icons.circle_rounded
                          : Icons.multiline_chart_rounded,
                      color: _gameCyan,
                      size: 28,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _gameTitle,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 21,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      SizedBox(height: 6),
                      Text(
                        _gameDescription,
                        style: TextStyle(
                          color: _gameMuted,
                          fontSize: 13,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: _MotionFeaturePill(
                    icon: _isPacDots
                        ? Icons.swap_horiz_rounded
                        : Icons.grid_view_rounded,
                    label: _isPacDots ? '上下左右吃水果' : '2/4轨道可选',
                    color: _gameAccent,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _MotionFeaturePill(
                    icon: _isPacDots
                        ? Icons.emoji_emotions_rounded
                        : Icons.directions_run_rounded,
                    label: _isPacDots ? '上下左右都能吃' : '双脚实时识别',
                    color: _gameGreen,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSettingsPanel() {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: _gamePanel,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '游戏设置',
              style: TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 20),
            _buildOptionRow(
              label: '时长',
              suffix: '秒',
              values: const [30, 60, 90, 120],
              selected: _durationSeconds,
              selectedColor: _gameAccent,
              onSelected: (value) => setState(() => _durationSeconds = value),
            ),
            const SizedBox(height: 20),
            _buildOptionRow(
              label: '速度',
              suffix: 'BPM',
              values: motionGameSpeedOptions,
              selected: _speedBpm,
              selectedColor: _gameCyan,
              selectedTextColor: _gameBackground,
              onSelected: (value) => setState(() => _speedBpm = value),
            ),
            if (!_isPacDots) ...[
              const SizedBox(height: 20),
              _buildOptionRow(
                label: '难度',
                suffix: '',
                values: motionGameLaneOptions,
                selected: _laneCount,
                selectedColor: _gameAccent,
                valueLabel: (value) => value == 2 ? '2轨 · 简单' : '4轨 · 困难',
                onSelected: (value) => setState(() => _laneCount = value),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildOptionRow({
    required String label,
    required String suffix,
    required List<int> values,
    required int selected,
    required Color selectedColor,
    Color selectedTextColor = Colors.white,
    String Function(int value)? valueLabel,
    required ValueChanged<int> onSelected,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 42,
          child: Padding(
            padding: const EdgeInsets.only(top: 14),
            child: Text(
              label,
              style: const TextStyle(
                color: _gameMuted,
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Wrap(
            spacing: 8,
            runSpacing: 10,
            children: [
              for (final value in values)
                _MotionOptionButton(
                  label:
                      valueLabel?.call(value) ??
                      (suffix == '秒' ? '${value}s' : '$value'),
                  selected: selected == value,
                  selectedColor: selectedColor,
                  selectedTextColor: selectedTextColor,
                  onTap: () => onSelected(value),
                ),
            ],
          ),
        ),
        if (suffix == 'BPM') ...[
          const SizedBox(width: 8),
          const Padding(
            padding: EdgeInsets.only(top: 16),
            child: Text(
              'BPM',
              style: TextStyle(
                color: _gameMuted,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildDetectionTip() {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: _gameCyan.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _gameCyan.withValues(alpha: 0.22)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.info_outline_rounded, color: _gameCyan, size: 19),
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                _isPacDots
                    ? '点击开始后进入游戏画面，检测到上半身后自动进行 3、2、1 倒计时。'
                    : '点击开始后进入游戏画面，检测到全身和双脚后自动进行 3、2、1 倒计时。',
                style: const TextStyle(
                  color: _gameMuted,
                  fontSize: 13,
                  height: 1.4,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetectionStage(BuildContext context) {
    final isCountingDown = _controller.status == MotionGameStatus.countdown;
    return Column(
      children: [
        _buildHeader(title: _gameTitle),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 18),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _buildCameraSurface(),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.black.withValues(alpha: 0.05),
                          Colors.black.withValues(alpha: 0.72),
                        ],
                      ),
                    ),
                  ),
                  if (_isPacDots && !isCountingDown) ...[
                    const Positioned.fill(
                      child: IgnorePointer(child: _FruitUpperBodyGuide()),
                    ),
                    Positioned(
                      left: 20,
                      right: 20,
                      top: 22,
                      child: _buildFruitBodyDetectionHint(),
                    ),
                  ] else
                    Align(
                      alignment: Alignment.bottomCenter,
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: _buildReadinessMessage(),
                      ),
                    ),
                  if (isCountingDown)
                    Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text(
                            '准备开始',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            '${_controller.countdown}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 96,
                              height: 1,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _startSelectedGame() async {
    _controller.setDurationSeconds(
      _isPacDots
          ? PacDotGameEngine.sessionDuration.inSeconds
          : _durationSeconds,
    );
    _controller.setSpeedBpm(_speedBpm);
    if (!_isPacDots) _controller.setLaneCount(_laneCount);
    await _controller.startGame();
  }

  Widget _buildPlaying(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        _controller.pacDotEngine?.setViewportSize(
          width: constraints.maxWidth,
          height: constraints.maxHeight,
        );
        final activeEngine = _controller.engine;
        return Stack(
          fit: StackFit.expand,
          children: [
            _buildCameraSurface(),
            IgnorePointer(
              child: CustomPaint(
                painter: _isPacDots
                    ? PacDotGamePainter(
                        dots: _controller.pacDotEngine?.dots ?? const [],
                        elapsed: _controller.elapsed,
                      )
                    : MotionGamePainter(
                        notes: activeEngine?.notes ?? const [],
                        elapsed: _controller.elapsed,
                        laneCount: _controller.laneCount,
                        leftLane: _controller.leftLane,
                        rightLane: _controller.rightLane,
                      ),
              ),
            ),
            if (_isPacDots)
              Positioned.fill(
                child: IgnorePointer(
                  child: PacDotFoodOverlay(
                    dots: _controller.pacDotEngine?.dots ?? const [],
                    elapsed: _controller.elapsed,
                  ),
                ),
              ),
            if (_isPacDots) _buildPacDotCharacterOverlay(),
            Positioned(
              left: 16,
              right: 16,
              top: 12,
              child: _buildPlayingHeader(),
            ),
            if (_isPacDots)
              Positioned(
                left: 16,
                right: 16,
                top: 84,
                child: _buildPacDotLevelProgress(),
              ),
            if (_isPacDots && _controller.isPacDotLevelCountdown)
              _buildPacDotLevelCountdownOverlay(),
            if (!_isPacDots)
              Positioned(
                left: 16,
                right: 16,
                bottom: 14,
                child: _buildPlayingFooter(),
              ),
            if (_controller.status == MotionGameStatus.paused)
              Positioned.fill(
                child: ColoredBox(
                  color: Colors.black54,
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text(
                          '游戏已暂停',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 18),
                        SizedBox(
                          width: 180,
                          height: 48,
                          child: FilledButton.icon(
                            onPressed: _controller.resume,
                            icon: const Icon(Icons.play_arrow_rounded),
                            label: const Text('继续游戏'),
                            style: FilledButton.styleFrom(
                              backgroundColor: _gameAccent,
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        SizedBox(
                          width: 180,
                          height: 48,
                          child: OutlinedButton.icon(
                            onPressed: () =>
                                unawaited(_controller.finishGame()),
                            icon: const Icon(Icons.stop_rounded),
                            label: const Text('结束游戏'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.white,
                              side: BorderSide(
                                color: Colors.white.withValues(alpha: 0.7),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            if (_controller.status == MotionGameStatus.levelTransition)
              _buildPacDotLevelTransitionOverlay(),
          ],
        );
      },
    );
  }

  Widget _buildPacDotLevelCountdownOverlay() {
    return Positioned(
      top: 148,
      left: 0,
      right: 0,
      child: IgnorePointer(
        child: Center(
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.62),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: _gameAccent.withValues(alpha: 0.8)),
              boxShadow: [
                BoxShadow(
                  color: _gameAccent.withValues(alpha: 0.25),
                  blurRadius: 18,
                  spreadRadius: 1,
                ),
              ],
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.timer_outlined,
                    color: _gameAccent,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    '本关倒计时',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: 14),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 180),
                    transitionBuilder: (child, animation) =>
                        ScaleTransition(scale: animation, child: child),
                    child: Text(
                      '${_controller.pacDotLevelCountdown}',
                      key: ValueKey(_controller.pacDotLevelCountdown),
                      style: const TextStyle(
                        color: _gameAccent,
                        fontSize: 34,
                        height: 1,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  const Text(
                    ' 秒',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPacDotLevelTransitionOverlay() {
    final showingAnnouncement = _controller.isPacDotLevelAnnouncement;
    final showingStart = _controller.isPacDotLevelStart;
    final title = showingAnnouncement
        ? '下一关'
        : showingStart
        ? '开始'
        : '${_controller.countdown}';
    final subtitle = showingAnnouncement
        ? '第 ${_controller.pacDotLevel} 关'
        : showingStart
        ? '继续吃水果'
        : '准备进入第 ${_controller.pacDotLevel} 关';

    return Positioned.fill(
      child: ColoredBox(
        color: Colors.black.withValues(alpha: 0.62),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                style: TextStyle(
                  color: showingAnnouncement ? _gameAccent : Colors.white,
                  fontSize: showingAnnouncement ? 34 : 88,
                  height: 1,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                subtitle,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPacDotLevelProgress() {
    final level = _controller.pacDotLevel;
    final collected = _controller.pacDotLevelCollected;
    final target = _controller.pacDotLevelTarget;
    final progress = _controller.pacDotLevelProgress;
    final previousProgress = target == 0 || collected == 0
        ? 0.0
        : ((collected - 1) / target).clamp(0.0, 1.0).toDouble();

    final progressCard = TweenAnimationBuilder<double>(
      key: ValueKey('level-progress-$level-$collected'),
      tween: Tween(begin: previousProgress, end: progress),
      duration: const Duration(milliseconds: 360),
      curve: Curves.easeOutCubic,
      builder: (context, animatedProgress, child) {
        return DecoratedBox(
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.48),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              children: [
                Text(
                  '第 $level/5 关',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(5),
                    child: LinearProgressIndicator(
                      value: animatedProgress,
                      minHeight: 9,
                      backgroundColor: Colors.white.withValues(alpha: 0.22),
                      valueColor: const AlwaysStoppedAnimation<Color>(
                        _gameAccent,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                _buildPacDotFeedbackPulse(
                  id: 'progress-count-$level',
                  value: collected,
                  child: Text(
                    '$collected/$target',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );

    return _buildPacDotFeedbackPulse(
      id: 'progress-card-$level',
      value: collected,
      child: progressCard,
    );
  }

  Widget _buildPacDotCharacterOverlay() {
    final x = _controller.playerX;
    final y = _controller.playerY;
    if (x == null || y == null) return const SizedBox.shrink();

    final asset = _controller.isPacDotMouthClosed
        ? _pacDotClosedAsset
        : _pacDotOpenAsset;
    return Positioned.fill(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final characterSize = (constraints.maxWidth * 0.19)
              .clamp(68.0, 104.0)
              .toDouble();
          final trail = _controller.pacDotTrail;
          final animationTime =
              DateTime.now().microsecondsSinceEpoch /
              Duration.microsecondsPerSecond;
          return Stack(
            children: [
              for (var index = 0; index < trail.length; index++)
                _buildPacDotTrailLayer(
                  trail: trail,
                  index: index,
                  currentX: x,
                  currentY: y,
                  characterSize: characterSize,
                  maxWidth: constraints.maxWidth,
                  maxHeight: constraints.maxHeight,
                  animationTime: animationTime,
                  asset: asset,
                ),
              Positioned(
                left: x * constraints.maxWidth - characterSize / 2,
                top: y * constraints.maxHeight - characterSize / 2,
                width: characterSize,
                height: characterSize,
                child: IgnorePointer(
                  child: Image.asset(
                    asset,
                    fit: BoxFit.contain,
                    gaplessPlayback: true,
                    filterQuality: FilterQuality.high,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildPacDotTrailLayer({
    required List<PacDotTrailPoint> trail,
    required int index,
    required double currentX,
    required double currentY,
    required double characterSize,
    required double maxWidth,
    required double maxHeight,
    required double animationTime,
    required String asset,
  }) {
    final point = trail[index];
    final next = index + 1 < trail.length
        ? trail[index + 1]
        : PacDotTrailPoint(x: currentX, y: currentY, opacity: 1);
    final directionX = next.x - point.x;
    final directionY = next.y - point.y;
    final distance = math.sqrt(
      directionX * directionX + directionY * directionY,
    );
    final safeDistance = math.max(distance, 0.0001);
    final directionAngle = math.atan2(directionY, directionX);
    final normalX = -directionY / safeDistance;
    final normalY = directionX / safeDistance;
    final motionStrength = (distance * 7).clamp(0.0, 1.0).toDouble();
    final wobble =
        math.sin(animationTime * 12 + index * 1.7) * 3.5 * motionStrength;
    final pulse =
        1 +
        math.sin(animationTime * 10 + index * 1.35) * 0.035 * motionStrength;
    final baseScale = 0.76 + 0.18 * (index + 1) / trail.length;
    final stretch = 1 + (distance * 2.2).clamp(0.0, 0.16).toDouble();

    return Positioned(
      left: point.x * maxWidth - characterSize / 2 + normalX * wobble,
      top: point.y * maxHeight - characterSize / 2 + normalY * wobble,
      width: characterSize,
      height: characterSize,
      child: IgnorePointer(
        child: Opacity(
          opacity: point.opacity,
          child: Transform.rotate(
            angle: directionAngle * 0.18,
            child: Transform.scale(
              scaleX: baseScale * pulse * stretch,
              scaleY: baseScale * pulse,
              child: Image.asset(
                asset,
                fit: BoxFit.contain,
                gaplessPlayback: true,
                filterQuality: FilterQuality.high,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPlayingHeader() {
    final isPacDots = _isPacDots;
    final score = _controller.score;
    return Row(
      children: [
        _GameStat(
          label: isPacDots ? '时长' : '剩余',
          value: isPacDots
              ? _formatElapsed(_controller.elapsed)
              : _formatRemaining(_controller.elapsed),
          emphasized: isPacDots,
        ),
        const SizedBox(width: 8),
        isPacDots
            ? _buildPacDotFeedbackPulse(
                id: 'score',
                value: score,
                child: _GameStat(
                  label: '得分',
                  value: '$score',
                  emphasized: true,
                  valueFontSize: 28,
                ),
              )
            : _GameStat(label: '得分', value: '$score', emphasized: false),
        const SizedBox(width: 8),
        _GameStat(
          label: '连击',
          value: '${_controller.currentCombo}',
          emphasized: isPacDots,
        ),
        const Spacer(),
        IconButton.filledTonal(
          onPressed: _controller.status == MotionGameStatus.playing
              ? _controller.pause
              : null,
          icon: const Icon(Icons.pause_rounded),
        ),
      ],
    );
  }

  Widget _buildPacDotFeedbackPulse({
    required String id,
    required int value,
    required Widget child,
  }) {
    if (value == 0) return child;

    return TweenAnimationBuilder<double>(
      key: ValueKey('$id-$value'),
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 460),
      curve: Curves.easeOutCubic,
      builder: (context, progress, child) {
        final pulse = math.sin(progress * math.pi);
        return Transform.scale(
          scale: 1 + pulse * 0.10,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(15),
              boxShadow: [
                BoxShadow(
                  color: _gameAccent.withValues(alpha: pulse * 0.58),
                  blurRadius: 16 + pulse * 8,
                  spreadRadius: pulse * 1.5,
                ),
              ],
            ),
            child: child,
          ),
        );
      },
      child: child,
    );
  }

  Widget _buildPlayingFooter() {
    final statusText = _controller.isCameraWarning
        ? '请将手机放稳'
        : _controller.isPoseReliable
        ? _isPacDots
              ? '移动身体去吃画面里的食物'
              : '左脚 ${_laneLabel(_controller.leftLane)} · 右脚 ${_laneLabel(_controller.rightLane)}'
        : _isPacDots
        ? '请让上半身保持在画面内'
        : '请保持全身和双脚在画面内';
    return Row(
      children: [
        Expanded(
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.55),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Text(
                '$statusText  ·  ${_isPacDots ? '吃到' : '命中'} ${_controller.hitCount}',
                style: const TextStyle(color: Colors.white, fontSize: 12),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        IconButton.filledTonal(
          onPressed: () => unawaited(_confirmFinish()),
          icon: const Icon(Icons.stop_rounded),
        ),
      ],
    );
  }

  Future<void> _confirmFinish() async {
    final shouldFinish = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('结束本局？'),
        content: const Text('当前分数会保留在本局结果中。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('继续游戏'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('结束'),
          ),
        ],
      ),
    );
    if (shouldFinish == true) await _controller.finishGame();
  }

  Widget _buildFruitResultPage(BuildContext context) {
    final result = _controller.result;
    if (result == null) {
      return Scaffold(
        backgroundColor: _resultBackground,
        body: Center(child: _buildFailure(context)),
      );
    }

    final failed = _controller.pacDotLevelFailed;
    final duration = _formatElapsed(result.duration);
    final calories = estimateFruitGameCalories(
      activeDuration: result.duration,
      weightKg: widget.weightKg,
    );
    final feedback = _fruitResultFeedback(
      failed: failed,
      collected: result.collectedCount,
      target: _controller.pacDotLevelTarget,
    );
    final title = failed
        ? '很遗憾，本关还没达成'
        : _controller.pacDotCompleted
        ? '闯关完成'
        : '水果吃吃吃完成';

    return Scaffold(
      backgroundColor: _resultBackground,
      appBar: AppBar(
        backgroundColor: _resultBackground,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        title: const Text(
          '结算',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
        ),
        leading: IconButton(
          tooltip: '返回首页',
          onPressed: () =>
              Navigator.of(context).popUntil((route) => route.isFirst),
          icon: const Icon(Icons.chevron_left_rounded, size: 30),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _FruitResultHero(
              fruitCount: result.collectedCount,
              duration: duration,
              title: title,
              failed: failed,
              icon: feedback.icon,
            ),
            if (_isPersonalRecord) ...[
              const SizedBox(height: 16),
              PersonalRecordBanner(
                title: '刷新游戏记录！',
                detail: '水果吃吃吃 · 总分 ${result.score}',
              ),
            ],
            const SizedBox(height: 24),
            const Text(
              '训练数据',
              style: TextStyle(
                color: _resultText,
                fontSize: 20,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 12),
            _FruitResultStatsPanel(
              score: result.score,
              duration: duration,
              fruitCount: result.collectedCount,
              calories: calories.round(),
            ),
            const SizedBox(height: 20),
            _FruitResultFeedback(
              icon: feedback.icon,
              title: feedback.title,
              message: feedback.message,
            ),
            const SizedBox(height: 28),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: _resultOrange,
                  minimumSize: const Size.fromHeight(54),
                  shape: const StadiumBorder(),
                ),
                onPressed: () =>
                    Navigator.of(context).popUntil((route) => route.isFirst),
                child: const Text('确认'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  _FruitResultFeedbackData _fruitResultFeedback({
    required bool failed,
    required int collected,
    required int target,
  }) {
    if (failed) {
      return _FruitResultFeedbackData(
        icon: Icons.sentiment_satisfied_alt_rounded,
        title: '再挑战一次',
        message: '本关吃到 $collected/$target 个水果，调整节奏后再来一次。',
      );
    }
    if (_controller.pacDotCompleted) {
      return const _FruitResultFeedbackData(
        icon: Icons.emoji_events_rounded,
        title: '闯关完成',
        message: '水果收集得很棒，继续保持这份运动状态。',
      );
    }
    return const _FruitResultFeedbackData(
      icon: Icons.local_fire_department_rounded,
      title: '完成一次挑战',
      message: '每一次移动都算数，继续挑战下一关吧。',
    );
  }

  Widget _buildResult(BuildContext context) {
    final result = _controller.result;
    if (result == null) return _buildFailure(context);
    final pacDotFailed = _isPacDots && _controller.pacDotLevelFailed;
    final calories = _isPacDots
        ? estimateFruitGameCalories(
            activeDuration: result.duration,
            weightKg: widget.weightKg,
          )
        : estimateJumpRopeCalories(
            activeDuration: result.duration,
            weightKg: widget.weightKg,
            bpm: result.speedBpm,
          );
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(22, 30, 22, 30),
        child: Column(
          children: [
            Icon(
              pacDotFailed
                  ? Icons.sentiment_satisfied_alt_rounded
                  : Icons.emoji_events_rounded,
              color: _gameAccent,
              size: 64,
            ),
            const SizedBox(height: 12),
            Text(
              _isPacDots
                  ? pacDotFailed
                        ? '很遗憾，本关还没达成'
                        : _controller.pacDotCompleted
                        ? '闯关完成'
                        : '水果吃吃吃完成'
                  : '本局完成',
              style: TextStyle(
                color: Colors.white,
                fontSize: 28,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              _isPacDots
                  ? pacDotFailed
                        ? '吃到 ${_controller.pacDotLevelCollected}/${_controller.pacDotLevelTarget} 个水果，再试一次，相信下次一定可以！'
                        : '${result.duration.inSeconds} 秒 · 最高第 ${_controller.pacDotLevel} 关'
                  : '${result.duration.inSeconds} 秒 · ${result.speedBpm} BPM · ${result.laneCount} 轨${result.laneCount == 2 ? '简单' : '困难'}模式',
              style: const TextStyle(color: _gameMuted),
            ),
            if (_isPersonalRecord) ...[
              const SizedBox(height: 16),
              PersonalRecordBanner(
                title: '刷新游戏记录！',
                detail: '节奏跳跳乐 · 总分 ${result.score}',
              ),
            ],
            const SizedBox(height: 26),
            Text(
              '${result.score}',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 64,
                fontWeight: FontWeight.w900,
              ),
            ),
            const Text('总分', style: TextStyle(color: _gameMuted)),
            const SizedBox(height: 22),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                _ResultMetric(
                  label: _isPacDots ? '吃到' : '命中',
                  value:
                      '${_isPacDots ? result.collectedCount : result.hitCount}',
                ),
                if (_isPacDots)
                  _ResultMetric(
                    label: '消耗热量',
                    value: '${calories.round()}',
                    unit: 'kcal',
                  ),
                _ResultMetric(label: '漏击', value: '${result.missCount}'),
                _ResultMetric(
                  label: '命中率',
                  value: '${(result.accuracy * 100).round()}%',
                ),
                _ResultMetric(label: '最大连击', value: '${result.maxCombo}'),
              ],
            ),
            const SizedBox(height: 28),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: FilledButton(
                onPressed: () => Navigator.of(context).pop(),
                style: FilledButton.styleFrom(backgroundColor: _gameAccent),
                child: const Text('返回首页'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader({required String title, VoidCallback? onBack}) {
    return SizedBox(
      height: 54,
      child: Row(
        children: [
          IconButton(
            onPressed: onBack,
            icon: const Icon(Icons.chevron_left_rounded, color: Colors.white),
          ),
          Text(
            title,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCameraSurface() {
    final camera = _controller.cameraController;
    if (camera == null || !camera.value.isInitialized) {
      return const ColoredBox(color: Colors.black);
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final previewAspect = camera.value.aspectRatio > 0
            ? 1 / camera.value.aspectRatio
            : 9 / 16;
        final height = width / previewAspect;
        return ClipRect(
          child: ColoredBox(
            color: Colors.black,
            child: FittedBox(
              fit: BoxFit.cover,
              alignment: Alignment.center,
              child: SizedBox(
                width: width,
                height: height,
                child: buildNonMirroredCameraPreview(camera),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildReadinessMessage() {
    final isWaitingForBody =
        _controller.status == MotionGameStatus.waitingForBody;
    final isCountingDown = _controller.status == MotionGameStatus.countdown;
    final ready = _controller.hasBodyReady;
    final text = _controller.isCameraWarning
        ? '请将手机放稳'
        : isWaitingForBody
        ? _isPacDots
              ? '请进入画面，检测到上半身后会自动开始'
              : '请进入画面，检测到双脚后会自动开始'
        : isCountingDown
        ? '准备开始'
        : ready
        ? _isPacDots
              ? '已识别身体，马上开始'
              : '已识别双脚，点击开始识别'
        : '点击开始识别，然后站到画面中';
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              ready && !isWaitingForBody && !isCountingDown
                  ? Icons.check_circle_rounded
                  : Icons.info_outline_rounded,
              color: ready && !isWaitingForBody && !isCountingDown
                  ? _gameGreen
                  : _gameAccent,
              size: 18,
            ),
            const SizedBox(width: 8),
            Text(
              text,
              style: const TextStyle(color: Colors.white, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFruitBodyDetectionHint() {
    final ready = _controller.hasBodyReady;
    final text = _controller.isCameraWarning
        ? '请将手机放稳'
        : ready
        ? '已识别上半身，请保持稳定'
        : '请将上半身放入框内';
    final color = ready ? _gameGreen : _gameAccent;
    return DecoratedBox(
      key: const Key('fruit-upper-body-hint'),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.66),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.72)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              ready
                  ? Icons.check_circle_rounded
                  : Icons.accessibility_new_rounded,
              color: color,
              size: 20,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                text,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _laneLabel(int? lane) => lane == null ? '—' : '轨道 ${lane + 1}';

  String _formatElapsed(Duration elapsed) {
    final totalSeconds = elapsed.inSeconds;
    final minutes = totalSeconds ~/ 60;
    final seconds = totalSeconds % 60;
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }

  String _formatRemaining(Duration elapsed) {
    final remaining = math.max(0, _durationSeconds - elapsed.inSeconds);
    return '${remaining}s';
  }
}

class _FruitUpperBodyGuide extends StatelessWidget {
  const _FruitUpperBodyGuide();

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        // The supplied demo video keeps the upper body almost edge-to-edge:
        // the head starts near the top of the frame and the torso reaches the
        // lower edge. Keep the guide at the same scale instead of centering a
        // small silhouette in the middle of the camera preview.
        final guideWidth = math.min(constraints.maxWidth * 0.98, 390.0);
        final guideHeight = math.min(
          constraints.maxHeight * 0.9,
          guideWidth * 894 / 752,
        );
        return Align(
          alignment: const Alignment(0, -0.08),
          child: AnimatedOpacity(
            duration: const Duration(milliseconds: 220),
            opacity: 0.5,
            child: SizedBox(
              width: guideWidth,
              height: guideHeight,
              child: ColorFiltered(
                colorFilter: const ColorFilter.mode(
                  Colors.white,
                  BlendMode.srcIn,
                ),
                child: Image.asset(
                  'assets/motion_game/fruit_body_outline.png',
                  fit: BoxFit.contain,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class MotionGamePainter extends CustomPainter {
  const MotionGamePainter({
    required this.notes,
    required this.elapsed,
    required this.laneCount,
    required this.leftLane,
    required this.rightLane,
  });

  final List<MotionGameNote> notes;
  final Duration elapsed;
  final int laneCount;
  final int? leftLane;
  final int? rightLane;

  @override
  void paint(Canvas canvas, Size size) {
    final laneWidth = size.width / laneCount;
    final hitY = size.height * 0.78;
    final travelMs = MotionGameEngine.travelDuration.inMilliseconds;
    final elapsedMs = elapsed.inMilliseconds;

    final lanePaint = Paint()..style = PaintingStyle.fill;
    for (var lane = 0; lane < laneCount; lane++) {
      lanePaint.color = lane.isEven
          ? Colors.white.withValues(alpha: 0.07)
          : Colors.white.withValues(alpha: 0.11);
      canvas.drawRect(
        Rect.fromLTWH(lane * laneWidth, 0, laneWidth, size.height),
        lanePaint,
      );
      final linePaint = Paint()
        ..color = Colors.white.withValues(alpha: 0.18)
        ..strokeWidth = 1;
      canvas.drawLine(
        Offset(lane * laneWidth, 0),
        Offset(lane * laneWidth, size.height),
        linePaint,
      );
    }

    final hitLinePaint = Paint()
      ..color = _gameAccent.withValues(alpha: 0.9)
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(0, hitY), Offset(size.width, hitY), hitLinePaint);

    for (final note in notes) {
      if (note.isJudged) continue;
      final startAt = note.hitAt.inMilliseconds - travelMs;
      final progress = (elapsedMs - startAt) / travelMs;
      if (progress < -0.05 || progress > 1.12) continue;
      final y = progress * hitY;
      final x = note.lane * laneWidth + laneWidth / 2;
      final color = note.foot == MotionGameFoot.left ? _gameCyan : _gameGreen;
      final rect = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(x, y),
          width: laneWidth * 0.58,
          height: 34,
        ),
        const Radius.circular(12),
      );
      canvas.drawRRect(rect, Paint()..color = color);
      final iconPaint = Paint()
        ..color = _gameBackground
        ..strokeWidth = 3
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(Offset(x - 7, y), Offset(x + 7, y), iconPaint);
      canvas.drawLine(Offset(x + 7, y), Offset(x + 2, y - 5), iconPaint);
      canvas.drawLine(Offset(x + 7, y), Offset(x + 2, y + 5), iconPaint);
    }

    _drawFootMarker(canvas, size, hitY, leftLane, _gameCyan, '左');
    _drawFootMarker(canvas, size, hitY, rightLane, _gameGreen, '右');
  }

  void _drawFootMarker(
    Canvas canvas,
    Size size,
    double hitY,
    int? lane,
    Color color,
    String label,
  ) {
    if (lane == null || lane < 0 || lane >= laneCount) return;
    final laneWidth = size.width / laneCount;
    final center = Offset(lane * laneWidth + laneWidth / 2, hitY + 38);
    canvas.drawCircle(
      center,
      18,
      Paint()..color = color.withValues(alpha: 0.9),
    );
    final textPainter = TextPainter(
      text: TextSpan(
        text: label,
        style: const TextStyle(
          color: _gameBackground,
          fontSize: 13,
          fontWeight: FontWeight.w900,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    textPainter.paint(
      canvas,
      center - Offset(textPainter.width / 2, textPainter.height / 2),
    );
  }

  @override
  bool shouldRepaint(covariant MotionGamePainter oldDelegate) => true;
}

class PacDotFoodOverlay extends StatelessWidget {
  const PacDotFoodOverlay({
    super.key,
    required this.dots,
    required this.elapsed,
  });

  final List<PacDot> dots;
  final Duration elapsed;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final foodSize = math.min(90.0, constraints.maxWidth * 0.22);
        return Stack(
          children: [
            for (final dot in dots)
              if (!dot.isJudged &&
                  elapsed >= dot.appearAt &&
                  elapsed - dot.appearAt <= dot.travelDuration)
                _buildFood(
                  dot,
                  foodSize,
                  constraints.maxWidth,
                  constraints.maxHeight,
                ),
          ],
        );
      },
    );
  }

  Widget _buildFood(
    PacDot dot,
    double foodSize,
    double maxWidth,
    double maxHeight,
  ) {
    final position = dot.positionAt(elapsed);
    final asset = _pacDotFoodAssets[dot.foodType]!;
    return Positioned(
      left: position.x * maxWidth - foodSize / 2,
      top: position.y * maxHeight - foodSize / 2,
      width: foodSize,
      height: foodSize,
      child: Image.asset(
        asset,
        fit: BoxFit.contain,
        gaplessPlayback: true,
        filterQuality: FilterQuality.high,
      ),
    );
  }
}

class PacDotGamePainter extends CustomPainter {
  const PacDotGamePainter({required this.dots, required this.elapsed});

  final List<PacDot> dots;
  final Duration elapsed;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0x1606152e),
    );

    for (final dot in dots) {
      if (!dot.isJudged) continue;
      final judgedAt = dot.judgedAt;
      if (dot.judgement != MotionGameJudgement.miss && judgedAt != null) {
        final age = elapsed - judgedAt;
        if (age >= Duration.zero && age < const Duration(milliseconds: 550)) {
          final position = dot.positionAt(judgedAt);
          _drawCollectionBurst(
            canvas,
            Offset(position.x * size.width, position.y * size.height),
            age,
          );
        }
      }
    }
  }

  void _drawCollectionBurst(Canvas canvas, Offset center, Duration age) {
    final progress = age.inMilliseconds / 550;
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 1 - progress)
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    for (var index = 0; index < 8; index++) {
      final angle = index * math.pi / 4;
      final inner = 10 + progress * 8;
      final outer = 22 + progress * 15;
      canvas.drawLine(
        center + Offset(math.cos(angle) * inner, math.sin(angle) * inner),
        center + Offset(math.cos(angle) * outer, math.sin(angle) * outer),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant PacDotGamePainter oldDelegate) => true;
}

class _GameStat extends StatelessWidget {
  const _GameStat({
    required this.label,
    required this.value,
    this.emphasized = false,
    this.valueFontSize,
  });

  final String label;
  final String value;
  final bool emphasized;
  final double? valueFontSize;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.58),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: emphasized ? 14 : 12,
          vertical: emphasized ? 9 : 7,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(
                color: _gameMuted,
                fontSize: emphasized ? 12 : 10,
                fontWeight: emphasized ? FontWeight.w700 : FontWeight.w400,
              ),
            ),
            Text(
              value,
              style: TextStyle(
                color: Colors.white,
                fontSize: valueFontSize ?? (emphasized ? 21 : 16),
                fontWeight: FontWeight.w900,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MotionFeaturePill extends StatelessWidget {
  const _MotionFeaturePill({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
        child: Row(
          children: [
            Icon(icon, color: color, size: 18),
            const SizedBox(width: 7),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MotionOptionButton extends StatelessWidget {
  const _MotionOptionButton({
    required this.label,
    required this.selected,
    required this.selectedColor,
    required this.selectedTextColor,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color selectedColor;
  final Color selectedTextColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        constraints: const BoxConstraints(minWidth: 58),
        height: 48,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: selected ? selectedColor : Colors.white,
          borderRadius: BorderRadius.circular(14),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: selectedColor.withValues(alpha: 0.24),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ]
              : null,
        ),
        child: Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (selected) ...[
                Icon(Icons.check_rounded, color: selectedTextColor, size: 16),
                const SizedBox(width: 3),
              ],
              Text(
                label,
                style: TextStyle(
                  color: selected ? selectedTextColor : _gameMuted,
                  fontSize: 14,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FruitResultFeedbackData {
  const _FruitResultFeedbackData({
    required this.icon,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final String title;
  final String message;
}

class _FruitResultHero extends StatelessWidget {
  const _FruitResultHero({
    required this.fruitCount,
    required this.duration,
    required this.title,
    required this.failed,
    required this.icon,
  });

  final int fruitCount;
  final String duration;
  final String title;
  final bool failed;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(22, 20, 22, 22),
      decoration: BoxDecoration(
        color: _resultText,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: _resultText.withValues(alpha: 0.16),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: _resultOrange.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      failed
                          ? Icons.info_outline_rounded
                          : Icons.check_circle_rounded,
                      color: _resultOrange,
                      size: 16,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      failed ? '本关未达成' : '训练完成',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              Icon(icon, color: _resultOrange, size: 25),
            ],
          ),
          const SizedBox(height: 20),
          Text(
            title,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                '$fruitCount',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 58,
                  height: 1,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(width: 8),
              const Text(
                '个水果',
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              const Icon(Icons.timer_outlined, color: Colors.white60, size: 17),
              const SizedBox(width: 6),
              Text(
                '训练时长 $duration',
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _FruitResultStatsPanel extends StatelessWidget {
  const _FruitResultStatsPanel({
    required this.score,
    required this.duration,
    required this.fruitCount,
    required this.calories,
  });

  final int score;
  final String duration;
  final int fruitCount;
  final int calories;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 18),
      decoration: BoxDecoration(
        color: _resultPanel,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _resultBorder),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: _FruitResultStat(
                  icon: Icons.stars_rounded,
                  label: '水果得分',
                  value: '$score',
                  unit: '分',
                ),
              ),
              const _FruitResultVerticalDivider(),
              Expanded(
                child: _FruitResultStat(
                  icon: Icons.timer_rounded,
                  label: '运动时长',
                  value: duration,
                  unit: '',
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Divider(height: 1, color: _resultLine.withValues(alpha: 0.8)),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _FruitResultStat(
                  icon: Icons.local_dining_rounded,
                  label: '吃到水果',
                  value: '$fruitCount',
                  unit: '个',
                ),
              ),
              const _FruitResultVerticalDivider(),
              Expanded(
                child: _FruitResultStat(
                  icon: Icons.local_fire_department_rounded,
                  label: '消耗热量',
                  value: '$calories',
                  unit: 'kcal',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _FruitResultVerticalDivider extends StatelessWidget {
  const _FruitResultVerticalDivider();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 48,
      color: _resultText.withValues(alpha: 0.1),
    );
  }
}

class _FruitResultStat extends StatelessWidget {
  const _FruitResultStat({
    required this.icon,
    required this.label,
    required this.value,
    required this.unit,
  });

  final IconData icon;
  final String label;
  final String value;
  final String unit;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Icon(icon, color: _resultOrange, size: 21),
        const SizedBox(height: 8),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: _resultMuted,
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 5),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                value,
                style: const TextStyle(
                  color: _resultText,
                  fontSize: 19,
                  fontWeight: FontWeight.w900,
                ),
              ),
              if (unit.isNotEmpty)
                Text(
                  ' $unit',
                  style: const TextStyle(
                    color: _resultMuted,
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _FruitResultFeedback extends StatelessWidget {
  const _FruitResultFeedback({
    required this.icon,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _resultOrange.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _resultOrange.withValues(alpha: 0.18)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: _resultOrange.withValues(alpha: 0.16),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: _resultOrange, size: 21),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: _resultText,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  message,
                  style: const TextStyle(
                    color: _resultMuted,
                    fontSize: 12,
                    height: 1.45,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ResultMetric extends StatelessWidget {
  const _ResultMetric({required this.label, required this.value, this.unit});

  final String label;
  final String value;
  final String? unit;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 150,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: _gamePanel,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(color: _gameMuted, fontSize: 12),
              ),
              const SizedBox(height: 4),
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    value,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  if (unit != null) ...[
                    const SizedBox(width: 4),
                    Text(
                      unit!,
                      style: const TextStyle(
                        color: _gameMuted,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
