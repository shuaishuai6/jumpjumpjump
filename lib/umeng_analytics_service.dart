import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:umeng_common_sdk/umeng_common_sdk.dart';

/// Keeps the U-App integration isolated from the app's existing business code.
class UmengAnalyticsService {
  UmengAnalyticsService._();

  static const _appKey = '6ab21b6ed5481f0b42f90124';
  static const _channel = 'official';
  static const _testEvent = 'umeng_onboarding_test';

  static Future<void> initializeAndTrackTest() async {
    if (!Platform.isIOS) return;

    try {
      // The native plugin does not complete this method-channel call. Keep it
      // detached so U-App cannot delay Flutter's first frame.
      unawaited(UmengCommonSdk.initCommon(_appKey, _appKey, _channel));
      await Future<void>.delayed(const Duration(milliseconds: 100));
      UmengCommonSdk.onEvent(_testEvent, const <String, dynamic>{
        'source': 'app_startup',
      });
    } catch (error) {
      debugPrint('[Umeng U-App] initialization failed: $error');
    }
  }
}
