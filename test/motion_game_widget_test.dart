import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jumping_rhythm/main.dart';
import 'package:jumping_rhythm/motion_game.dart';
import 'package:jumping_rhythm/motion_game_page.dart';

void main() {
  testWidgets('home timed-count panel exposes only the fruit motion game', (
    tester,
  ) async {
    var openedPacDotGame = false;
    await tester.pumpWidget(
      MaterialApp(
        home: HomePage(
          onStart: (_) {},
          onOpenPacDotGame: () => openedPacDotGame = true,
        ),
      ),
    );

    expect(find.text('定时定数'), findsOneWidget);
    expect(find.text('跳绳'), findsOneWidget);
    expect(find.text('体感游戏'), findsOneWidget);
    expect(find.byKey(const Key('training-mode-row')), findsOneWidget);

    await tester.tap(find.byKey(const Key('competitive-mode-motion')));
    await tester.pump();

    expect(find.byKey(const Key('training-mode-row')), findsNothing);
    expect(find.text('体感游戏'), findsOneWidget);
    expect(find.text('节奏跳跳乐'), findsNothing);
    expect(find.text('跟着节奏踩格子，踩得准就得分'), findsNothing);
    expect(find.text('进入节奏跳跳乐'), findsNothing);
    expect(find.text('水果吃吃吃'), findsOneWidget);
    expect(find.text('左右移动吃水果，吃得越多分越高'), findsOneWidget);
    expect(find.text('进入水果吃吃吃'), findsOneWidget);
    expect(find.byKey(const Key('fruit-game-logo')), findsOneWidget);
    expect(find.byKey(const Key('motion-game-choice-rhythm')), findsNothing);
    expect(find.text('60 秒起步'), findsNothing);
    expect(find.text('简单 / 困难可选'), findsNothing);
    expect(find.text('左右移动识别'), findsNothing);

    await tester.tap(find.byKey(const Key('motion-game-choice-pac-dots')));
    await tester.pump();
    expect(find.text('左右移动吃水果，吃得越多分越高'), findsOneWidget);
    expect(find.text('进入水果吃吃吃'), findsOneWidget);
    final pacDotStart = find.byKey(const Key('motion-game-start-button'));
    await tester.ensureVisible(pacDotStart);
    await tester.tap(pacDotStart);
    expect(openedPacDotGame, isTrue);

    final normalTab = find.byKey(const Key('competitive-mode-normal'));
    await tester.ensureVisible(normalTab);
    await tester.tap(normalTab);
    await tester.pump();
    expect(find.byKey(const Key('training-mode-row')), findsOneWidget);
  });

  testWidgets('explicit rhythm type remains available internally', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: MotionGamePage(gameType: MotionGameType.rhythm)),
    );

    expect(find.text('游戏设置'), findsOneWidget);
    expect(find.text('节奏跳跳乐'), findsNWidgets(2));
    expect(find.text('2轨 · 简单'), findsOneWidget);
    expect(find.text('4轨 · 困难'), findsOneWidget);
    expect(find.text('点击开始后进入游戏画面，检测到全身和双脚后自动进行 3、2、1 倒计时。'), findsOneWidget);
    expect(find.text('请进入画面，检测到双脚会自动开始'), findsNothing);
    expect(find.byKey(const Key('motion-game-start-button')), findsOneWidget);
  });

  testWidgets('motion game defaults to the fruit setup copy', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: MotionGamePage()));

    expect(find.text('水果吃吃吃'), findsNothing);
    expect(find.text('录制前提醒'), findsOneWidget);
    expect(find.text('动作准备'), findsOneWidget);
    expect(find.text('跟着示例动作移动'), findsOneWidget);
    expect(find.byKey(const Key('fruit-pre-game-page')), findsOneWidget);
    expect(find.byKey(const Key('motion-game-start-button')), findsOneWidget);
    expect(find.text('确认，开始游戏'), findsOneWidget);
    expect(find.text('5 关闯关 · 每关 60 秒'), findsOneWidget);
    expect(find.text('站到画面中央，保持上半身入框'), findsOneWidget);
    expect(find.text('基础速度'), findsNothing);
    expect(find.text('BPM'), findsNothing);
    expect(find.text('2轨 · 简单'), findsNothing);
    expect(find.text('4轨 · 困难'), findsNothing);
    expect(find.byKey(const Key('motion-game-start-button')), findsOneWidget);
  });

  testWidgets('fruit setup uses the light system surfaces', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: MotionGamePage()));

    final overlays = tester
        .widgetList<AnnotatedRegion<SystemUiOverlayStyle>>(
          find.byType(AnnotatedRegion<SystemUiOverlayStyle>),
        )
        .toList();
    final overlay = overlays.firstWhere(
      (candidate) => candidate.value.statusBarColor == const Color(0xfff7f9fb),
    );

    expect(overlay.value.statusBarColor, const Color(0xfff7f9fb));
    expect(overlay.value.systemNavigationBarColor, const Color(0xfff7f9fb));
    expect(overlay.value.statusBarIconBrightness, Brightness.dark);
    expect(overlay.value.systemNavigationBarIconBrightness, Brightness.dark);

    final scaffolds = tester.widgetList<Scaffold>(find.byType(Scaffold));
    expect(
      scaffolds.any(
        (scaffold) => scaffold.backgroundColor == const Color(0xfff7f9fb),
      ),
      isTrue,
    );
  });
}
