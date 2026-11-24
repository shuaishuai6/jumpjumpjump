import 'dart:math' as math;

enum MotionGameFoot { left, right }

enum MotionGameJudgement { perfect, good, miss }

enum MotionGameType { rhythm, pacDots }

const motionGameSpeedOptions = <int>[60, 70, 80, 90, 100];
const motionGameLaneOptions = <int>[2, 4];
const pacDotTravelDuration = Duration(seconds: 4);
const pacDotLevelDuration = Duration(seconds: 60);
const pacDotSessionDuration = Duration(seconds: 300);
const pacDotLevelTargets = <int>[24, 36, 48, 60, 72];

class MotionGameNote {
  MotionGameNote({required this.hitAt, required this.lane, required this.foot});

  final Duration hitAt;
  final int lane;
  final MotionGameFoot foot;
  MotionGameJudgement? judgement;

  bool get isJudged => judgement != null;
}

/// Deterministic local rhythm chart and scoring engine.
///
/// The engine intentionally does not know anything about cameras or pose
/// detection. It accepts the current lane of each foot, which keeps timing and
/// scoring easy to test with synthetic samples.
class MotionGameEngine {
  MotionGameEngine({
    required this.durationSeconds,
    this.speedBpm = 70,
    this.laneCount = 4,
  }) : notes = _buildNotes(durationSeconds, speedBpm, laneCount) {
    if (!motionGameLaneOptions.contains(laneCount)) {
      throw ArgumentError.value(laneCount, 'laneCount', '只支持 2 或 4 条轨道');
    }
  }

  static const hitWindow = Duration(milliseconds: 260);
  static const perfectWindow = Duration(milliseconds: 110);
  static const travelDuration = Duration(milliseconds: 1400);

  final int durationSeconds;
  final int speedBpm;
  final int laneCount;
  final List<MotionGameNote> notes;

  int score = 0;
  int hitCount = 0;
  int missCount = 0;
  int currentCombo = 0;
  int maxCombo = 0;

  double get accuracy {
    final judged = hitCount + missCount;
    if (judged == 0) return 0;
    return hitCount / judged;
  }

  static Duration beatIntervalFor(int speedBpm) {
    if (speedBpm <= 0) {
      throw ArgumentError.value(speedBpm, 'speedBpm', '必须大于 0');
    }
    return Duration(milliseconds: (60000 / speedBpm).round());
  }

  static List<MotionGameNote> _buildNotes(
    int durationSeconds,
    int speedBpm,
    int laneCount,
  ) {
    final lanePattern = laneCount == 2
        ? const [0, 1, 0, 1, 1, 0, 1, 0]
        : const [0, 2, 1, 3, 2, 0, 3, 1, 0, 3, 2, 1];
    final notes = <MotionGameNote>[];
    final total = Duration(seconds: durationSeconds);
    final beatInterval = beatIntervalFor(speedBpm);
    var index = 0;
    for (
      var hitAt = const Duration(seconds: 2);
      hitAt < total - const Duration(milliseconds: 350);
      hitAt += beatInterval
    ) {
      notes.add(
        MotionGameNote(
          hitAt: hitAt,
          lane: lanePattern[index % lanePattern.length],
          foot: index.isEven ? MotionGameFoot.left : MotionGameFoot.right,
        ),
      );
      index += 1;
    }
    return notes;
  }

  void update(
    Duration elapsed, {
    required int? leftLane,
    required int? rightLane,
  }) {
    for (final note in notes) {
      if (note.isJudged) continue;

      final delta = elapsed - note.hitAt;
      final lane = note.foot == MotionGameFoot.left ? leftLane : rightLane;
      if (lane == note.lane && delta >= -hitWindow && delta <= hitWindow) {
        final isPerfect = delta.abs() <= perfectWindow;
        note.judgement = isPerfect
            ? MotionGameJudgement.perfect
            : MotionGameJudgement.good;
        score += isPerfect ? 100 : 60;
        hitCount += 1;
        currentCombo += 1;
        maxCombo = math.max(maxCombo, currentCombo);
        continue;
      }

      if (delta > hitWindow) {
        note.judgement = MotionGameJudgement.miss;
        missCount += 1;
        currentCombo = 0;
      }
    }
  }

  void finish(Duration elapsed) {
    for (final note in notes) {
      if (note.isJudged) continue;
      if (note.hitAt <= elapsed + hitWindow) {
        note.judgement = MotionGameJudgement.miss;
        missCount += 1;
      }
    }
    currentCombo = 0;
  }
}

enum PacDotRouteType {
  topToBottom,
  bottomToTop,
  leftToRight,
  rightToLeft,
  diagonalDownRight,
  diagonalDownLeft,
}

enum PacDotFoodType {
  avocado,
  pineapple,
  watermelon,
  kiwifruit,
  dragonFruit,
  persimmon,
  strawberry,
  cherries,
  durian,
  blueberries,
  banana,
  orange,
  blueberryBunch,
  peach,
  mango,
  lemon,
  coconut,
  pear,
  apple,
}

enum PacDotSpeedTier { standard, fast }

class PacDot {
  PacDot({
    required this.appearAt,
    required this.level,
    required this.x,
    required this.y,
    required this.endX,
    required this.endY,
    required this.routeType,
    required this.travelDuration,
    required this.foodType,
    required this.speedTier,
  });

  final Duration appearAt;
  final int level;
  final double x;
  final double y;
  final double endX;
  final double endY;
  final PacDotRouteType routeType;
  final Duration travelDuration;
  final PacDotFoodType foodType;
  final PacDotSpeedTier speedTier;
  MotionGameJudgement? judgement;
  Duration? judgedAt;
  ({double x, double y})? lastCheckedPosition;

  bool get isJudged => judgement != null;

  double _progressAt(Duration elapsed) {
    if (elapsed <= appearAt) return 0;
    final elapsedSinceAppearance = elapsed - appearAt;
    final progress =
        elapsedSinceAppearance.inMilliseconds / travelDuration.inMilliseconds;
    return progress.clamp(0.0, 1.0).toDouble();
  }

  ({double x, double y}) positionAt(Duration elapsed) {
    final progress = _progressAt(elapsed);
    return (x: x + (endX - x) * progress, y: y + (endY - y) * progress);
  }
}

/// Local two-dimensional food collection game.
///
/// The player's normalized body position is compared with each food's
/// normalized screen position. This matches the reference experience: food
/// is distributed around the camera view and the on-screen character follows
/// the user's body rather than moving through fixed lanes.
class PacDotGameEngine {
  PacDotGameEngine({
    required this.durationSeconds,
    this.speedBpm = 70,
    math.Random? random,
  }) : dots = [],
       _random = random ?? math.Random() {
    _populateLevel(currentLevel, Duration.zero);
  }

  // The character and fruit are both drawn as sprites, not points. Collision
  // sizes are derived from the same viewport-relative sizes used by the UI.
  // Keeping the viewport dimensions here is important because x is normalized
  // by width while y is normalized by height.
  static const defaultViewportWidth = 390.0;
  static const defaultViewportHeight = 844.0;
  static const characterSizeFraction = 0.19;
  static const fruitBoxFraction = 0.22;
  static const perfectRadius = 0.045;
  static const visibleDuration = pacDotTravelDuration;
  static const levelDuration = pacDotLevelDuration;
  static const sessionDuration = pacDotSessionDuration;
  static const levelTargets = pacDotLevelTargets;
  static const levelCount = 5;
  static const fruitOrderByCommonness = <PacDotFoodType>[
    PacDotFoodType.apple,
    PacDotFoodType.banana,
    PacDotFoodType.orange,
    PacDotFoodType.watermelon,
    PacDotFoodType.pear,
    PacDotFoodType.peach,
    PacDotFoodType.strawberry,
    PacDotFoodType.mango,
    PacDotFoodType.pineapple,
    PacDotFoodType.lemon,
    PacDotFoodType.blueberries,
    PacDotFoodType.blueberryBunch,
    PacDotFoodType.cherries,
    PacDotFoodType.kiwifruit,
    PacDotFoodType.coconut,
    PacDotFoodType.avocado,
    PacDotFoodType.persimmon,
    PacDotFoodType.dragonFruit,
    PacDotFoodType.durian,
  ];

  final int durationSeconds;
  final int speedBpm;
  final List<PacDot> dots;

  int currentLevel = 1;
  int currentLevelCollected = 0;
  bool isLevelFailed = false;
  bool isCompleted = false;
  Duration _levelStartedAt = Duration.zero;
  final math.Random _random;
  double _viewportWidth = defaultViewportWidth;
  double _viewportHeight = defaultViewportHeight;
  ({double x, double y})? _lastPlayerPosition;

  int get levelTarget => levelTargets[currentLevel - 1];

  Duration get levelElapsed {
    final elapsed = _lastElapsed - _levelStartedAt;
    return elapsed.isNegative ? Duration.zero : elapsed;
  }

  double get levelProgress =>
      (currentLevelCollected / levelTarget).clamp(0.0, 1.0).toDouble();

  void setViewportSize({required double width, required double height}) {
    if (width <= 0 || height <= 0) return;
    _viewportWidth = width;
    _viewportHeight = height;
  }

  static double fastFruitChanceForLevel(int level) =>
      _levelConfig(level).fastFruitChance;

  Duration _lastElapsed = Duration.zero;

  int get laneCount => 0;

  int score = 0;
  int collectedCount = 0;
  int missCount = 0;
  int currentCombo = 0;
  int maxCombo = 0;

  double get accuracy {
    final judged = collectedCount + missCount;
    if (judged == 0) return 0;
    return collectedCount / judged;
  }

  void _populateLevel(int level, Duration levelStart) {
    final config = _levelConfig(level);
    final foodTypes = foodTypesForLevel(level);
    final speedFactor = (70 / speedBpm).clamp(0.78, 1.2).toDouble();
    final levelEnd = levelStart + levelDuration;
    var appearAt = levelStart + const Duration(milliseconds: 650);
    var levelDotIndex = 0;
    while (appearAt < levelEnd) {
      final route = _randomRoute(_random, level);
      final isFast = _random.nextDouble() < config.fastFruitChance;
      final speedTier = isFast
          ? PacDotSpeedTier.fast
          : PacDotSpeedTier.standard;
      final travelMs = _randomInt(
        ((isFast ? config.fastMinTravelMs : config.standardMinTravelMs) *
                speedFactor)
            .round(),
        ((isFast ? config.fastMaxTravelMs : config.standardMaxTravelMs) *
                speedFactor)
            .round(),
      );
      dots.add(
        PacDot(
          appearAt: appearAt,
          level: level,
          x: route.startX,
          y: route.startY,
          endX: route.endX,
          endY: route.endY,
          routeType: route.routeType,
          travelDuration: Duration(milliseconds: travelMs),
          foodType: foodTypes[levelDotIndex % foodTypes.length],
          speedTier: speedTier,
        ),
      );
      final spawnMs = _randomInt(
        (config.minSpawnMs * speedFactor).round(),
        (config.maxSpawnMs * speedFactor).round(),
      );
      appearAt += Duration(milliseconds: spawnMs);
      levelDotIndex += 1;
    }
  }

  /// Each level adds fruit to the pool while retaining everything already
  /// introduced. The pool is ordered from common fruit to more unusual fruit.
  static List<PacDotFoodType> foodTypesForLevel(int level) {
    const poolSizeByLevel = [4, 7, 10, 15, 19];
    if (level < 1 || level > poolSizeByLevel.length) {
      throw ArgumentError.value(level, 'level', '关卡必须在 1 到 5 之间');
    }
    return fruitOrderByCommonness
        .take(poolSizeByLevel[level - 1])
        .toList(growable: false);
  }

  static _PacDotLevelConfig _levelConfig(int level) {
    const configs = [
      _PacDotLevelConfig(
        standardMinTravelMs: 3800,
        standardMaxTravelMs: 4400,
        fastMinTravelMs: 2200,
        fastMaxTravelMs: 2800,
        fastFruitChance: 0.15,
        minSpawnMs: 900,
        maxSpawnMs: 1100,
        spawnWeights: [20, 0, 20, 15, 0, 15, 15, 0, 15],
        diagonalTopChance: 0.25,
        sideHorizontalChance: 2 / 3,
      ),
      _PacDotLevelConfig(
        standardMinTravelMs: 3200,
        standardMaxTravelMs: 3800,
        fastMinTravelMs: 1800,
        fastMaxTravelMs: 2300,
        fastFruitChance: 0.25,
        minSpawnMs: 750,
        maxSpawnMs: 950,
        spawnWeights: [20, 2, 20, 13, 2, 13, 13, 4, 13],
        diagonalTopChance: 2 / 7,
        sideHorizontalChance: 0.885,
      ),
      _PacDotLevelConfig(
        standardMinTravelMs: 2700,
        standardMaxTravelMs: 3300,
        fastMinTravelMs: 1400,
        fastMaxTravelMs: 1900,
        fastFruitChance: 0.35,
        minSpawnMs: 650,
        maxSpawnMs: 850,
        spawnWeights: [18, 3, 18, 14, 2, 14, 14, 3, 14],
        diagonalTopChance: 0.385,
        sideHorizontalChance: 0.964,
      ),
      _PacDotLevelConfig(
        standardMinTravelMs: 2200,
        standardMaxTravelMs: 2800,
        fastMinTravelMs: 1100,
        fastMaxTravelMs: 1500,
        fastFruitChance: 0.45,
        minSpawnMs: 580,
        maxSpawnMs: 760,
        spawnWeights: [16, 4, 16, 16, 4, 16, 12, 4, 12],
        diagonalTopChance: 0.50,
        sideHorizontalChance: 0.938,
      ),
      _PacDotLevelConfig(
        standardMinTravelMs: 1800,
        standardMaxTravelMs: 2500,
        fastMinTravelMs: 800,
        fastMaxTravelMs: 1200,
        fastFruitChance: 0.55,
        minSpawnMs: 500,
        maxSpawnMs: 680,
        spawnWeights: [14, 5, 14, 17, 5, 17, 11, 6, 11],
        diagonalTopChance: 0.606,
        sideHorizontalChance: 1.0,
      ),
    ];
    return configs[level - 1];
  }

  int _randomInt(int min, int max) {
    if (max <= min) return min;
    return min + _random.nextInt(max - min + 1);
  }

  static ({
    double startX,
    double startY,
    double endX,
    double endY,
    PacDotRouteType routeType,
  })
  _randomRoute(math.Random random, int level) {
    final config = _levelConfig(level);
    final spawnCell = _randomSpawnCell(random, config.spawnWeights);
    final row = spawnCell.$1;
    final column = spawnCell.$2;
    const visibleInset = 0.12;
    const exitInset = 0.12;
    final cellX = _randomCellX(random, column);
    final cellY = _randomCellY(random, row);
    double keepVisible(double value) =>
        value.clamp(visibleInset, 1 - visibleInset).toDouble();

    if (row == 0) {
      if (random.nextDouble() < config.diagonalTopChance) {
        final diagonalToRight =
            column == 0 || (column == 1 && random.nextBool());
        return (
          startX: cellX,
          startY: visibleInset,
          endX: diagonalToRight
              ? 0.76 + random.nextDouble() * 0.12
              : 0.12 + random.nextDouble() * 0.12,
          endY: 1 + exitInset,
          routeType: diagonalToRight
              ? PacDotRouteType.diagonalDownRight
              : PacDotRouteType.diagonalDownLeft,
        );
      }
      final endX = keepVisible(cellX + (random.nextDouble() - 0.5) * 0.24);
      return (
        startX: cellX,
        startY: visibleInset,
        endX: endX,
        endY: 1 + exitInset,
        routeType: PacDotRouteType.topToBottom,
      );
    }

    if (row == 2) {
      final endX = keepVisible(cellX + (random.nextDouble() - 0.5) * 0.24);
      return (
        startX: cellX,
        startY: 1 - visibleInset,
        endX: endX,
        endY: -exitInset,
        routeType: PacDotRouteType.bottomToTop,
      );
    }

    if (column == 0 || column == 2) {
      final useHorizontalRoute =
          random.nextDouble() < config.sideHorizontalChance;
      if (useHorizontalRoute) {
        final startFromLeft = column == 0;
        final sideY = _randomSideY(random);
        return (
          startX: startFromLeft ? visibleInset : 1 - visibleInset,
          // Keep side entrances away from the user's usual center position.
          startY: sideY,
          endX: startFromLeft ? 1 + exitInset : -exitInset,
          endY: keepVisible(sideY + (random.nextDouble() - 0.5) * 0.18),
          routeType: startFromLeft
              ? PacDotRouteType.leftToRight
              : PacDotRouteType.rightToLeft,
        );
      }
      final sideY = _randomSideY(random);
      // Keep a vertical route long enough to be visible. An upper-side fruit
      // should travel downward, while a lower-side fruit should travel up.
      final travelsDown = sideY < 0.5;
      return (
        startX: cellX,
        startY: sideY,
        endX: keepVisible(cellX + (random.nextDouble() - 0.5) * 0.24),
        endY: travelsDown ? 1 + exitInset : -exitInset,
        routeType: travelsDown
            ? PacDotRouteType.topToBottom
            : PacDotRouteType.bottomToTop,
      );
    }

    final goesDown = random.nextBool();
    return (
      startX: cellX,
      startY: cellY,
      endX: keepVisible(cellX + (random.nextDouble() - 0.5) * 0.24),
      endY: goesDown ? 1 + exitInset : -exitInset,
      routeType: goesDown
          ? PacDotRouteType.topToBottom
          : PacDotRouteType.bottomToTop,
    );
  }

  static (int row, int column) _randomSpawnCell(
    math.Random random,
    List<int> weights,
  ) {
    final total = weights.fold<int>(0, (sum, weight) => sum + weight);
    var roll = random.nextInt(total);
    for (var index = 0; index < weights.length; index++) {
      roll -= weights[index];
      if (roll < 0) return (index ~/ 3, index % 3);
    }
    return (0, 0);
  }

  static double _randomCellX(math.Random random, int column) {
    switch (column) {
      case 0:
        return 0.16 + random.nextDouble() * 0.16;
      case 1:
        return 0.38 + random.nextDouble() * 0.24;
      case 2:
        return 0.72 + random.nextDouble() * 0.12;
    }
    return 0.5;
  }

  static double _randomSideY(math.Random random) {
    final upper = random.nextBool();
    return upper
        ? 0.16 + random.nextDouble() * 0.14
        : 0.70 + random.nextDouble() * 0.14;
  }

  static double _randomCellY(math.Random random, int row) {
    switch (row) {
      case 0:
        return 0.12;
      case 1:
        return 0.38 + random.nextDouble() * 0.24;
      case 2:
        return 0.88;
    }
    return 0.5;
  }

  static ({double left, double right, double top, double bottom})
  _fruitVisibleBounds(PacDotFoodType foodType) {
    // Alpha bounds after BoxFit.contain places each source image in the
    // square food container used by PacDotFoodOverlay.
    return switch (foodType) {
      PacDotFoodType.avocado => (
        left: 0.000,
        right: 0.995,
        top: 0.083,
        bottom: 0.912,
      ),
      PacDotFoodType.pineapple => (
        left: 0.213,
        right: 0.782,
        top: 0.000,
        bottom: 0.995,
      ),
      PacDotFoodType.watermelon => (
        left: 0.000,
        right: 0.899,
        top: 0.219,
        bottom: 0.778,
      ),
      PacDotFoodType.kiwifruit => (
        left: 0.000,
        right: 0.996,
        top: 0.191,
        bottom: 0.805,
      ),
      PacDotFoodType.dragonFruit => (
        left: 0.000,
        right: 0.995,
        top: 0.055,
        bottom: 0.940,
      ),
      PacDotFoodType.persimmon => (
        left: 0.000,
        right: 0.996,
        top: 0.218,
        bottom: 0.778,
      ),
      PacDotFoodType.strawberry => (
        left: 0.000,
        right: 0.995,
        top: 0.055,
        bottom: 0.941,
      ),
      PacDotFoodType.cherries => (
        left: 0.000,
        right: 0.995,
        top: 0.128,
        bottom: 0.867,
      ),
      PacDotFoodType.durian => (
        left: 0.090,
        right: 0.905,
        top: 0.000,
        bottom: 0.995,
      ),
      PacDotFoodType.blueberries => (
        left: 0.000,
        right: 0.995,
        top: 0.046,
        bottom: 0.949,
      ),
      PacDotFoodType.banana => (
        left: 0.000,
        right: 0.994,
        top: 0.030,
        bottom: 0.964,
      ),
      PacDotFoodType.orange => (
        left: 0.066,
        right: 0.939,
        top: 0.000,
        bottom: 0.996,
      ),
      PacDotFoodType.blueberryBunch => (
        left: 0.075,
        right: 0.905,
        top: 0.066,
        bottom: 0.920,
      ),
      PacDotFoodType.peach => (
        left: 0.056,
        right: 0.942,
        top: 0.098,
        bottom: 0.881,
      ),
      PacDotFoodType.mango => (
        left: 0.063,
        right: 0.933,
        top: 0.092,
        bottom: 0.910,
      ),
      PacDotFoodType.lemon => (
        left: 0.069,
        right: 0.947,
        top: 0.069,
        bottom: 0.904,
      ),
      PacDotFoodType.coconut => (
        left: 0.052,
        right: 0.963,
        top: 0.103,
        bottom: 0.913,
      ),
      PacDotFoodType.pear => (
        left: 0.070,
        right: 0.928,
        top: 0.057,
        bottom: 0.943,
      ),
      PacDotFoodType.apple => (
        left: 0.039,
        right: 0.965,
        top: 0.077,
        bottom: 0.919,
      ),
    };
  }

  static ({double left, double right, double top, double bottom})
  _playerCollisionBounds() {
    // The open-mouth image has a transparent mouth wedge and a narrower
    // visible bounding box. Collision must not shrink during that animation:
    // use the union of the open and closed Pac-Man visible bounds so the
    // entire character remains one stable hitbox.
    return (left: 0.093, right: 0.805, top: 0.170, bottom: 0.809);
  }

  ({double left, double right, double top, double bottom}) _fruitBounds(
    PacDotFoodType foodType, {
    required double centerX,
    required double centerY,
  }) {
    final visibleBounds = _fruitVisibleBounds(foodType);
    final foodSize = math.min(90.0, _viewportWidth * fruitBoxFraction);
    final scaleX = foodSize / _viewportWidth;
    final scaleY = foodSize / _viewportHeight;
    return (
      left: centerX + (visibleBounds.left - 0.5) * scaleX,
      right: centerX + (visibleBounds.right - 0.5) * scaleX,
      top: centerY + (visibleBounds.top - 0.5) * scaleY,
      bottom: centerY + (visibleBounds.bottom - 0.5) * scaleY,
    );
  }

  ({double left, double right, double top, double bottom}) _playerBounds({
    required double centerX,
    required double centerY,
  }) {
    final visibleBounds = _playerCollisionBounds();
    final characterSize = (_viewportWidth * characterSizeFraction)
        .clamp(68.0, 104.0)
        .toDouble();
    final scaleX = characterSize / _viewportWidth;
    final scaleY = characterSize / _viewportHeight;
    return (
      left: centerX + (visibleBounds.left - 0.5) * scaleX,
      right: centerX + (visibleBounds.right - 0.5) * scaleX,
      top: centerY + (visibleBounds.top - 0.5) * scaleY,
      bottom: centerY + (visibleBounds.bottom - 0.5) * scaleY,
    );
  }

  void update(
    Duration elapsed, {
    required double? playerX,
    required double? playerY,
  }) {
    if (isLevelFailed || isCompleted) return;
    _lastElapsed = elapsed;
    final previousPlayerPosition = _lastPlayerPosition;
    _lastPlayerPosition = playerX == null || playerY == null
        ? null
        : (x: playerX, y: playerY);
    // Use an index loop because reaching a target appends the next level's
    // dots to this list while the current frame is being processed.
    for (var dotIndex = 0; dotIndex < dots.length; dotIndex++) {
      final dot = dots[dotIndex];
      if (dot.isJudged) continue;

      if (elapsed < dot.appearAt) continue;
      final isExpired = elapsed - dot.appearAt >= dot.travelDuration;
      final position = dot.positionAt(elapsed);
      final previousPosition = dot.lastCheckedPosition ?? position;
      dot.lastCheckedPosition = position;
      final fruitBounds = _fruitBounds(
        dot.foodType,
        centerX: position.x,
        centerY: position.y,
      );
      final playerBounds = playerX == null || playerY == null
          ? null
          : _playerBounds(centerX: playerX, centerY: playerY);
      final directOffsetX = playerX == null
          ? double.infinity
          : (position.x - playerX).abs();
      final directOffsetY = playerY == null
          ? double.infinity
          : (position.y - playerY).abs();
      final directDistance = math.sqrt(
        directOffsetX * directOffsetX + directOffsetY * directOffsetY,
      );
      final directCollision =
          playerBounds != null && _rectanglesTouch(fruitBounds, playerBounds);
      final visualBounds = _fruitBounds(dot.foodType, centerX: 0, centerY: 0);
      final playerBoundsAtOrigin = playerX == null || playerY == null
          ? null
          : _playerBounds(centerX: 0, centerY: 0);
      final fruitPathCollision = playerBounds == null
          ? false
          : _segmentIntersectsRect(
              startX: previousPosition.x,
              startY: previousPosition.y,
              endX: position.x,
              endY: position.y,
              minX: playerBounds.left - visualBounds.right,
              maxX: playerBounds.right - visualBounds.left,
              minY: playerBounds.top - visualBounds.bottom,
              maxY: playerBounds.bottom - visualBounds.top,
            );
      final playerAndFruitPathCollision =
          playerX == null ||
              playerY == null ||
              previousPlayerPosition == null ||
              playerBoundsAtOrigin == null
          ? false
          : _segmentIntersectsRect(
              startX: previousPosition.x - previousPlayerPosition.x,
              startY: previousPosition.y - previousPlayerPosition.y,
              endX: position.x - playerX,
              endY: position.y - playerY,
              minX: playerBoundsAtOrigin.left - visualBounds.right,
              maxX: playerBoundsAtOrigin.right - visualBounds.left,
              minY: playerBoundsAtOrigin.top - visualBounds.bottom,
              maxY: playerBoundsAtOrigin.bottom - visualBounds.top,
            );
      final sweptCollision = fruitPathCollision || playerAndFruitPathCollision;
      if (directCollision || sweptCollision) {
        final isPerfect = directDistance <= perfectRadius;
        dot.judgement = isPerfect
            ? MotionGameJudgement.perfect
            : MotionGameJudgement.good;
        dot.judgedAt = elapsed;
        score += 1;
        collectedCount += 1;
        if (dot.level == currentLevel) currentLevelCollected += 1;
        currentCombo += 1;
        maxCombo = math.max(maxCombo, currentCombo);
        if (dot.level == currentLevel && currentLevelCollected >= levelTarget) {
          if (currentLevel == levelCount) {
            isCompleted = true;
          } else {
            _advanceLevel(elapsed);
            break;
          }
        }
        continue;
      }

      if (isExpired) {
        dot.judgement = MotionGameJudgement.miss;
        dot.judgedAt = elapsed;
        missCount += 1;
        currentCombo = 0;
      }
    }

    if (!isCompleted && levelElapsed >= levelDuration) {
      isLevelFailed = true;
      _markCurrentLevelAsMissed(elapsed);
    }
  }

  void _advanceLevel(Duration elapsed) {
    for (final dot in dots) {
      if (dot.level == currentLevel && !dot.isJudged) {
        dot.judgement = MotionGameJudgement.miss;
        dot.judgedAt = elapsed;
      }
    }
    currentLevel += 1;
    currentLevelCollected = 0;
    _levelStartedAt = elapsed;
    _populateLevel(currentLevel, elapsed);
  }

  void _markCurrentLevelAsMissed(Duration elapsed) {
    for (final dot in dots) {
      if (dot.level == currentLevel && !dot.isJudged) {
        dot.judgement = MotionGameJudgement.miss;
        dot.judgedAt = elapsed;
        missCount += 1;
      }
    }
  }

  void finish(Duration elapsed) {
    _lastElapsed = elapsed;
    for (final dot in dots) {
      if (dot.isJudged) continue;
      if (dot.appearAt <= elapsed) {
        dot.judgement = MotionGameJudgement.miss;
        dot.judgedAt = elapsed;
        missCount += 1;
      }
    }
    currentCombo = 0;
  }

  static bool _rectanglesTouch(
    ({double left, double right, double top, double bottom}) first,
    ({double left, double right, double top, double bottom}) second,
  ) {
    return first.left <= second.right &&
        first.right >= second.left &&
        first.top <= second.bottom &&
        first.bottom >= second.top;
  }

  static bool _segmentIntersectsRect({
    required double startX,
    required double startY,
    required double endX,
    required double endY,
    required double minX,
    required double maxX,
    required double minY,
    required double maxY,
  }) {
    final segmentX = endX - startX;
    final segmentY = endY - startY;
    var entry = 0.0;
    var exit = 1.0;

    bool clip(double start, double delta, double min, double max) {
      if (delta == 0) return start >= min && start <= max;
      final first = (min - start) / delta;
      final second = (max - start) / delta;
      final axisEntry = math.min(first, second);
      final axisExit = math.max(first, second);
      entry = math.max(entry, axisEntry);
      exit = math.min(exit, axisExit);
      return entry <= exit;
    }

    return clip(startX, segmentX, minX, maxX) &&
        clip(startY, segmentY, minY, maxY);
  }
}

class _PacDotLevelConfig {
  const _PacDotLevelConfig({
    required this.standardMinTravelMs,
    required this.standardMaxTravelMs,
    required this.fastMinTravelMs,
    required this.fastMaxTravelMs,
    required this.fastFruitChance,
    required this.minSpawnMs,
    required this.maxSpawnMs,
    required this.spawnWeights,
    required this.diagonalTopChance,
    required this.sideHorizontalChance,
  });

  final int standardMinTravelMs;
  final int standardMaxTravelMs;
  final int fastMinTravelMs;
  final int fastMaxTravelMs;
  final double fastFruitChance;
  final int minSpawnMs;
  final int maxSpawnMs;
  final List<int> spawnWeights;
  final double diagonalTopChance;
  final double sideHorizontalChance;
}

class MotionGameResult {
  const MotionGameResult({
    required this.gameType,
    required this.duration,
    required this.speedBpm,
    required this.laneCount,
    required this.score,
    required this.hitCount,
    required this.missCount,
    required this.maxCombo,
    required this.accuracy,
    this.collectedCount = 0,
  });

  final MotionGameType gameType;
  final Duration duration;
  final int speedBpm;
  final int laneCount;
  final int score;
  final int hitCount;
  final int missCount;
  final int maxCombo;
  final double accuracy;
  final int collectedCount;
}
