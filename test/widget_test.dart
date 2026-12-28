import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:jumping_rhythm/course_plan.dart';
import 'package:jumping_rhythm/jump_counter.dart';
import 'package:jumping_rhythm/main.dart';
import 'package:jumping_rhythm/training_history.dart';
import 'package:jumping_rhythm/training_media.dart';

class FakeRecordingSession extends ValueNotifier<RecordingSessionState>
    implements RecordingSession {
  FakeRecordingSession({this.fullBodyVisibleOnInitialize = true})
    : super(const RecordingSessionState.idle());

  final bool fullBodyVisibleOnInitialize;
  var initialized = false;
  var stopped = false;
  var recordingStarted = false;
  var switchedCamera = false;
  var countingEnabled = false;
  Completer<void>? stopCompleter;
  Object? stopError;
  final backgroundMusicDuckStates = <bool>[];

  @override
  Future<void> initialize() async {
    initialized = true;
    value = value.copyWith(
      status: RecordingStatus.recording,
      elapsed: const Duration(seconds: 12),
      jumpState: JumpCounterState.initial().copyWith(
        totalJumps: 18,
        currentBpm: 136,
        isPoseReliable: true,
        isFullBodyVisible: fullBodyVisibleOnInitialize,
      ),
    );
  }

  @override
  Future<void> setCountingEnabled(bool enabled) async {
    countingEnabled = enabled;
  }

  @override
  Future<void> setActionTitle(String title) async {}

  @override
  Future<void> setBackgroundMusicDucked(bool ducked) async {
    backgroundMusicDuckStates.add(ducked);
  }

  @override
  Future<void> startRecording() async {
    recordingStarted = true;
  }

  @override
  Future<void> stop() async {
    stopped = true;
    await stopCompleter?.future;
    final error = stopError;
    if (error != null) throw error;
    value = value.copyWith(
      status: RecordingStatus.finished,
      videoPath: '/tmp/jump-session.mov',
    );
  }

  @override
  Widget buildPreview({bool showPoseOverlay = true}) => Stack(
    fit: StackFit.expand,
    children: [
      const ColoredBox(color: Colors.black),
      PoseOverlayLayer(
        show: showPoseOverlay,
        poseOverlay: PoseOverlayData(landmarks: const {}),
        mirrorX: false,
      ),
    ],
  );

  @override
  Future<void> switchCamera() async {
    switchedCamera = true;
  }

  @override
  Future<void> close() async {}
}

class DelayedSwitchRecordingSession extends ValueNotifier<RecordingSessionState>
    implements RecordingSession {
  DelayedSwitchRecordingSession()
    : switchCompleter = Completer<void>(),
      super(const RecordingSessionState.idle());

  final Completer<void> switchCompleter;
  var switchCalls = 0;
  var countingEnabled = false;

  @override
  Future<void> initialize() async {
    value = value.copyWith(
      status: RecordingStatus.recording,
      elapsed: const Duration(seconds: 1),
      jumpState: JumpCounterState.initial().copyWith(
        isPoseReliable: true,
        isFullBodyVisible: true,
      ),
    );
  }

  @override
  Future<void> setCountingEnabled(bool enabled) async {
    countingEnabled = enabled;
  }

  @override
  Future<void> setActionTitle(String title) async {}

  @override
  Future<void> setBackgroundMusicDucked(bool ducked) async {}

  @override
  Future<void> startRecording() async {}

  @override
  Future<void> stop() async {}

  @override
  Widget buildPreview({bool showPoseOverlay = true}) =>
      const ColoredBox(color: Colors.black);

  @override
  Future<void> switchCamera() async {
    switchCalls += 1;
    await switchCompleter.future;
  }

  @override
  Future<void> close() async {}
}

void main() {
  testWidgets('shows the main Jumping Rhythm shell', (tester) async {
    await tester.pumpWidget(const MyApp());

    expect(find.text('跳跳跳绳'), findsOneWidget);
    expect(find.text('今日目标'), findsOneWidget);
    expect(find.text('完成 1,000 次跳绳'), findsOneWidget);
    expect(find.text('定时'), findsOneWidget);
    expect(find.text('开始跳绳'), findsWidgets);
    expect(find.text('快速训练'), findsOneWidget);
    expect(find.text('训练计划'), findsOneWidget);
    expect(find.text('首页'), findsOneWidget);
    expect(find.text('统计'), findsOneWidget);
    expect(find.text('训练'), findsOneWidget);
    expect(find.text('我的'), findsOneWidget);
  });

  testWidgets('uses the native system font for Chinese text', (tester) async {
    await tester.pumpWidget(const MyApp());

    final materialApp = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(materialApp.theme?.textTheme.bodyMedium?.fontFamily, isNot('sans'));
  });

  testWidgets('opens recording flow from the home action', (tester) async {
    SharedPreferences.setMockInitialValues({'user_weight_kg': 60.0});
    await tester.pumpWidget(const MyApp());

    await tester.ensureVisible(find.byKey(const Key('home-start-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('home-start-button')));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpAndSettle();
    await tester.pumpAndSettle();

    expect(find.text('录制前提醒'), findsOneWidget);
    expect(find.text('请保持设备稳定'), findsOneWidget);
    expect(find.text('正在跳绳'), findsNothing);
    await tester.tap(find.byKey(const Key('recording-notice-confirm-button')));
    await tester.pumpAndSettle();

    expect(find.text('正在跳绳'), findsOneWidget);
    expect(find.byType(RecordingDashboard), findsNothing);
  });

  testWidgets('recording stability notice can be permanently disabled', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'user_weight_kg': 60.0});
    await tester.pumpWidget(const MyApp());

    await tester.ensureVisible(find.byKey(const Key('home-start-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('home-start-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('recording-notice-do-not-show-row')));
    await tester.tap(find.byKey(const Key('recording-notice-confirm-button')));
    await tester.pumpAndSettle();

    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getBool('recording_stability_notice_disabled'), isTrue);
    expect(find.text('正在跳绳'), findsOneWidget);
  });

  testWidgets('disabled recording notice is skipped on later sessions', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'user_weight_kg': 60.0,
      'recording_stability_notice_disabled': true,
    });
    await tester.pumpWidget(const MyApp());

    await tester.ensureVisible(find.byKey(const Key('home-start-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('home-start-button')));
    await tester.pumpAndSettle();

    expect(find.text('录制前提醒'), findsNothing);
    expect(find.text('正在跳绳'), findsOneWidget);
  });

  testWidgets('fourth home recording shows the free usage limit dialog', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'user_weight_kg': 60.0,
      'recording_stability_notice_disabled': true,
      'home_recording_usage_count_v1': 3,
    });
    await tester.pumpWidget(const MyApp());

    await tester.ensureVisible(find.byKey(const Key('home-start-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('home-start-button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('免费体验次数已用完'), findsOneWidget);
    expect(find.text('开通会员'), findsOneWidget);
    expect(find.text('知道了'), findsOneWidget);
    expect(find.byKey(const Key('free-usage-indicator')), findsNothing);
    expect(find.text('今日免费体验'), findsNothing);
    expect(find.text('0 / 3 次'), findsNothing);
    expect(find.byType(Dialog), findsOneWidget);
    final freeLimitTitle = tester.widget<Text>(find.text('免费体验次数已用完'));
    expect(freeLimitTitle.style?.fontFamilyFallback, contains('PingFang SC'));
    expect(
      freeLimitTitle.style?.fontFamilyFallback,
      contains('Noto Sans CJK SC'),
    );
    expect(find.text('正在跳绳'), findsNothing);
    expect(
      await UserSettingsStore().loadHomeRecordingUsageCount(),
      UserSettingsStore.freeHomeRecordingLimit,
    );
  });

  testWidgets('free limit dialog can be dismissed without starting training', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'user_weight_kg': 60.0,
      'recording_stability_notice_disabled': true,
      'home_recording_usage_count_v1': 3,
    });
    await tester.pumpWidget(const MyApp());

    await tester.ensureVisible(find.byKey(const Key('home-start-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('home-start-button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    await tester.tap(find.byKey(const Key('free-limit-dismiss-button')));
    await tester.pumpAndSettle();

    expect(find.text('免费体验次数已用完'), findsNothing);
    expect(find.text('会员订阅'), findsNothing);
    expect(find.text('正在跳绳'), findsNothing);
    expect(await UserSettingsStore().loadHomeRecordingUsageCount(), 3);
  });

  testWidgets('free limit dialog opens membership from the breathing CTA', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'user_weight_kg': 60.0,
      'recording_stability_notice_disabled': true,
      'home_recording_usage_count_v1': 3,
    });
    await tester.pumpWidget(const MyApp());

    await tester.ensureVisible(find.byKey(const Key('home-start-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('home-start-button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    final breathingButton = find.byKey(
      const Key('free-limit-membership-button'),
    );
    expect(breathingButton, findsOneWidget);
    await tester.tap(find.text('开通会员'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('会员订阅'), findsOneWidget);
  });

  testWidgets('third free home recording is allowed and consumed', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'user_weight_kg': 60.0,
      'recording_stability_notice_disabled': true,
      'home_recording_usage_count_v1': 2,
    });
    await tester.pumpWidget(const MyApp());

    await tester.ensureVisible(find.byKey(const Key('home-start-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('home-start-button')));
    await tester.pumpAndSettle();

    expect(find.text('会员订阅'), findsNothing);
    expect(find.text('正在跳绳'), findsOneWidget);
    expect(
      await UserSettingsStore().loadHomeRecordingUsageCount(),
      UserSettingsStore.freeHomeRecordingLimit,
    );
  });

  testWidgets('member can start home recording after three free uses', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'user_weight_kg': 60.0,
      'recording_stability_notice_disabled': true,
      'home_recording_usage_count_v1': 3,
    });
    await CourseProgressStore().grantCourseAccess(ThirtyDayCourse.id);
    await tester.pumpWidget(const MyApp());

    await tester.ensureVisible(find.byKey(const Key('home-start-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('home-start-button')));
    await tester.pumpAndSettle();

    expect(find.text('会员订阅'), findsNothing);
    expect(find.text('正在跳绳'), findsOneWidget);
  });

  testWidgets('home mode selection updates the plan before starting', (
    tester,
  ) async {
    JumpSessionPlan? startedPlan;

    await tester.pumpWidget(
      MaterialApp(home: HomePage(onStart: (plan) => startedPlan = plan)),
    );

    await tester.tap(find.byKey(const Key('training-mode-targetCount')));
    await tester.pump();

    expect(
      find.byKey(const Key('training-mode-targetCount-selected')),
      findsOneWidget,
    );
    expect(find.text('100 次'), findsOneWidget);

    await tester.tap(find.byKey(const Key('training-adjust-increase')));
    await tester.pump();

    expect(find.text('200 次'), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('home-start-button')));
    await tester.tap(find.byKey(const Key('home-start-button')));

    expect(startedPlan?.mode, JumpTrainingMode.targetCount);
    expect(startedPlan?.targetJumps, 200);
  });

  testWidgets('daily goal action starts free training', (tester) async {
    JumpSessionPlan? startedPlan;
    await tester.pumpWidget(
      MaterialApp(home: HomePage(onStart: (plan) => startedPlan = plan)),
    );

    await tester.tap(find.byKey(const Key('daily-goal-start-button')));

    expect(startedPlan?.mode, JumpTrainingMode.free);
    expect(startedPlan?.targetDuration, isNull);
    expect(startedPlan?.targetJumps, isNull);
  });

  testWidgets('daily goal can be changed from profile settings', (
    tester,
  ) async {
    int? savedGoal;
    var dailyGoal = 1000;
    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, setHostState) => Scaffold(
            body: ProfilePage(
              dailyGoal: dailyGoal,
              onDailyGoalChanged: (goal) async {
                savedGoal = goal;
                setHostState(() => dailyGoal = goal);
              },
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final dailyGoalSettings = find.byKey(
      const Key('profile-daily-goal-settings'),
    );
    await tester.ensureVisible(dailyGoalSettings);
    expect(find.text('1,000 次'), findsOneWidget);
    await tester.tap(dailyGoalSettings);
    await tester.pumpAndSettle();
    expect(find.text('设置今日目标'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('daily-goal-input')), '1500');
    await tester.tap(find.byKey(const Key('daily-goal-save')));
    await tester.pumpAndSettle();

    expect(savedGoal, 1500);
    expect(find.text('1,500 次'), findsOneWidget);
  });

  testWidgets('daily goal card no longer shows a settings gear', (
    tester,
  ) async {
    await tester.pumpWidget(MaterialApp(home: HomePage(onStart: (_) {})));

    expect(find.byKey(const Key('daily-goal-settings')), findsNothing);
    expect(find.byIcon(Icons.settings_rounded), findsNothing);
  });

  testWidgets('one minute challenge only shows its own best jump count', (
    tester,
  ) async {
    JumpSessionPlan? startedPlan;
    final now = DateTime.now();
    final records = [
      TrainingRecord(
        id: 'challenge',
        startedAt: now,
        jumps: 149,
        duration: const Duration(minutes: 1),
        bpm: 149,
        calories: 12,
        mode: JumpTrainingMode.timed.name,
        groups: 1,
        isOneMinuteChallenge: true,
      ),
      TrainingRecord(
        id: 'ordinary-timed',
        startedAt: now,
        jumps: 500,
        duration: const Duration(minutes: 1),
        bpm: 500,
        calories: 20,
        mode: JumpTrainingMode.timed.name,
        groups: 1,
      ),
    ];
    await tester.pumpWidget(
      MaterialApp(
        home: HomePage(records: records, onStart: (plan) => startedPlan = plan),
      ),
    );

    expect(find.text('一分钟挑战'), findsOneWidget);
    expect(find.text('149 次', findRichText: true), findsOneWidget);
    expect(find.text('500 次', findRichText: true), findsNothing);

    final challengeCard = find.byKey(const Key('one-minute-challenge-card'));
    await tester.ensureVisible(challengeCard);
    await tester.tap(challengeCard);

    expect(startedPlan?.mode, JumpTrainingMode.timed);
    expect(startedPlan?.targetDuration, const Duration(minutes: 1));
    expect(startedPlan?.isOneMinuteChallenge, isTrue);
  });

  testWidgets('home training card shows current plan and opens training', (
    tester,
  ) async {
    var openedTraining = false;
    await tester.pumpWidget(
      MaterialApp(
        home: HomePage(
          onStart: (_) {},
          courseSummary: const HomeCourseSummary(
            planName: '晨间进阶计划',
            dayTitle: '提升连续能力',
            nextDay: 4,
            totalDays: 14,
            completedDays: 3,
          ),
          onOpenTraining: () => openedTraining = true,
        ),
      ),
    );

    expect(find.text('晨间进阶计划'), findsOneWidget);
    expect(find.text('第 4/14 天 · 提升连续能力'), findsOneWidget);
    final planCard = find.byKey(const Key('home-training-plan-card'));
    await tester.ensureVisible(planCard);
    await tester.tap(planCard);
    expect(openedTraining, isTrue);
  });

  testWidgets('home plan exposes rest and repetition settings', (tester) async {
    JumpSessionPlan? startedPlan;

    await tester.pumpWidget(
      MaterialApp(home: HomePage(onStart: (plan) => startedPlan = plan)),
    );

    expect(
      find.byKey(const Key('training-rest-repeat-button')),
      findsOneWidget,
    );

    await tester.ensureVisible(
      find.byKey(const Key('training-rest-repeat-button')),
    );
    await tester.tap(find.byKey(const Key('training-rest-repeat-button')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('training-settings-sheet')), findsOneWidget);
    expect(find.byKey(const Key('training-rest-picker')), findsOneWidget);
    expect(find.byKey(const Key('training-repeat-picker')), findsOneWidget);

    await tester.drag(
      find.byKey(const Key('training-rest-picker')),
      const Offset(0, -120),
    );
    await tester.drag(
      find.byKey(const Key('training-repeat-picker')),
      const Offset(0, -80),
    );
    await tester.tap(find.byKey(const Key('training-settings-confirm')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('home-start-button')));
    await tester.tap(find.byKey(const Key('home-start-button')));

    expect(startedPlan?.restDuration, const Duration(seconds: 30));
    expect(startedPlan?.repeatCount, 3);
  });

  testWidgets('cancelling rest and repetition settings keeps defaults', (
    tester,
  ) async {
    JumpSessionPlan? startedPlan;

    await tester.pumpWidget(
      MaterialApp(home: HomePage(onStart: (plan) => startedPlan = plan)),
    );

    await tester.ensureVisible(
      find.byKey(const Key('training-rest-repeat-button')),
    );
    await tester.tap(find.byKey(const Key('training-rest-repeat-button')));
    await tester.pumpAndSettle();
    await tester.drag(
      find.byKey(const Key('training-rest-picker')),
      const Offset(0, -120),
    );
    await tester.tap(find.byKey(const Key('training-settings-cancel')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('home-start-button')));
    await tester.tap(find.byKey(const Key('home-start-button')));

    expect(startedPlan?.restDuration, Duration.zero);
    expect(startedPlan?.repeatCount, 1);
  });

  testWidgets('rest and repetition control is a separate visible button row', (
    tester,
  ) async {
    await tester.pumpWidget(MaterialApp(home: HomePage(onStart: (_) {})));

    final hintRect = tester.getRect(find.text('完成目标时长后结束'));
    final buttonRect = tester.getRect(
      find.byKey(const Key('training-rest-repeat-button')),
    );

    expect(buttonRect.top, greaterThanOrEqualTo(hintRect.bottom));
    expect(find.byIcon(Icons.tune_rounded), findsOneWidget);

    final settingsButton = tester.widget<OutlinedButton>(
      find.byKey(const Key('training-rest-repeat-button')),
    );
    expect(settingsButton.style?.shape?.resolve({}), isA<StadiumBorder>());
  });

  testWidgets('mode selector keeps its layout size when selection changes', (
    tester,
  ) async {
    await tester.pumpWidget(MaterialApp(home: HomePage(onStart: (_) {})));

    final before = tester.getRect(find.byKey(const Key('training-mode-row')));

    await tester.tap(find.byKey(const Key('training-mode-targetPace')));
    await tester.pumpAndSettle();

    final after = tester.getRect(find.byKey(const Key('training-mode-row')));

    expect(after.size, equals(before.size));
    expect(after.top, equals(before.top));
    expect(after.left, equals(before.left));
  });

  testWidgets('target value keeps its position and typography across modes', (
    tester,
  ) async {
    await tester.pumpWidget(MaterialApp(home: HomePage(onStart: (_) {})));

    final timedRect = tester.getRect(find.text('1:00'));

    await tester.tap(find.byKey(const Key('training-mode-targetPace')));
    await tester.pumpAndSettle();

    final paceText = tester.widget<Text>(find.text('120 次/分'));
    final paceRect = tester.getRect(find.text('120 次/分'));

    expect(paceText.style?.fontSize, 54);
    expect(paceRect.center.dy, closeTo(timedRect.center.dy, 1));
  });

  testWidgets('target pace selection is limited to recorded 60 to 180 cues', (
    tester,
  ) async {
    JumpSessionPlan? startedPlan;
    await tester.pumpWidget(
      MaterialApp(home: HomePage(onStart: (plan) => startedPlan = plan)),
    );

    await tester.tap(find.byKey(const Key('training-mode-targetPace')));
    await tester.pump();
    for (var index = 0; index < 10; index++) {
      await tester.tap(find.byKey(const Key('training-adjust-increase')));
      await tester.pump();
    }

    expect(find.text('180 次/分'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('home-start-button')));
    await tester.tap(find.byKey(const Key('home-start-button')));
    expect(startedPlan?.targetBpm, 180);
  });

  testWidgets('home start button keeps a tighter vertical footprint', (
    tester,
  ) async {
    await tester.pumpWidget(MaterialApp(home: HomePage(onStart: (_) {})));

    expect(
      tester.getSize(find.byKey(const Key('home-start-button'))).height,
      lessThanOrEqualTo(120),
    );
  });

  testWidgets('home bottom navigation fills the iPhone bottom inset', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(bottom: 34);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPadding);

    await tester.pumpWidget(const MyApp());

    final navRect = tester.getRect(find.byType(RhythmBottomNav));

    expect(navRect.bottom, 844);
    expect(navRect.height, 64 + 4);
  });

  testWidgets('main header uses compact iPhone top spacing', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(top: 59, bottom: 34);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPadding);

    await tester.pumpWidget(const MyApp());

    final headerRect = tester.getRect(find.byType(AppHeader));
    expect(headerRect.top, 0);
    expect(headerRect.height, 56 + 51);
  });

  testWidgets('recording screen hides the dashboard before recording starts', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'user_weight_kg': 60.0,
      'recording_stability_notice_disabled': true,
    });
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(bottom: 34);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPadding);

    await tester.pumpWidget(const MyApp());

    await tester.ensureVisible(find.byKey(const Key('home-start-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('home-start-button')));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpAndSettle();
    if (find.byType(TextField).evaluate().isNotEmpty) {
      await tester.enterText(find.byType(TextField), '60');
      await tester.tap(find.text('保存并继续'));
    }
    await tester.pumpAndSettle();

    expect(find.text('正在跳绳'), findsOneWidget);
    expect(find.byType(RecordingDashboard), findsNothing);
    final previewRect = tester.getRect(
      find.byKey(const Key('recording-preview-surface')),
    );
    final reticleRect = tester.getRect(find.byType(Reticle));
    expect(reticleRect.center.dy, closeTo(previewRect.center.dy, 1));
    expect(
      tester.getSize(find.byType(Reticle)).width,
      lessThan(tester.getSize(find.byType(Reticle)).height),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('recording page starts countdown after full body is detected', (
    tester,
  ) async {
    final session = FakeRecordingSession();

    await tester.pumpWidget(
      MaterialApp(home: RecordingPage(recordingSession: session)),
    );
    await tester.pump();

    expect(session.initialized, isTrue);
    expect(session.countingEnabled, isFalse);
    expect(session.recordingStarted, isFalse);

    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('3'), findsOneWidget);
    expect(find.text('准备中'), findsOneWidget);
    expect(find.byType(Reticle), findsNothing);

    await tester.pump(const Duration(seconds: 1));
    expect(find.text('2'), findsOneWidget);
    expect(session.countingEnabled, isFalse);

    await tester.pump(const Duration(seconds: 1));
    expect(find.text('1'), findsOneWidget);
    expect(session.countingEnabled, isFalse);

    await tester.pump(const Duration(seconds: 1));
    await tester.pump();

    expect(session.countingEnabled, isTrue);
    expect(session.recordingStarted, isTrue);
    expect(find.text('3'), findsNothing);
    expect(find.text('2'), findsNothing);
    expect(find.text('1'), findsNothing);
    expect(find.text('录制中'), findsOneWidget);
  });

  testWidgets('action announcement presents the next target like countdown', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: ActionAnnouncementOverlay(
            stageLabel: '下一个动作',
            actionTitle: '开合跳',
            targetLabel: '20 次',
          ),
        ),
      ),
    );

    expect(
      find.byKey(const Key('action-announcement-overlay')),
      findsOneWidget,
    );
    expect(find.text('下一个动作'), findsOneWidget);
    expect(find.text('开合跳'), findsOneWidget);
    expect(find.text('20 次'), findsOneWidget);

    final actionText = tester.widget<Text>(find.text('开合跳'));
    expect(actionText.style?.fontSize, 56);
  });

  testWidgets('countdown continues when full-body detection briefly drops', (
    tester,
  ) async {
    final session = FakeRecordingSession();

    await tester.pumpWidget(
      MaterialApp(home: RecordingPage(recordingSession: session)),
    );
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('3'), findsOneWidget);

    session.value = session.value.copyWith(
      jumpState: session.value.jumpState.copyWith(isFullBodyVisible: false),
    );
    await tester.pump(const Duration(seconds: 3));
    await tester.pump();

    expect(session.recordingStarted, isTrue);
    expect(find.text('录制中'), findsOneWidget);
  });

  testWidgets('recording page shows the initial body prompt', (tester) async {
    final session = FakeRecordingSession(fullBodyVisibleOnInitialize: false);

    await tester.pumpWidget(
      MaterialApp(home: RecordingPage(recordingSession: session)),
    );
    await tester.pump();

    expect(session.initialized, isTrue);
    expect(session.countingEnabled, isFalse);
    expect(find.text('请将全身入镜'), findsOneWidget);
    expect(find.text('3'), findsNothing);
  });

  testWidgets('recording page shows live jump counts from recording session', (
    tester,
  ) async {
    final session = FakeRecordingSession();

    await tester.pumpWidget(
      MaterialApp(home: RecordingPage(recordingSession: session)),
    );
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(seconds: 4));
    await tester.pump();

    expect(session.initialized, isTrue);
    expect(find.textContaining('18'), findsOneWidget);
    expect(find.textContaining('136'), findsOneWidget);
    expect(find.text('姿态稳定'), findsNothing);

    final holdGesture = await tester.startGesture(
      tester.getCenter(find.byIcon(Icons.stop_rounded)),
    );
    await tester.pump(const Duration(milliseconds: 1300));
    await tester.pump();
    await holdGesture.up();
    await tester.pumpAndSettle();

    expect(session.stopped, isTrue);
    expect(find.text('结算'), findsOneWidget);
    expect(find.text('本次跳绳已结束'), findsOneWidget);
    expect(find.text('返回'), findsNothing);
  });

  testWidgets('camera shake state changes do not cancel hold-to-stop', (
    tester,
  ) async {
    final session = FakeRecordingSession();

    await tester.pumpWidget(
      MaterialApp(home: RecordingPage(recordingSession: session)),
    );
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(seconds: 4));

    final holdGesture = await tester.startGesture(
      tester.getCenter(find.byIcon(Icons.stop_rounded)),
    );
    await tester.pump(const Duration(milliseconds: 500));

    session.value = session.value.copyWith(
      jumpState: session.value.jumpState.copyWith(
        isCameraMotionGuarded: true,
        isCameraShaking: true,
      ),
    );
    await tester.pump(const Duration(milliseconds: 800));
    expect(find.text('抖动幅度过大，请保持设备稳定'), findsOneWidget);
    expect(find.text('稳定后将自动继续计数'), findsOneWidget);
    await holdGesture.up();
    await tester.pumpAndSettle();

    expect(session.stopped, isTrue);
    expect(find.text('结算'), findsOneWidget);
  });

  testWidgets('pointer cancellation during camera shake keeps stop hold', (
    tester,
  ) async {
    final session = FakeRecordingSession();
    final voiceAssets = <String>[];

    await tester.pumpWidget(
      MaterialApp(
        home: RecordingPage(
          recordingSession: session,
          onCriticalVoiceAssetRequested: voiceAssets.add,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(seconds: 4));

    final holdGesture = await tester.startGesture(
      tester.getCenter(find.byIcon(Icons.stop_rounded)),
    );
    await tester.pump(const Duration(milliseconds: 500));
    session.value = session.value.copyWith(
      jumpState: session.value.jumpState.copyWith(
        isCameraMotionGuarded: true,
        isCameraShaking: true,
      ),
    );
    await tester.pump();
    await holdGesture.cancel();
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pumpAndSettle();

    expect(session.stopped, isTrue);
    expect(find.text('结算'), findsOneWidget);
    expect(voiceAssets, isNot(contains(TrainingAudioAssets.keepStable)));
  });

  testWidgets('motion guard pauses counting and announces stability', (
    tester,
  ) async {
    final session = FakeRecordingSession();
    final voices = <String>[];

    await tester.pumpWidget(
      MaterialApp(
        home: RecordingPage(
          recordingSession: session,
          onCriticalVoiceAssetRequested: voices.add,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(seconds: 4));

    session.value = session.value.copyWith(
      jumpState: session.value.jumpState.copyWith(
        isCameraMotionGuarded: true,
        isCameraShaking: false,
      ),
    );
    await tester.pump();

    expect(find.text('抖动幅度过大，请保持设备稳定'), findsOneWidget);
    expect(find.text('稳定后将自动继续计数'), findsOneWidget);
    expect(voices, contains(TrainingAudioAssets.keepStable));
  });

  testWidgets('timed plan stops after its target once counting begins', (
    tester,
  ) async {
    final session = FakeRecordingSession();

    await tester.pumpWidget(
      MaterialApp(
        home: RecordingPage(
          recordingSession: session,
          plan: const JumpSessionPlan(
            mode: JumpTrainingMode.timed,
            targetDuration: Duration(seconds: 20),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(seconds: 3));
    await tester.pump();

    session.value = session.value.copyWith(
      elapsed: const Duration(seconds: 32),
    );
    await tester.pumpAndSettle();

    expect(session.stopped, isTrue);
    expect(find.text('结算'), findsOneWidget);
  });

  testWidgets('multi-group timed plan pauses counting during rest', (
    tester,
  ) async {
    final session = FakeRecordingSession();

    await tester.pumpWidget(
      MaterialApp(
        home: RecordingPage(
          recordingSession: session,
          plan: const JumpSessionPlan(
            mode: JumpTrainingMode.timed,
            targetDuration: Duration(seconds: 20),
            restDuration: Duration(seconds: 1),
            repeatCount: 2,
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(seconds: 3));
    await tester.pump();

    expect(find.text('第 1 / 2 组'), findsOneWidget);
    expect(session.countingEnabled, isTrue);

    session.value = session.value.copyWith(
      elapsed: const Duration(seconds: 32),
    );
    await tester.pump();
    await tester.pump();

    expect(find.text('休息中'), findsOneWidget);
    expect(session.countingEnabled, isFalse);

    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 3));
    await tester.pump();

    expect(find.text('第 2 / 2 组'), findsOneWidget);
    expect(session.countingEnabled, isTrue);

    session.value = session.value.copyWith(
      elapsed: const Duration(seconds: 52),
    );
    await tester.pumpAndSettle();

    expect(session.stopped, isTrue);
    expect(find.text('结算'), findsOneWidget);
  });

  testWidgets('an interrupted second group only records one completed group', (
    tester,
  ) async {
    final session = FakeRecordingSession();
    TrainingRecord? savedRecord;

    await tester.pumpWidget(
      MaterialApp(
        home: RecordingPage(
          recordingSession: session,
          plan: const JumpSessionPlan(
            mode: JumpTrainingMode.targetCount,
            repeatCount: 2,
            courseBlocks: [
              WorkoutBlock(
                title: '跳绳',
                type: WorkoutBlockType.jumpCount,
                value: 20,
              ),
              WorkoutBlock(
                title: '开合跳',
                type: WorkoutBlockType.jumpCount,
                value: 10,
              ),
            ],
          ),
          onSessionCompleted: (record) async {
            savedRecord = record;
            return true;
          },
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(seconds: 3));
    await tester.pump();

    session.value = session.value.copyWith(
      jumpState: session.value.jumpState.copyWith(totalJumps: 38),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 3));
    await tester.pump();

    session.value = session.value.copyWith(
      jumpState: session.value.jumpState.copyWith(totalJumps: 48),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 3));
    await tester.pump();

    expect(find.text('第 2 / 2 组'), findsOneWidget);
    session.value = session.value.copyWith(
      jumpState: session.value.jumpState.copyWith(totalJumps: 53),
    );
    await tester.pump();

    final holdGesture = await tester.startGesture(
      tester.getCenter(find.byIcon(Icons.stop_rounded)),
    );
    await tester.pump(const Duration(milliseconds: 1300));
    await holdGesture.up();
    await tester.pumpAndSettle();

    expect(savedRecord?.groups, 1);
    expect(find.text('1/2'), findsOneWidget);
    expect(find.text('结算'), findsOneWidget);
  });

  testWidgets('count plan stops after its jump target once counting begins', (
    tester,
  ) async {
    final session = FakeRecordingSession();

    await tester.pumpWidget(
      MaterialApp(
        home: RecordingPage(
          recordingSession: session,
          plan: const JumpSessionPlan(
            mode: JumpTrainingMode.targetCount,
            targetJumps: 20,
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(seconds: 3));
    await tester.pump();

    session.value = session.value.copyWith(
      jumpState: session.value.jumpState.copyWith(totalJumps: 38),
    );
    await tester.pumpAndSettle();

    expect(session.stopped, isTrue);
    expect(find.text('结算'), findsOneWidget);
  });

  testWidgets('course recording advances through each workout action', (
    tester,
  ) async {
    final session = FakeRecordingSession();
    TrainingRecord? savedRecord;

    await tester.pumpWidget(
      MaterialApp(
        home: RecordingPage(
          recordingSession: session,
          plan: const JumpSessionPlan(
            mode: JumpTrainingMode.targetCount,
            repeatCount: 1,
            courseId: ThirtyDayCourse.id,
            courseDay: 1,
            courseBlocks: [
              WorkoutBlock(
                title: '跳绳',
                type: WorkoutBlockType.jumpCount,
                value: 20,
              ),
              WorkoutBlock(
                title: '原地跑',
                type: WorkoutBlockType.timedExercise,
                value: 30,
              ),
            ],
          ),
          onSessionCompleted: (record) async {
            savedRecord = record;
            return true;
          },
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(seconds: 3));
    await tester.pump();

    expect(find.textContaining('跳绳 · 20 次'), findsOneWidget);
    expect(find.textContaining('动作 1/2'), findsOneWidget);

    session.value = session.value.copyWith(
      jumpState: session.value.jumpState.copyWith(totalJumps: 38),
    );
    await tester.pump();
    await tester.pump();

    expect(session.countingEnabled, isFalse);

    await tester.pump(const Duration(seconds: 3));
    await tester.pump();

    expect(find.textContaining('原地跑 · 30秒'), findsOneWidget);
    expect(find.textContaining('动作 2/2'), findsOneWidget);
    expect(session.stopped, isFalse);

    session.value = session.value.copyWith(
      elapsed: const Duration(seconds: 42),
    );
    await tester.pump();
    await tester.pumpAndSettle();

    expect(session.stopped, isTrue);
    expect(find.text('结算'), findsOneWidget);
    expect(savedRecord?.courseId, ThirtyDayCourse.id);
    expect(savedRecord?.courseDay, 1);
  });

  testWidgets('recording announces targets, last ten, and the next action', (
    tester,
  ) async {
    final session = FakeRecordingSession();
    final voices = <String>[];

    await tester.pumpWidget(
      MaterialApp(
        home: RecordingPage(
          recordingSession: session,
          plan: const JumpSessionPlan(
            mode: JumpTrainingMode.targetCount,
            courseBlocks: [
              WorkoutBlock(
                title: '跳绳',
                type: WorkoutBlockType.jumpCount,
                value: 20,
              ),
              WorkoutBlock(
                title: '原地跑',
                type: WorkoutBlockType.timedExercise,
                value: 30,
              ),
            ],
          ),
          onCriticalVoiceAssetRequested: voices.add,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(seconds: 3));
    await tester.pump();

    expect(
      voices,
      containsAllInOrder([
        TrainingAudioAssets.start,
        TrainingAudioAssets.skip,
        TrainingAudioAssets.numberAudioByValue[20],
        TrainingAudioAssets.countUnit,
        TrainingAudioAssets.countdownThree,
        TrainingAudioAssets.countdownTwo,
        TrainingAudioAssets.countdownOne,
        TrainingAudioAssets.start,
      ]),
    );

    session.value = session.value.copyWith(
      jumpState: session.value.jumpState.copyWith(totalJumps: 28),
    );
    await tester.pump();
    expect(voices, contains(TrainingAudioAssets.lastTenTimes));

    session.value = session.value.copyWith(
      jumpState: session.value.jumpState.copyWith(totalJumps: 38),
    );
    await tester.pump();
    await tester.pump();

    expect(session.countingEnabled, isFalse);
    expect(find.byType(Reticle), findsNothing);
    expect(find.byType(BodyDetectionHint), findsNothing);
    expect(
      voices,
      containsAllInOrder([
        TrainingAudioAssets.actionCompleted,
        TrainingAudioAssets.nextAction,
        TrainingAudioAssets.running,
        TrainingAudioAssets.numberAudioByValue[30],
        TrainingAudioAssets.secondUnit,
        TrainingAudioAssets.countdownThree,
      ]),
    );

    await tester.pump(const Duration(seconds: 3));
    await tester.pump();
    expect(session.countingEnabled, isTrue);

    session.value = session.value.copyWith(
      elapsed: const Duration(seconds: 32),
    );
    await tester.pump();
    expect(voices, contains(TrainingAudioAssets.lastTenSeconds));

    session.value = session.value.copyWith(
      elapsed: const Duration(seconds: 42),
    );
    await tester.pump();
    await tester.pumpAndSettle();
    expect(
      voices,
      containsAllInOrder([
        TrainingAudioAssets.actionCompleted,
        TrainingAudioAssets.sessionCompleted,
      ]),
    );
  });

  testWidgets('one minute challenge uses its dedicated opening voice', (
    tester,
  ) async {
    final session = FakeRecordingSession();
    final voices = <String>[];

    await tester.pumpWidget(
      MaterialApp(
        home: RecordingPage(
          recordingSession: session,
          plan: const JumpSessionPlan(
            mode: JumpTrainingMode.timed,
            targetDuration: Duration(minutes: 1),
            isOneMinuteChallenge: true,
          ),
          onCriticalVoiceAssetRequested: voices.add,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(seconds: 3));
    await tester.pump();

    expect(
      voices,
      containsAllInOrder([
        TrainingAudioAssets.oneMinuteChallenge,
        TrainingAudioAssets.countdownThree,
        TrainingAudioAssets.countdownTwo,
        TrainingAudioAssets.countdownOne,
        TrainingAudioAssets.start,
      ]),
    );
    expect(voices, isNot(contains(TrainingAudioAssets.skip)));
    expect(voices, isNot(contains(TrainingAudioAssets.numberAudioByValue[60])));
    expect(voices, isNot(contains(TrainingAudioAssets.secondUnit)));
  });

  testWidgets('target pace announcement uses number and per-minute audio', (
    tester,
  ) async {
    final session = FakeRecordingSession();
    final voices = <String>[];

    await tester.pumpWidget(
      MaterialApp(
        home: RecordingPage(
          recordingSession: session,
          plan: const JumpSessionPlan(
            mode: JumpTrainingMode.targetPace,
            targetDuration: Duration(seconds: 60),
            targetBpm: 150,
          ),
          onCriticalVoiceAssetRequested: voices.add,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();

    expect(
      voices,
      containsAllInOrder([
        TrainingAudioAssets.start,
        TrainingAudioAssets.skip,
        TrainingAudioAssets.numberAudioByValue[150],
        TrainingAudioAssets.countUnit,
        TrainingAudioAssets.perMinuteUnit,
        TrainingAudioAssets.countdownThree,
      ]),
    );
    await tester.pump(const Duration(seconds: 3));
    await tester.pump();
  });

  testWidgets('rest completion is announced before the next group', (
    tester,
  ) async {
    final session = FakeRecordingSession();
    final voices = <String>[];

    await tester.pumpWidget(
      MaterialApp(
        home: RecordingPage(
          recordingSession: session,
          plan: const JumpSessionPlan(
            mode: JumpTrainingMode.targetCount,
            targetJumps: 20,
            restDuration: Duration(seconds: 10),
            repeatCount: 2,
          ),
          onCriticalVoiceAssetRequested: voices.add,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(seconds: 3));
    await tester.pump();

    session.value = session.value.copyWith(
      jumpState: session.value.jumpState.copyWith(totalJumps: 38),
    );
    await tester.pump();
    await tester.pump();
    expect(session.countingEnabled, isFalse);
    expect(
      voices,
      containsAllInOrder([
        TrainingAudioAssets.actionCompleted,
        TrainingAudioAssets.rest,
        TrainingAudioAssets.numberAudioByValue[10],
        TrainingAudioAssets.secondUnit,
      ]),
    );

    await tester.pump(const Duration(seconds: 10));
    await tester.pump();
    expect(
      voices,
      containsAllInOrder([
        TrainingAudioAssets.breakOver,
        TrainingAudioAssets.nextGroup,
        TrainingAudioAssets.skip,
        TrainingAudioAssets.numberAudioByValue[20],
        TrainingAudioAssets.countUnit,
        TrainingAudioAssets.countdownThree,
      ]),
    );
    expect(session.countingEnabled, isFalse);

    await tester.pump(const Duration(seconds: 3));
    await tester.pump();
    expect(session.countingEnabled, isTrue);
  });

  testWidgets('rest can be skipped and only advances to the next group once', (
    tester,
  ) async {
    final session = FakeRecordingSession();
    final voices = <String>[];

    await tester.pumpWidget(
      MaterialApp(
        home: RecordingPage(
          recordingSession: session,
          plan: const JumpSessionPlan(
            mode: JumpTrainingMode.targetCount,
            targetJumps: 20,
            restDuration: Duration(seconds: 60),
            repeatCount: 2,
          ),
          onCriticalVoiceAssetRequested: voices.add,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(seconds: 3));
    await tester.pump();

    session.value = session.value.copyWith(
      jumpState: session.value.jumpState.copyWith(totalJumps: 38),
    );
    await tester.pump();
    await tester.pump();

    expect(find.text('休息中'), findsOneWidget);
    expect(find.byKey(const Key('skip-rest-button')), findsOneWidget);

    await tester.tap(find.byKey(const Key('skip-rest-button')));
    await tester.tap(find.byKey(const Key('skip-rest-button')));
    await tester.pump();
    await tester.pump(const Duration(seconds: 3));
    await tester.pump();

    expect(find.text('休息中'), findsNothing);
    expect(find.text('第 2 / 2 组'), findsOneWidget);
    expect(session.countingEnabled, isTrue);
    expect(
      voices.where((asset) => asset == TrainingAudioAssets.breakOver),
      hasLength(1),
    );
    expect(
      voices.where((asset) => asset == TrainingAudioAssets.nextGroup),
      hasLength(1),
    );
  });

  testWidgets('free plan does not automatically stop recording', (
    tester,
  ) async {
    final session = FakeRecordingSession();

    await tester.pumpWidget(
      MaterialApp(
        home: RecordingPage(
          recordingSession: session,
          plan: const JumpSessionPlan(mode: JumpTrainingMode.free),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(seconds: 3));
    await tester.pump();

    session.value = session.value.copyWith(
      elapsed: const Duration(minutes: 30),
      jumpState: session.value.jumpState.copyWith(totalJumps: 999),
    );
    await tester.pump();

    expect(session.stopped, isFalse);
    expect(find.text('正在跳绳'), findsOneWidget);
  });

  testWidgets('daily goal cue plays once and free counting continues', (
    tester,
  ) async {
    final session = FakeRecordingSession();
    final voices = <String>[];

    await tester.pumpWidget(
      MaterialApp(
        home: RecordingPage(
          recordingSession: session,
          plan: const JumpSessionPlan(
            mode: JumpTrainingMode.free,
            dailyGoalJumps: 100,
            todayJumpsBeforeSession: 90,
          ),
          onCriticalVoiceAssetRequested: voices.add,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(seconds: 3));
    await tester.pump();

    session.value = session.value.copyWith(
      jumpState: session.value.jumpState.copyWith(totalJumps: 28),
    );
    await tester.pump();
    session.value = session.value.copyWith(
      jumpState: session.value.jumpState.copyWith(totalJumps: 29),
    );
    await tester.pump();

    expect(
      voices.where((asset) => asset == TrainingAudioAssets.todayGoalCompleted),
      hasLength(1),
    );
    expect(find.text('今日目标已完成'), findsOneWidget);
    expect(session.countingEnabled, isTrue);
    expect(session.stopped, isFalse);

    await tester.pump(const Duration(seconds: 3));
    expect(find.text('今日目标已完成'), findsNothing);
    expect(session.countingEnabled, isTrue);
  });

  testWidgets('recording preview fills the screen and exposes camera flip', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(bottom: 34);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPadding);
    final session = FakeRecordingSession();

    await tester.pumpWidget(
      MaterialApp(home: RecordingPage(recordingSession: session)),
    );
    await tester.pump(const Duration(seconds: 4));
    await tester.pump();

    final previewRect = tester.getRect(
      find.byKey(const Key('recording-preview-surface')),
    );
    final dashboardRect = tester.getRect(find.byType(RecordingDashboard));

    expect(previewRect.height, greaterThan(720));
    expect(previewRect.bottom, equals(844));
    expect(dashboardRect.top, greaterThan(620));
    expect(dashboardRect.bottom, equals(818));
    expect(
      tester.getRect(find.text('长按结束')).bottom,
      lessThanOrEqualTo(844 - 34),
    );
    expect(find.byIcon(Icons.flash_off_rounded), findsNothing);

    await tester.tap(find.byKey(const Key('camera-switch-button')));
    await tester.pump();

    expect(session.switchedCamera, isTrue);
  });

  testWidgets('camera flip ignores repeated taps while switching', (
    tester,
  ) async {
    final session = DelayedSwitchRecordingSession();

    await tester.pumpWidget(
      MaterialApp(home: RecordingPage(recordingSession: session)),
    );
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(seconds: 3));
    await tester.pump();

    await tester.tap(find.byKey(const Key('camera-switch-button')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('camera-switch-button')));
    await tester.pump();

    expect(session.switchCalls, 1);

    session.switchCompleter.complete();
    await tester.pump();
  });

  testWidgets('pose outline toggle hides and restores only the overlay', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final session = FakeRecordingSession();
    await tester.pumpWidget(
      MaterialApp(home: RecordingPage(recordingSession: session)),
    );
    await tester.pump(const Duration(seconds: 4));
    await tester.pump();

    final camera = find.byKey(const Key('camera-switch-button'));
    final toggle = find.byKey(const Key('pose-overlay-toggle'));
    expect(find.byKey(const Key('pose-overlay-paint')), findsOneWidget);
    expect(find.byTooltip('隐藏人体描线'), findsOneWidget);
    expect(find.byIcon(Icons.accessibility_new_rounded), findsOneWidget);
    expect(tester.getSize(toggle), tester.getSize(camera));
    expect(
      tester.getRect(toggle).left,
      greaterThan(tester.getRect(camera).right),
    );
    expect(find.textContaining('18'), findsOneWidget);

    await tester.tap(toggle);
    await tester.pump();
    expect(find.byKey(const Key('pose-overlay-paint')), findsNothing);
    expect(find.byTooltip('显示人体描线'), findsOneWidget);
    expect(find.byIcon(Icons.accessibility_new_rounded), findsOneWidget);
    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getBool('recording_show_pose_overlay'), isFalse);
    expect(session.value.jumpState.totalJumps, 18);
    expect(session.countingEnabled, isTrue);

    await tester.tap(camera);
    await tester.pump();
    expect(session.switchedCamera, isTrue);
    expect(find.byKey(const Key('pose-overlay-paint')), findsNothing);

    await tester.tap(toggle);
    await tester.pump();
    expect(find.byKey(const Key('pose-overlay-paint')), findsOneWidget);
    expect(find.byTooltip('隐藏人体描线'), findsOneWidget);
    expect(session.value.jumpState.totalJumps, 18);
  });

  testWidgets('recording back shows confirmation dialog', (tester) async {
    final session = FakeRecordingSession();

    await tester.pumpWidget(
      MaterialApp(home: RecordingPage(recordingSession: session)),
    );
    await tester.pump(const Duration(seconds: 3));
    await tester.pump();

    await tester.tap(find.byIcon(Icons.chevron_left_rounded));
    await tester.pumpAndSettle();

    expect(find.text('退出跳绳'), findsOneWidget);
    expect(find.text('确定要退出当前录制吗？'), findsOneWidget);

    await tester.tapAt(const Offset(8, 8));
    await tester.pumpAndSettle();
    expect(find.text('退出跳绳'), findsOneWidget);

    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();

    expect(find.text('退出跳绳'), findsNothing);
    expect(find.text('正在跳绳'), findsOneWidget);
  });

  testWidgets('recording exit confirmation pops the recording page', (
    tester,
  ) async {
    final session = FakeRecordingSession();

    await tester.pumpWidget(
      MaterialApp(home: RecordingPage(recordingSession: session)),
    );
    await tester.pump(const Duration(seconds: 3));
    await tester.pump();

    await tester.tap(find.byIcon(Icons.chevron_left_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text('退出'));
    await tester.pumpAndSettle();

    expect(session.stopped, isTrue);
    expect(find.text('正在跳绳'), findsNothing);
    expect(find.text('退出跳绳'), findsNothing);
  });

  testWidgets('recording exit leaves while session cleanup is pending', (
    tester,
  ) async {
    final session = FakeRecordingSession()..stopCompleter = Completer<void>();

    await tester.pumpWidget(
      MaterialApp(home: RecordingPage(recordingSession: session)),
    );
    await tester.pump(const Duration(seconds: 3));
    await tester.pump();

    await tester.tap(find.byIcon(Icons.chevron_left_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text('退出'));
    await tester.pumpAndSettle();

    expect(session.stopped, isTrue);
    expect(find.text('退出跳绳'), findsNothing);
    expect(find.text('正在跳绳'), findsNothing);

    session.stopCompleter!.complete();
    await tester.pump();
  });

  testWidgets('recording exit leaves page when camera cleanup fails', (
    tester,
  ) async {
    final session = FakeRecordingSession()..stopError = StateError('camera');

    await tester.pumpWidget(
      MaterialApp(home: RecordingPage(recordingSession: session)),
    );
    await tester.pump(const Duration(seconds: 3));
    await tester.pump();

    await tester.tap(find.byIcon(Icons.chevron_left_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text('退出'));
    await tester.pumpAndSettle();

    expect(session.stopped, isTrue);
    expect(find.text('正在跳绳'), findsNothing);
    expect(find.text('退出跳绳'), findsNothing);
  });

  testWidgets('completed course days show a completion label', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await CourseProgressStore().completeDay(1);
    await tester.pumpWidget(const MyApp());

    await tester.tap(find.text('训练'));
    await tester.pumpAndSettle();

    final completedTile = find.ancestor(
      of: find.text('第一天'),
      matching: find.byType(InkWell),
    );
    expect(completedTile, findsOneWidget);
    expect(
      find.descendant(of: completedTile, matching: find.text('已完成')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: completedTile, matching: find.byTooltip('编辑计划')),
      findsNothing,
    );
  });

  testWidgets(
    'non-members see a locked course gate instead of direct purchase',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(const MyApp());

      await tester.tap(find.text('训练'));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('course-membership-gate')), findsOneWidget);
      expect(find.byIcon(Icons.lock_rounded), findsOneWidget);
      expect(find.text('完整训练计划已锁定'), findsOneWidget);
      expect(find.text('查看会员方案'), findsOneWidget);
      expect(find.text('月订阅'), findsNothing);
      expect(find.text('年订阅'), findsNothing);
      expect(find.text('恢复购买'), findsNothing);
    },
  );

  testWidgets('members can switch to a custom duration plan', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final store = CourseProgressStore();
    await store.grantCourseAccess(ThirtyDayCourse.id);
    await store.completeDay(1);
    await tester.pumpWidget(const MyApp());

    await tester.tap(find.text('训练'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('course-plan-switch')));
    await tester.pumpAndSettle();

    expect(find.text('切换训练计划'), findsOneWidget);
    await tester.tap(find.byKey(const Key('custom-course-plan')));
    await tester.pumpAndSettle();

    expect(find.text('3 天'), findsOneWidget);
    expect(find.text('7 天'), findsOneWidget);
    expect(find.text('14 天'), findsOneWidget);
    expect(find.text('30 天'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('custom-plan-name')), '晨间燃脂计划');
    await tester.tap(find.byKey(const Key('custom-plan-14-days')));
    await tester.ensureVisible(find.byKey(const Key('save-course-plan')));
    await tester.tap(find.byKey(const Key('save-course-plan')));
    await tester.pumpAndSettle();

    expect(find.text('晨间燃脂计划'), findsOneWidget);
    expect(find.text('14 天进度'), findsOneWidget);
    expect(find.text('第 1/14 天'), findsOneWidget);
    final customFirstDayTile = find.ancestor(
      of: find.text('第一天'),
      matching: find.byType(InkWell),
    );
    expect(
      find.descendant(of: customFirstDayTile, matching: find.text('已完成')),
      findsNothing,
    );

    final plans = await store.loadCustomPlans();
    expect(plans, hasLength(1));
    expect(plans.single.name, '晨间燃脂计划');
    expect(plans.single.duration, 14);
    expect(await store.loadSelectedCourseId(), plans.single.id);
    expect(await store.loadCompletedDays(courseId: plans.single.id), isEmpty);

    await tester.tap(find.byKey(const Key('course-plan-switch')));
    await tester.pumpAndSettle();
    final savedPlan = find.byKey(Key('saved-course-plan-${plans.single.id}'));
    expect(savedPlan, findsOneWidget);
    expect(
      find.descendant(
        of: savedPlan,
        matching: find.byIcon(Icons.radio_button_checked_rounded),
      ),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('official-course-plan')));
    await tester.tap(find.byKey(const Key('save-course-plan')));
    await tester.pumpAndSettle();
    expect(find.text('第 2/30 天'), findsOneWidget);
    expect(await store.loadSelectedCourseId(), ThirtyDayCourse.id);

    await tester.tap(find.byKey(const Key('course-plan-switch')));
    await tester.pumpAndSettle();
    final officialPlan = find.byKey(const Key('official-course-plan'));
    expect(
      find.descendant(of: officialPlan, matching: find.byTooltip('删除计划')),
      findsNothing,
    );

    final deletePlan = find.byKey(Key('delete-course-plan-${plans.single.id}'));
    await tester.tap(deletePlan);
    await tester.pumpAndSettle();
    expect(find.text('删除自定义计划'), findsOneWidget);
    expect(find.textContaining('训练进度和每日设置也会被删除'), findsOneWidget);

    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(await store.loadCustomPlans(), hasLength(1));

    await tester.tap(deletePlan);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirm-delete-course-plan')));
    await tester.pumpAndSettle();
    expect(await store.loadCustomPlans(), isEmpty);
    expect(await store.loadSelectedCourseId(), ThirtyDayCourse.id);
  });

  testWidgets('custom plan actions can be added and removed', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final store = CourseProgressStore();
    const plan = CustomCoursePlan(
      id: 'custom_action_editor',
      name: '动作编辑计划',
      duration: 7,
    );
    await store.grantCourseAccess(ThirtyDayCourse.id);
    await store.saveCustomPlan(plan);
    await store.saveSelectedCourseId(plan.id);
    await tester.pumpWidget(const MyApp());

    await tester.tap(find.text('训练'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('course-edit-today')));
    await tester.pumpAndSettle();

    final countValueTexts = tester.widgetList<Text>(find.text('100次'));
    expect(countValueTexts, isNotEmpty);
    expect(
      countValueTexts.every(
        (text) => text.maxLines == 1 && text.softWrap == false,
      ),
      isTrue,
    );

    await tester.ensureVisible(
      find.byKey(const Key('course-editor-add-action')),
    );
    await tester.tap(find.byKey(const Key('course-editor-add-action')));
    await tester.pumpAndSettle();
    expect(find.text('选择要加入今日训练的动作。'), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('course-editor-add-原地跑')));
    await tester.tap(find.byKey(const Key('course-editor-add-原地跑')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('course-editor-delete-action-7')),
      findsOneWidget,
    );

    await tester.ensureVisible(find.byKey(const Key('course-editor-save')));
    await tester.tap(find.byKey(const Key('course-editor-save')));
    await tester.pumpAndSettle();
    var savedDay = (await store.loadCustomDays(courseId: plan.id))[1];
    expect(savedDay?.blocks, hasLength(8));
    expect(savedDay?.blocks.last.title, '原地跑');

    await tester.tap(find.byKey(const Key('course-edit-today')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const Key('course-editor-delete-action-7')),
    );
    await tester.tap(find.byKey(const Key('course-editor-delete-action-7')));
    await tester.ensureVisible(find.byKey(const Key('course-editor-save')));
    await tester.tap(find.byKey(const Key('course-editor-save')));
    await tester.pumpAndSettle();

    savedDay = (await store.loadCustomDays(courseId: plan.id))[1];
    expect(savedDay?.blocks, hasLength(7));
    await store.deleteCustomPlan(plan.id);
  });

  testWidgets('course previews only change after a manual swipe', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: CourseWorkoutPreviewPage(
          day: ThirtyDayCourse.days.first,
          onStart: () {},
        ),
      ),
    );
    await tester.pump();

    PageView pageView = tester.widget(
      find.byKey(const Key('course-preview-page-view')),
    );
    expect(pageView.controller?.page, 0);

    await tester.pump(const Duration(seconds: 6));
    pageView = tester.widget(find.byKey(const Key('course-preview-page-view')));
    expect(pageView.controller?.page, 0);

    await tester.drag(
      find.byKey(const Key('course-preview-page-view')),
      const Offset(-700, 0),
    );
    await tester.pump(const Duration(seconds: 1));

    pageView = tester.widget(find.byKey(const Key('course-preview-page-view')));
    expect(pageView.controller?.page, closeTo(1, 0.1));
    expect(find.text('左右滑动查看动作演示。'), findsOneWidget);
    expect(find.textContaining('静音'), findsNothing);
  });

  testWidgets('switches between statistics, training, and profile tabs', (
    tester,
  ) async {
    await tester.pumpWidget(const MyApp());

    await tester.tap(find.text('统计'));
    await tester.pumpAndSettle();
    expect(find.text('数据'), findsOneWidget);
    expect(find.text('本周总消耗'), findsOneWidget);
    expect(find.text('VIP 专属分析'), findsNothing);
    expect(find.text('跳绳频率'), findsOneWidget);

    await tester.tap(find.text('训练'));
    await tester.pumpAndSettle();
    expect(find.text('探索训练计划'), findsOneWidget);
    expect(find.text('30 天跳绳渐进计划'), findsOneWidget);
    expect(find.text('今日训练'), findsOneWidget);
    final todayTitle = tester.widget<Text>(
      find.byKey(const Key('course-today-title')),
    );
    expect(todayTitle.style?.fontWeight, FontWeight.w700);
    expect(todayTitle.style?.fontFamilyFallback, contains('PingFang SC'));
    final editButtonRect = tester.getRect(
      find.byKey(const Key('course-edit-today')),
    );
    final startButtonRect = tester.getRect(
      find.byKey(const Key('course-start-today')),
    );
    expect(startButtonRect.top, editButtonRect.top);
    expect(startButtonRect.height, editButtonRect.height);
    expect(startButtonRect.width, greaterThan(editButtonRect.width));
    expect(find.text('第一天'), findsOneWidget);
    expect(find.text('第二天'), findsOneWidget);

    await tester.tap(find.text('我的'));
    await tester.pumpAndSettle();
    expect(find.text('个人中心'), findsOneWidget);
    expect(find.text('会员订阅'), findsOneWidget);
    expect(find.text('账户与设置'), findsOneWidget);
  });

  testWidgets('profile hides PRO and removes unused settings for non-members', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: ProfilePage())),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('profile-pro-badge')), findsNothing);
    expect(find.text('Jumper'), findsOneWidget);
    expect(find.text('“每一次跳跃，都算数。”'), findsOneWidget);
    expect(find.text('运动目标'), findsOneWidget);
    expect(find.text('已连接设备'), findsNothing);
    expect(find.text('退出登录'), findsNothing);
    expect(find.text('个人信息'), findsOneWidget);
    expect(find.text('推送通知'), findsOneWidget);
  });

  testWidgets('profile shows PRO only when membership is active', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await CourseProgressStore().grantCourseAccess(ThirtyDayCourse.id);
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: ProfilePage())),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('profile-pro-badge')), findsOneWidget);
  });

  testWidgets('notification settings show iOS banner and persist switch', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: ProfilePage())),
    );
    await tester.pumpAndSettle();

    expect(find.text('已开启'), findsOneWidget);
    final notificationSettings = find.byKey(
      const Key('profile-notification-settings'),
    );
    await tester.ensureVisible(notificationSettings);
    await tester.tap(notificationSettings);
    await tester.pumpAndSettle();

    expect(find.byType(NotificationSettingsPage), findsOneWidget);
    expect(find.byKey(const Key('ios-notification-preview')), findsOneWidget);
    expect(find.text('今天也别忘了跳绳'), findsOneWidget);
    expect(find.text('每一次跳跃，都算数。完成今天的训练目标吧！'), findsOneWidget);

    await tester.tap(find.byKey(const Key('notification-enabled-switch')));
    await tester.pumpAndSettle();
    expect(await UserSettingsStore().loadNotificationsEnabled(), isFalse);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('已关闭'), findsOneWidget);
  });

  testWidgets('personal information page saves profile and body data', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    double? changedWeight;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ProfilePage(
            weightKg: 60,
            onWeightChanged: (value) => changedWeight = value,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final personalInfo = find.text('个人信息');
    await tester.ensureVisible(personalInfo);
    await tester.tap(personalInfo);
    await tester.pumpAndSettle();

    expect(find.byType(PersonalInfoPage), findsOneWidget);
    expect(find.text('姓名'), findsOneWidget);
    expect(find.text('签名'), findsOneWidget);
    expect(find.text('体重'), findsOneWidget);
    expect(find.text('身高'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('personal-info-name')),
      'Jump Master',
    );
    await tester.enterText(
      find.byKey(const Key('personal-info-signature')),
      '今天也要保持节奏。',
    );
    await tester.enterText(
      find.byKey(const Key('personal-info-weight')),
      '62.5',
    );
    await tester.enterText(
      find.byKey(const Key('personal-info-height')),
      '175',
    );
    final saveButton = find.byKey(const Key('personal-info-save'));
    await tester.ensureVisible(saveButton);
    await tester.tap(saveButton);
    await tester.pumpAndSettle();

    expect(find.text('Jump Master'), findsOneWidget);
    expect(find.text('“今天也要保持节奏。”'), findsOneWidget);
    expect(find.text('62.5 kg'), findsOneWidget);
    expect(changedWeight, 62.5);
    final store = UserSettingsStore();
    final savedProfile = await store.loadProfile();
    expect(savedProfile.name, 'Jump Master');
    expect(savedProfile.signature, '今天也要保持节奏。');
    expect(savedProfile.heightCm, 175);
    expect(await store.loadWeightKg(), 62.5);
  });

  testWidgets('personal information page can replace the avatar', (
    tester,
  ) async {
    final avatarBytes = base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
    );
    await tester.pumpWidget(
      MaterialApp(
        home: PersonalInfoPage(
          initialProfile: const UserProfileSettings(),
          initialWeightKg: 60,
          avatarPicker: () async => avatarBytes,
        ),
      ),
    );

    await tester.tap(find.byKey(const Key('personal-info-avatar-picker')));
    await tester.pumpAndSettle();

    final avatar = tester.widget<UserAvatar>(find.byType(UserAvatar));
    expect(avatar.imageBytes, avatarBytes);
    expect(find.text('移除头像'), findsOneWidget);
  });

  testWidgets('personal information allows height to stay unset', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: PersonalInfoPage(
          initialProfile: UserProfileSettings(),
          initialWeightKg: 60,
        ),
      ),
    );

    final heightField = tester.widget<TextFormField>(
      find.byKey(const Key('personal-info-height')),
    );
    expect(heightField.controller?.text, isEmpty);

    await tester.ensureVisible(find.byKey(const Key('personal-info-save')));
    await tester.tap(find.byKey(const Key('personal-info-save')));
    await tester.pumpAndSettle();

    expect(find.byType(PersonalInfoPage), findsNothing);
  });

  testWidgets('frequency card opens calendar details on a separate page', (
    tester,
  ) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day, 8, 30);
    final emptyDate = DateTime(
      now.year,
      now.month,
      now.day,
    ).subtract(const Duration(days: 1));
    final record = TrainingRecord(
      id: 'frequency-record',
      startedAt: today,
      jumps: 345,
      duration: const Duration(minutes: 3),
      bpm: 115,
      calories: 28,
      mode: 'targetCount',
      groups: 1,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(child: FrequencyCard(records: [record])),
        ),
      ),
    );

    expect(find.byKey(const Key('weekly-frequency-chart')), findsOneWidget);
    expect(find.text('详情'), findsOneWidget);
    expect(find.byKey(const Key('frequency-calendar')), findsNothing);

    await tester.tap(find.byKey(const Key('frequency-details-toggle')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('frequency-details-page')), findsOneWidget);
    expect(find.text('跳绳频率详情'), findsOneWidget);
    final detailsHeader = tester.widget<AppHeader>(
      find.byKey(const Key('frequency-details-header')),
    );
    expect(detailsHeader.includeTopInset, isTrue);
    expect(
      find.descendant(
        of: find.byKey(const Key('frequency-details-page')),
        matching: find.byType(SafeArea),
      ),
      findsNothing,
    );
    expect(find.byKey(const Key('frequency-calendar')), findsOneWidget);
    expect(find.byKey(const Key('frequency-day-details')), findsOneWidget);
    expect(find.text('345 次 · 1 组记录'), findsOneWidget);
    expect(find.text('定数跳绳'), findsOneWidget);

    final emptyDateFinder = find.byKey(
      Key(
        'frequency-calendar-${emptyDate.year}-${emptyDate.month}-${emptyDate.day}',
      ),
    );
    await tester.ensureVisible(emptyDateFinder);
    await tester.tap(emptyDateFinder);
    await tester.pumpAndSettle();
    expect(find.text('当天暂无训练记录'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.chevron_left_rounded).first);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('frequency-details-page')), findsNothing);
    expect(find.byKey(const Key('weekly-frequency-chart')), findsOneWidget);
  });

  testWidgets('all records button opens frequency details', (tester) async {
    final now = DateTime.now();
    final records = List<TrainingRecord>.generate(
      4,
      (index) => TrainingRecord(
        id: 'all-records-$index',
        startedAt: now.subtract(Duration(days: index)),
        jumps: 100 + index,
        duration: const Duration(minutes: 2),
        bpm: 120,
        calories: 20,
        mode: 'targetCount',
        groups: 1,
      ),
    );

    await tester.pumpWidget(MaterialApp(home: StatsPage(records: records)));
    final allRecordsButton = find.byKey(
      const Key('all-training-records-button'),
    );
    await tester.ensureVisible(allRecordsButton);
    await tester.tap(allRecordsButton);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('frequency-details-page')), findsOneWidget);
    expect(find.text('跳绳频率详情'), findsOneWidget);
  });
}
