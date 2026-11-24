import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';
import 'package:jumping_rhythm/motion_game.dart';
import 'package:jumping_rhythm/motion_game_page.dart';

void main() {
  test('uses the realtime pose model only for the pac dot game', () {
    expect(
      poseDetectionModelForMotionGame(MotionGameType.pacDots),
      PoseDetectionModel.base,
    );
    expect(
      poseDetectionModelForMotionGame(MotionGameType.rhythm),
      PoseDetectionModel.accurate,
    );
  });

  test(
    'normalizes the chest anchor from pose pixels into preview coordinates',
    () {
      final anchor = normalizeMotionAnchor(
        x: 160,
        y: 144,
        imageWidth: 640,
        imageHeight: 480,
        mirrorX: true,
      );

      expect(anchor.$1, closeTo(0.75, 0.001));
      expect(anchor.$2, closeTo(0.3, 0.001));
    },
  );

  test('keeps an edge anchor available for large pac dot movements', () {
    final anchor = normalizeMotionAnchor(
      x: -64,
      y: 240,
      imageWidth: 640,
      imageHeight: 480,
      mirrorX: false,
      allowOutside: true,
    );

    expect(anchor.$1, lessThan(0));
    expect(anchor.$2, closeTo(0.5, 0.001));
  });

  group('MotionGameEngine', () {
    test('generates a four-lane chart using both feet', () {
      final engine = MotionGameEngine(durationSeconds: 60);

      expect(engine.speedBpm, 70);
      expect(engine.notes, isNotEmpty);
      expect(
        engine.notes.every((note) => note.lane >= 0 && note.lane < 4),
        isTrue,
      );
      expect(
        engine.notes.map((note) => note.foot).toSet(),
        containsAll(<MotionGameFoot>{
          MotionGameFoot.left,
          MotionGameFoot.right,
        }),
      );
    });

    test('speed setting controls note spacing', () {
      final slow = MotionGameEngine(durationSeconds: 60, speedBpm: 60);
      final fast = MotionGameEngine(durationSeconds: 60, speedBpm: 100);

      expect(
        slow.notes[1].hitAt - slow.notes[0].hitAt,
        MotionGameEngine.beatIntervalFor(60),
      );
      expect(
        fast.notes[1].hitAt - fast.notes[0].hitAt,
        MotionGameEngine.beatIntervalFor(100),
      );
      expect(slow.notes[1].hitAt, greaterThan(fast.notes[1].hitAt));
    });

    test('supports a simpler two-lane chart', () {
      final engine = MotionGameEngine(durationSeconds: 30, laneCount: 2);

      expect(engine.laneCount, 2);
      expect(
        engine.notes.every((note) => note.lane >= 0 && note.lane < 2),
        isTrue,
      );
    });

    test('builds a two-dimensional food chart for the dot-eating game', () {
      final engine = PacDotGameEngine(durationSeconds: 30, speedBpm: 70);

      expect(engine.dots, isNotEmpty);
      expect(
        engine.dots.every(
          (dot) =>
              dot.x >= -0.15 &&
              dot.x <= 1.15 &&
              dot.y >= -0.15 &&
              dot.y <= 1.15 &&
              dot.endX >= -0.15 &&
              dot.endX <= 1.15 &&
              dot.endY >= -0.15 &&
              dot.endY <= 1.15,
        ),
        isTrue,
      );
      expect(
        engine.dots.every(
          (dot) => switch (dot.routeType) {
            PacDotRouteType.topToBottom ||
            PacDotRouteType.bottomToTop => (dot.endY - dot.y).abs() >= 0.4,
            PacDotRouteType.leftToRight ||
            PacDotRouteType.rightToLeft => (dot.endX - dot.x).abs() >= 1.0,
            PacDotRouteType.diagonalDownRight ||
            PacDotRouteType.diagonalDownLeft =>
              (dot.endX - dot.x).abs() >= 0.4 &&
                  (dot.endY - dot.y).abs() >= 0.4,
          },
        ),
        isTrue,
      );
      expect(
        engine.dots.any(
          (dot) =>
              dot.routeType == PacDotRouteType.topToBottom ||
              dot.routeType == PacDotRouteType.bottomToTop,
        ),
        isTrue,
      );

      final first = engine.dots.first;
      final firstPosition = first.positionAt(first.appearAt);
      engine.update(
        first.appearAt,
        playerX: firstPosition.x,
        playerY: firstPosition.y,
      );

      expect(engine.collectedCount, 1);
      expect(engine.score, 1);
      expect(first.judgement, MotionGameJudgement.perfect);
    });

    test('distributes routes across left, center, and right positions', () {
      final engine = PacDotGameEngine(
        durationSeconds: 300,
        speedBpm: 70,
        random: math.Random(17),
      );

      final startXs = engine.dots.take(40).map((dot) => dot.x).toList();

      expect(startXs.any((x) => x < 0.34), isTrue);
      expect(startXs.any((x) => x > 0.66), isTrue);
      expect(startXs.every((x) => x < 0.34 || x > 0.66), isTrue);
    });

    test('supports side routes and keeps newly spawned fruit visible', () {
      final engine = PacDotGameEngine(
        durationSeconds: 300,
        speedBpm: 70,
        random: math.Random(17),
      );

      expect(
        engine.dots.any(
          (dot) =>
              dot.routeType == PacDotRouteType.leftToRight ||
              dot.routeType == PacDotRouteType.rightToLeft,
        ),
        isTrue,
      );
      expect(
        engine.dots
            .take(40)
            .every(
              (dot) =>
                  dot.x >= 0.12 &&
                  dot.x <= 0.88 &&
                  dot.y >= 0.12 &&
                  dot.y <= 0.88,
            ),
        isTrue,
      );
      expect(
        engine.dots.take(40).every((dot) => dot.y < 0.34 || dot.y > 0.66),
        isTrue,
      );

      final sideDots = engine.dots
          .where(
            (dot) =>
                dot.routeType == PacDotRouteType.leftToRight ||
                dot.routeType == PacDotRouteType.rightToLeft,
          )
          .toList();
      expect(sideDots, isNotEmpty);
      expect(sideDots.every((dot) => dot.y < 0.34 || dot.y > 0.66), isTrue);
    });

    test('keeps most diagonal fruit entering from the top row', () {
      final engine = PacDotGameEngine(
        durationSeconds: 300,
        speedBpm: 70,
        random: math.Random(17),
      );
      final diagonalDots = engine.dots
          .where(
            (dot) =>
                dot.routeType == PacDotRouteType.diagonalDownRight ||
                dot.routeType == PacDotRouteType.diagonalDownLeft,
          )
          .toList();
      final sideBornDiagonalDots = diagonalDots
          .where((dot) => dot.y > 0.13)
          .length;

      expect(diagonalDots, isNotEmpty);
      expect(sideBornDiagonalDots / diagonalDots.length, lessThan(0.45));
    });

    test('adds fruit cumulatively without removing earlier fruit', () {
      expect(PacDotFoodType.values, hasLength(19));
      expect(
        PacDotGameEngine.fruitOrderByCommonness,
        orderedEquals([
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
        ]),
      );
      expect(
        PacDotGameEngine.foodTypesForLevel(1),
        orderedEquals(PacDotGameEngine.fruitOrderByCommonness.take(4)),
      );
      expect(
        PacDotGameEngine.foodTypesForLevel(3),
        orderedEquals(PacDotGameEngine.fruitOrderByCommonness.take(10)),
      );
      expect(
        PacDotGameEngine.foodTypesForLevel(5),
        orderedEquals(PacDotGameEngine.fruitOrderByCommonness),
      );
      for (var level = 2; level <= PacDotGameEngine.levelCount; level++) {
        expect(
          PacDotGameEngine.foodTypesForLevel(level),
          containsAll(PacDotGameEngine.foodTypesForLevel(level - 1)),
        );
      }
    });

    test('collects an overlapping fruit and catches a fruit between ticks', () {
      final engine = PacDotGameEngine(durationSeconds: 30, speedBpm: 70);
      final first = engine.dots.first;
      final start = first.appearAt;
      final firstTick = start + first.travelDuration ~/ 3;
      final secondTick = start + first.travelDuration * 2 ~/ 3;
      final crossing = first.positionAt(start + first.travelDuration ~/ 2);

      engine.update(firstTick, playerX: null, playerY: null);
      engine.update(secondTick, playerX: crossing.x, playerY: crossing.y);

      expect(engine.collectedCount, greaterThanOrEqualTo(1));
      expect(first.judgement, isNotNull);
    });

    test(
      'does not collect from the transparent area outside a fruit sprite',
      () {
        final engine = PacDotGameEngine(durationSeconds: 30, speedBpm: 70);
        final first = engine.dots.first;
        final position = first.positionAt(first.appearAt);
        final towardCenter = position.x < 0.5 ? 1 : -1;

        engine.update(
          first.appearAt,
          playerX: position.x + towardCenter * 0.22,
          playerY: position.y,
        );

        expect(engine.collectedCount, 0);
        expect(first.judgement, isNull);
      },
    );

    test('collects when visible fruit and player bounds touch', () {
      final engine = PacDotGameEngine(durationSeconds: 30, speedBpm: 70);
      final first = engine.dots.first;
      final position = first.positionAt(first.appearAt);

      engine.update(
        first.appearAt,
        playerX: position.x + 0.16,
        playerY: position.y,
      );

      expect(engine.collectedCount, 1);
      expect(first.judgement, isNotNull);
    });

    test('collects when visible fruit and player bounds touch vertically', () {
      final engine = PacDotGameEngine(durationSeconds: 30, speedBpm: 70);
      final first = engine.dots.first;
      final position = first.positionAt(first.appearAt);
      final verticalDirection = position.y < 0.5 ? 1 : -1;

      engine.update(
        first.appearAt,
        playerX: position.x,
        playerY: position.y + verticalDirection * 0.065,
      );

      expect(engine.collectedCount, 1);
      expect(first.judgement, isNotNull);
    });

    test('keeps the whole Pac-Man body as one stable collision area', () {
      final engine = PacDotGameEngine(durationSeconds: 30, speedBpm: 70);
      final first = engine.dots.first;
      final position = first.positionAt(first.appearAt);

      // This places the player just to the left of the fruit. The open-mouth
      // artwork has a transparent wedge on its right side, but the complete
      // Pac-Man body should still collect the fruit without waiting for the
      // mouth animation to change.
      engine.update(
        first.appearAt,
        playerX: position.x - 0.15,
        playerY: position.y,
      );

      expect(engine.collectedCount, 1);
      expect(first.judgement, isNotNull);
    });

    test(
      'collects when the player crosses a fruit between position updates',
      () {
        final engine = PacDotGameEngine(durationSeconds: 30, speedBpm: 70);
        final first = engine.dots.first;
        final position = first.positionAt(first.appearAt);

        engine.update(
          first.appearAt,
          playerX: position.x - 0.25,
          playerY: position.y,
        );
        engine.update(
          first.appearAt,
          playerX: position.x + 0.25,
          playerY: position.y,
        );

        expect(engine.collectedCount, 1);
        expect(first.judgement, isNotNull);
      },
    );

    test(
      'uses viewport height for vertical collision instead of viewport width',
      () {
        final engine = PacDotGameEngine(durationSeconds: 30, speedBpm: 70);
        final first = engine.dots.first;
        final position = first.positionAt(first.appearAt);
        final verticalDirection = position.y < 0.5 ? 1 : -1;

        // The game is rendered in a portrait viewport. A width-normalized
        // hitbox would incorrectly collect this fruit before the visible
        // sprites touch vertically.
        engine.update(
          first.appearAt,
          playerX: position.x,
          playerY: position.y + verticalDirection * 0.12,
        );

        expect(engine.collectedCount, 0);
        expect(first.judgement, isNull);
      },
    );

    test('does not collect while a fruit still has a visible vertical gap', () {
      final engine = PacDotGameEngine(durationSeconds: 30, speedBpm: 70);
      final first = engine.dots.first;
      final position = first.positionAt(first.appearAt);
      final verticalDirection = position.y < 0.5 ? 1 : -1;

      engine.update(
        first.appearAt,
        playerX: position.x,
        playerY: position.y + verticalDirection * 0.14,
      );

      expect(engine.collectedCount, 0);
      expect(first.judgement, isNull);
    });

    test('adds fast fruits and increases their share by level', () {
      final engine = PacDotGameEngine(
        durationSeconds: 60,
        speedBpm: 70,
        random: math.Random(7),
      );
      final fast = engine.dots
          .where((dot) => dot.speedTier == PacDotSpeedTier.fast)
          .toList();
      final standard = engine.dots
          .where((dot) => dot.speedTier == PacDotSpeedTier.standard)
          .toList();

      expect(fast, isNotEmpty);
      expect(standard, isNotEmpty);
      expect(
        fast.every((dot) => dot.travelDuration < standard.first.travelDuration),
        isTrue,
      );
      expect([
        for (var level = 1; level <= PacDotGameEngine.levelCount; level++)
          PacDotGameEngine.fastFruitChanceForLevel(level),
      ], orderedEquals([0.15, 0.25, 0.35, 0.45, 0.55]));
    });

    test('exposes a five-second countdown before a pac dot level ends', () {
      final engine = PacDotGameEngine(
        durationSeconds: 300,
        random: math.Random(3),
      );

      engine.update(const Duration(seconds: 55), playerX: null, playerY: null);
      expect(
        MotionGameController.pacDotLevelCountdownFor(engine.levelElapsed),
        5,
      );

      engine.update(const Duration(seconds: 59), playerX: null, playerY: null);
      expect(
        MotionGameController.pacDotLevelCountdownFor(engine.levelElapsed),
        1,
      );

      engine.update(const Duration(seconds: 60), playerX: null, playerY: null);
      expect(
        MotionGameController.pacDotLevelCountdownFor(engine.levelElapsed),
        0,
      );
    });

    test('food travels across the screen and expires after its route', () {
      final engine = PacDotGameEngine(durationSeconds: 30, speedBpm: 70);
      final first = engine.dots.first;
      final halfway = first.positionAt(
        first.appearAt + first.travelDuration ~/ 2,
      );

      expect(halfway.x, isNot(first.x));
      expect(halfway.y, isNot(first.y));
      expect(halfway.x, inInclusiveRange(0.02, 0.98));
      expect(halfway.y, inInclusiveRange(0.02, 0.98));

      engine.update(
        first.appearAt + first.travelDuration,
        playerX: null,
        playerY: null,
      );

      expect(first.judgement, MotionGameJudgement.miss);
      expect(engine.missCount, greaterThanOrEqualTo(1));
    });

    test('advances to the next level when the target is reached', () {
      final engine = PacDotGameEngine(durationSeconds: 300, speedBpm: 70);
      final first = engine.dots.first;
      engine.currentLevelCollected = engine.levelTarget - 1;
      final position = first.positionAt(first.appearAt);

      engine.update(first.appearAt, playerX: position.x, playerY: position.y);

      expect(engine.currentLevel, 2);
      expect(engine.currentLevelCollected, 0);
      expect(engine.dots.any((dot) => dot.level == 2), isTrue);
      expect(engine.isLevelFailed, isFalse);
    });

    test('scores a perfect hit only for the note foot and lane', () {
      final engine = MotionGameEngine(durationSeconds: 30);
      final first = engine.notes.first;

      engine.update(
        first.hitAt,
        leftLane: first.foot == MotionGameFoot.left ? first.lane : null,
        rightLane: first.foot == MotionGameFoot.right ? first.lane : null,
      );

      expect(engine.score, 100);
      expect(engine.hitCount, 1);
      expect(engine.missCount, 0);
      expect(first.judgement, MotionGameJudgement.perfect);
    });

    test('wrong foot does not score and becomes a miss after the window', () {
      final engine = MotionGameEngine(durationSeconds: 30);
      final first = engine.notes.first;

      engine.update(
        first.hitAt,
        leftLane: first.foot == MotionGameFoot.left ? null : first.lane,
        rightLane: first.foot == MotionGameFoot.right ? null : first.lane,
      );
      expect(engine.hitCount, 0);

      engine.update(
        first.hitAt +
            MotionGameEngine.hitWindow +
            const Duration(milliseconds: 1),
        leftLane: null,
        rightLane: null,
      );
      expect(engine.missCount, 1);
      expect(first.judgement, MotionGameJudgement.miss);
    });

    test('accuracy is based on judged notes only', () {
      final engine = MotionGameEngine(durationSeconds: 30);
      final first = engine.notes.first;
      engine.update(
        first.hitAt,
        leftLane: first.foot == MotionGameFoot.left ? first.lane : null,
        rightLane: first.foot == MotionGameFoot.right ? first.lane : null,
      );

      expect(engine.accuracy, 1);
    });
  });
}
