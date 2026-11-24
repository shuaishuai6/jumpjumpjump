import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jumping_rhythm/privacy_consent_gate.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  Widget buildTestApp() {
    return PrivacyConsentGate(
      child: const MaterialApp(home: Scaffold(body: Text('app content'))),
    );
  }

  testWidgets('shows consent prompt before analytics consent', (tester) async {
    await tester.pumpWidget(buildTestApp());
    await tester.pumpAndSettle();

    expect(find.text('隐私政策'), findsOneWidget);
    expect(find.text('跳跳跳绳隐私政策'), findsOneWidget);
    expect(find.text('六、第三方服务与统计 SDK'), findsOneWidget);
    expect(find.byType(SingleChildScrollView), findsNWidgets(2));
    expect(
      find.byKey(const Key('privacy-consent-accept-button')),
      findsOneWidget,
    );
    expect(find.text('app content'), findsOneWidget);
  });

  testWidgets('accepting consent persists the policy version', (tester) async {
    await tester.pumpWidget(buildTestApp());
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('privacy-consent-accept-button')));
    await tester.pumpAndSettle();

    final preferences = await SharedPreferences.getInstance();
    expect(
      preferences.getString(PrivacyConsentGate.consentPreferenceKey),
      PrivacyConsentGate.consentVersion,
    );
    expect(find.text('隐私政策'), findsNothing);
  });

  testWidgets('previous consent skips the prompt', (tester) async {
    SharedPreferences.setMockInitialValues({
      PrivacyConsentGate.consentPreferenceKey:
          PrivacyConsentGate.consentVersion,
    });

    await tester.pumpWidget(buildTestApp());
    await tester.pumpAndSettle();

    expect(find.text('隐私政策'), findsNothing);
    expect(find.text('app content'), findsOneWidget);
  });

  testWidgets(
    'declining consent keeps the app available without saving consent',
    (tester) async {
      await tester.pumpWidget(buildTestApp());
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('privacy-consent-decline-button')));
      await tester.pumpAndSettle();

      final preferences = await SharedPreferences.getInstance();
      expect(
        preferences.getString(PrivacyConsentGate.consentPreferenceKey),
        isNull,
      );
      expect(find.text('app content'), findsOneWidget);
    },
  );
}
