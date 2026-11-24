import 'dart:io';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

class NotificationService {
  NotificationService._();

  static final NotificationService instance = NotificationService._();

  static const int reminderId = 2001;
  static const int reminderHour = 20;
  static const String reminderTitle = '今天也别忘了跳绳';
  static const String reminderBody = '每一次跳跃，都算数。完成今天的训练目标吧！';

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  bool get _isSupportedPlatform => Platform.isIOS || Platform.isAndroid;

  Future<void> initialize() async {
    if (_initialized || !_isSupportedPlatform) return;

    tz.initializeTimeZones();
    try {
      final localTimezone = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(localTimezone.identifier));
    } on Object {
      // The timezone package defaults to UTC if the native timezone cannot be
      // resolved. Notification setup should remain available in that case.
    }

    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestSoundPermission: false,
          requestBadgePermission: false,
          defaultPresentAlert: true,
          defaultPresentBanner: true,
          defaultPresentList: true,
          defaultPresentSound: true,
        ),
      ),
    );
    _initialized = true;
  }

  /// Returns null when the native notification API is unavailable.
  Future<bool?> systemNotificationsEnabled() async {
    if (!_isSupportedPlatform) return null;
    try {
      await initialize();
      if (Platform.isIOS) {
        final permissions = await _plugin
            .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin
            >()
            ?.checkPermissions();
        return permissions?.isEnabled;
      }
      return _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.areNotificationsEnabled();
    } on Object {
      return null;
    }
  }

  /// Requests permission and schedules the daily banner. Returns false only
  /// when the operating system explicitly denies notification permission.
  Future<bool?> enableDailyReminder() async {
    if (!_isSupportedPlatform) return null;
    try {
      await initialize();
      final bool? granted;
      if (Platform.isIOS) {
        granted = await _plugin
            .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin
            >()
            ?.requestPermissions(alert: true, sound: true, badge: true);
      } else {
        granted = await _plugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >()
            ?.requestNotificationsPermission();
      }
      if (granted == false) return false;
      await _scheduleDailyReminder();
      return true;
    } on Object {
      return null;
    }
  }

  Future<void> disableDailyReminder() async {
    if (!_isSupportedPlatform) return;
    try {
      await initialize();
      await _plugin.cancel(id: reminderId);
    } on Object {
      // The persisted switch still turns off even if the native API is absent.
    }
  }

  Future<void> _scheduleDailyReminder() async {
    final now = tz.TZDateTime.now(tz.local);
    var scheduled = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      reminderHour,
    );
    if (!scheduled.isAfter(now)) {
      scheduled = scheduled.add(const Duration(days: 1));
    }

    await _plugin.zonedSchedule(
      id: reminderId,
      title: reminderTitle,
      body: reminderBody,
      scheduledDate: scheduled,
      notificationDetails: const NotificationDetails(
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentBanner: true,
          presentList: true,
          presentSound: true,
        ),
        android: AndroidNotificationDetails(
          'daily_jump_reminder',
          '每日跳绳提醒',
          channelDescription: '每天提醒完成跳绳目标',
          importance: Importance.high,
          priority: Priority.high,
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }
}
