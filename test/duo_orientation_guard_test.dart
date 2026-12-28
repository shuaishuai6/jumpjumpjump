import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jumping_rhythm/main.dart' show HomePage;
import 'package:jumping_rhythm/duo_orientation_guard.dart';
import 'package:jumping_rhythm/duo_navigation_rail.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    duoVerticalNavigationActive.value = false;
    duoClosedPostureActive.value = false;
    duoNavigationIndex.value = 0;
  });

  testWidgets(
    'keeps expanded landscape content visible with vertical navigation',
    (tester) async {
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      tester.view.physicalSize = const Size(900, 420);
      tester.view.devicePixelRatio = 1;
      tester.view.viewPadding = const FakeViewPadding(
        top: 24,
        bottom: 34,
        right: 100,
      );
      final hingeStatuses = StreamController<Object?>.broadcast();
      addTearDown(hingeStatuses.close);

      await tester.pumpWidget(
        MaterialApp(
          home: DuoOrientationGuard(
            hingeStatusStream: hingeStatuses.stream,
            child: const Scaffold(body: Text('app content')),
          ),
        ),
      );
      expect(find.text('app content'), findsOneWidget);

      hingeStatuses.add('fullyOpen');
      await tester.pump();
      expect(find.text('app content'), findsOneWidget);
      expect(duoVerticalNavigationActive.value, isTrue);
      expect(duoClosedPostureActive.value, isFalse);

      hingeStatuses.add('closed');
      await tester.pump();
      expect(find.text('app content'), findsOneWidget);
      expect(duoVerticalNavigationActive.value, isTrue);
      expect(duoClosedPostureActive.value, isTrue);
    },
  );

  testWidgets('keeps the original UI on portrait windows', (tester) async {
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      duoVerticalNavigationActive.value = false;
      duoClosedPostureActive.value = false;
    });
    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1;
    final hingeStatuses = StreamController<Object?>.broadcast();
    addTearDown(hingeStatuses.close);

    await tester.pumpWidget(
      MaterialApp(
        home: DuoOrientationGuard(
          hingeStatusStream: hingeStatuses.stream,
          child: const Scaffold(body: Text('app content')),
        ),
      ),
    );
    hingeStatuses.add('fullyOpen');
    await tester.pump();

    expect(find.text('app content'), findsOneWidget);
    expect(duoVerticalNavigationActive.value, isFalse);
  });

  testWidgets('vertical navigation selects the requested destination', (
    tester,
  ) async {
    var selectedIndex = -1;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.centerRight,
            child: DuoVerticalNavigationRail(
              currentIndex: 0,
              onSelected: (index) => selectedIndex = index,
            ),
          ),
        ),
      ),
    );

    final homeY = tester.getCenter(find.text('首页')).dy;
    final statisticsY = tester.getCenter(find.text('统计')).dy;
    final trainingY = tester.getCenter(find.text('训练')).dy;
    final profileY = tester.getCenter(find.text('我的')).dy;
    expect(statisticsY - homeY, greaterThan(100));
    expect(trainingY - statisticsY, greaterThan(100));
    expect(profileY - trainingY, greaterThan(100));

    await tester.tap(find.text('训练'));
    expect(selectedIndex, 2);
  });

  testWidgets('folded Duo shows the goal and full timer card on one screen', (
    tester,
  ) async {
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    tester.view.physicalSize = const Size(420, 820);
    tester.view.devicePixelRatio = 1;
    duoVerticalNavigationActive.value = true;
    duoClosedPostureActive.value = true;

    await tester.pumpWidget(MaterialApp(home: HomePage(onStart: (_) {})));

    final screenHeight = tester.view.physicalSize.height;
    final startButton = find.byKey(const Key('home-start-button'));
    final startButtonCircle = find.byKey(const Key('home-start-button-circle'));
    final startButtonLabel = find.descendant(
      of: startButton,
      matching: find.text('开始跳绳'),
    );
    final circleRect = tester.getRect(startButtonCircle);
    final labelRect = tester.getRect(startButtonLabel);
    expect(
      tester.getRect(find.byKey(const Key('daily-goal-card'))).bottom,
      lessThanOrEqualTo(screenHeight),
    );
    expect(tester.getRect(startButton).height, greaterThanOrEqualTo(96));
    expect(tester.getRect(startButton).bottom, lessThanOrEqualTo(screenHeight));
    expect(circleRect.left, lessThanOrEqualTo(labelRect.left));
    expect(circleRect.right, greaterThanOrEqualTo(labelRect.right));
    expect(labelRect.bottom, lessThanOrEqualTo(circleRect.bottom - 8));
  });
}
