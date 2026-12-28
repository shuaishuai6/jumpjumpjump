import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:audioplayers/audioplayers.dart';
import 'package:camera/camera.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:gal/gal.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_storekit/in_app_purchase_storekit.dart';
import 'package:in_app_purchase_storekit/store_kit_2_wrappers.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:video_player/video_player.dart';
import 'package:webview_flutter/webview_flutter.dart';

import 'jump_counter.dart';
import 'background_motion_shadow.dart';
import 'visual_stillness_gate.dart';
import 'alternating_frame_buffer.dart';
import 'visual_hop_tracker.dart';
import 'pose_inference_budget.dart';
import 'unified_jump_counter.dart';
import 'pose_overlay_smoother.dart';
import 'jump_trace_gate.dart';
import 'exercise_counter.dart';
import 'course_plan.dart';
import 'notification_service.dart';
import 'review_prompt_service.dart';
import 'training_history.dart';
import 'health_kit_service.dart';
import 'personal_record_banner.dart';
import 'training_result_share_card.dart';
import 'training_media.dart';
import 'motion_game.dart';
import 'motion_game_page.dart';
import 'non_mirrored_camera_preview.dart';
import 'privacy_consent_gate.dart';
import 'duo_orientation_guard.dart';
import 'duo_navigation_rail.dart';

const _fruitGameLogoAsset = 'assets/motion_game/fruit_game_logo.png';

// Opt in to expensive per-frame diagnostics and comparison counters.
const _verbosePoseLogs = bool.fromEnvironment('POSE_VERBOSE_LOGS');
const _jumpDiagnosticLogs =
    bool.fromEnvironment('JUMP_DIAGNOSTICS') ||
    bool.fromEnvironment('BACKGROUND_MOTION_SHADOW');
const _backgroundShadowEnabled = bool.fromEnvironment(
  'BACKGROUND_MOTION_SHADOW',
);

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(PrivacyConsentGate(child: const MyApp()));
}

class AppLocaleController extends ChangeNotifier {
  AppLocaleController._();

  static final instance = AppLocaleController._();
  static const _preferenceKey = 'app_locale';

  Locale? _locale;
  Locale? get locale => _locale;

  Future<void> load() async {
    final preferences = await SharedPreferences.getInstance();
    final value = preferences.getString(_preferenceKey);
    _locale = value == 'zh_TW' ? const Locale('zh', 'TW') : null;
    notifyListeners();
  }

  Future<void> setLocale(Locale? locale) async {
    _locale = locale;
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(
      _preferenceKey,
      locale?.toLanguageTag() ?? 'system',
    );
    notifyListeners();
  }

  String get displayName => _locale?.countryCode == 'TW' ? '繁體中文' : '跟隨系統';
}

String appLocalized(BuildContext context, String simplified) {
  if (Localizations.localeOf(context).countryCode != 'TW') return simplified;
  const replacements = <String, String>{
    '页': '頁',
    '统': '統',
    '计': '計',
    '训': '訓',
    '练': '練',
    '我': '我',
    '个': '個',
    '人': '人',
    '设': '設',
    '置': '置',
    '目': '目',
    '标': '標',
    '次': '次',
    '推': '推',
    '送': '送',
    '通': '通',
    '知': '知',
    '关': '關',
    '闭': '閉',
    '已': '已',
    '启': '啟',
    '运': '運',
    '动': '動',
    '数': '數',
    '据': '據',
    '记': '記',
    '录': '錄',
    '开': '開',
    '后': '後',
    '始': '始',
    '准': '準',
    '备': '備',
    '稳': '穩',
    '镜': '鏡',
    '结': '結',
    '跳': '跳',
    '绳': '繩',
    '时': '時',
    '间': '間',
    '长': '長',
    '消': '消',
    '耗': '耗',
    '热': '熱',
    '量': '量',
    '摄': '攝',
    '请': '請',
    '尽': '盡',
    '语': '語',
    '言': '言',
    '跟': '跟',
    '随': '隨',
    '系': '系',
    '繁': '繁',
    '体': '體',
    '显': '顯',
    '隐': '隱',
    '线': '線',
    '中': '中',
    '文': '文',
    '完': '完',
    '成': '成',
    '回': '回',
    '首': '首',
    '卡': '卡',
    '路': '路',
    '里': '裡',
    '填': '填',
    '写': '寫',
    '保': '保',
    '存': '存',
    '取': '取',
    '确': '確',
    '定': '定',
    '高': '高',
    '度': '度',
    '身': '身',
    '重': '重',
    '未': '未',
    '阅': '閱',
    '习': '習',
    '多': '多',
    '于': '於',
    '组': '組',
    '调': '調',
    '整': '整',
    '休': '休',
    '息': '息',
    '课': '課',
    '程': '程',
    '渐': '漸',
    '进': '進',
    '建': '建',
    '立': '立',
    '能': '能',
    '力': '力',
    '探': '探',
    '索': '索',
    '查': '查',
    '看': '看',
    '近': '近',
    '期': '期',
    '活': '活',
    '跃': '躍',
    '总': '總',
    '周': '週',
    '详': '詳',
    '情': '情',
    '频': '頻',
    '率': '率',
    '所': '所',
    '有': '有',
    '删': '刪',
    '除': '除',
    '编': '編',
    '辑': '輯',
    '自': '自',
    '新': '新',
    '添': '添',
    '加': '加',
    '作': '作',
    '千': '千',
    '燃': '燃',
    '脂': '脂',
    '平': '平',
    '均': '均',
    '速': '速',
    '天': '天',
    '第': '第',
    '快': '快',
    '挑': '挑',
    '战': '戰',
    '返': '返',
    '会': '會',
    '员': '員',
    '订': '訂',
    '购': '購',
    '买': '買',
    '权': '權',
    '锁': '鎖',
    '复': '復',
    '试': '試',
    '费': '費',
    '续': '續',
    '约': '約',
    '价': '價',
    '账': '賬',
    '户': '戶',
    '换': '換',
    '划': '劃',
    '节': '節',
    '级': '級',
    '适': '適',
    '预': '預',
    '览': '覽',
    '点': '點',
    '击': '擊',
    '验': '驗',
    '读': '讀',
    '将': '將',
  };
  return simplified.split('').map((char) => replacements[char] ?? char).join();
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  final _localeController = AppLocaleController.instance;

  @override
  void initState() {
    super.initState();
    _localeController.addListener(_localeChanged);
    unawaited(_localeController.load());
  }

  @override
  void dispose() {
    _localeController.removeListener(_localeChanged);
    super.dispose();
  }

  void _localeChanged() => setState(() {});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '跳跳跳绳',
      debugShowCheckedModeBanner: false,
      builder: (context, child) => DuoOrientationGuard(
        child: AnnotatedRegion<SystemUiOverlayStyle>(
          value: const SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness: Brightness.dark,
            statusBarBrightness: Brightness.light,
          ),
          child: child!,
        ),
      ),
      // null lets Flutter resolve the device locale. Unsupported locales fall
      // back to Simplified Chinese through localeResolutionCallback.
      locale: _localeController.locale,
      localeResolutionCallback: (deviceLocale, supportedLocales) {
        if (deviceLocale?.languageCode == 'zh' &&
            deviceLocale?.countryCode == 'TW') {
          return const Locale('zh', 'TW');
        }
        return const Locale('zh', 'CN');
      },
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ],
      supportedLocales: const [Locale('zh', 'CN'), Locale('zh', 'TW')],
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: AppColors.background,
        appBarTheme: const AppBarTheme(
          systemOverlayStyle: SystemUiOverlayStyle.dark,
        ),
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppColors.orange,
          primary: AppColors.orange,
          surface: Colors.white,
        ),
      ),
      home: const AppLaunchScreen(),
    );
  }
}

class AppLaunchScreen extends StatefulWidget {
  const AppLaunchScreen({super.key});

  @override
  State<AppLaunchScreen> createState() => _AppLaunchScreenState();
}

class _AppLaunchScreenState extends State<AppLaunchScreen> {
  Timer? _dismissTimer;
  bool _logoVisible = false;
  bool _showSplash = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _logoVisible = true);
    });
    _dismissTimer = Timer(const Duration(milliseconds: 1800), () {
      if (mounted) setState(() => _showSplash = false);
    });
  }

  @override
  void dispose() {
    _dismissTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        const JumpingRhythmApp(),
        IgnorePointer(
          child: AnimatedOpacity(
            opacity: _showSplash ? 1 : 0,
            duration: const Duration(milliseconds: 320),
            curve: Curves.easeOut,
            child: Visibility(
              visible: _showSplash,
              maintainState: true,
              maintainAnimation: true,
              maintainSize: true,
              child: ColoredBox(
                color: AppColors.orange,
                child: Center(
                  child: AnimatedScale(
                    scale: _logoVisible ? 1 : 0.88,
                    duration: const Duration(milliseconds: 650),
                    curve: Curves.easeOutBack,
                    child: AnimatedOpacity(
                      opacity: _logoVisible ? 1 : 0,
                      duration: const Duration(milliseconds: 420),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(30),
                        child: Image.asset(
                          'assets/logo/logo.png',
                          key: const Key('launch-logo'),
                          width: 156,
                          height: 156,
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class AppColors {
  static const background = Color(0xfff7f9fb);
  static const panel = Color(0xffffffff);
  static const softPanel = Color(0xfff2f4f6);
  static const line = Color(0xffe0e3e5);
  static const border = Color(0xffe2e2e2);
  static const text = Color(0xff191c1e);
  static const muted = Color(0xff5a4136);
  static const orange = Color(0xffff6b00);
  static const danger = Color(0xffba1a1a);
}

@immutable
class MotionStabilityState {
  const MotionStabilityState({required this.guarded, required this.shouldWarn});

  const MotionStabilityState.idle() : guarded = false, shouldWarn = false;

  final bool guarded;
  final bool shouldWarn;

  @override
  bool operator ==(Object other) {
    return other is MotionStabilityState &&
        other.guarded == guarded &&
        other.shouldWarn == shouldWarn;
  }

  @override
  int get hashCode => Object.hash(guarded, shouldWarn);
}

class MotionStabilityService {
  static const _channel = MethodChannel('jumping_rhythm/motion');

  Timer? _pollTimer;
  MotionStabilityState _state = const MotionStabilityState.idle();
  ValueChanged<MotionStabilityState>? _onChanged;

  int? thermalState;
  MotionStabilityState get state => _state;

  Future<void> start(ValueChanged<MotionStabilityState> onChanged) async {
    _onChanged = onChanged;
    try {
      await _channel.invokeMethod<bool>('start');
    } on PlatformException {
      return;
    }
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(const Duration(milliseconds: 100), (_) async {
      try {
        final response = await _channel.invokeMapMethod<String, dynamic>(
          'getMotionState',
        );
        thermalState = response?['thermalState'] as int?;
        final nextState = MotionStabilityState(
          guarded: response?['guarded'] == true,
          shouldWarn: response?['warning'] == true,
        );
        if (nextState == _state) return;
        if (_jumpDiagnosticLogs) {
          debugPrint(
            '[MotionEvidence] guarded=${nextState.guarded} '
            'warning=${nextState.shouldWarn} '
            'shift=${response?["attitudeShift"]} '
            'rotation=${response?["rotationMagnitude"]} '
            'acceleration=${response?["accelerationMagnitude"]} '
            'warningSamples=${response?["warningSamples"]} '
            'reason=${response?["guardReason"]}',
          );
        }
        _state = nextState;
        _onChanged?.call(nextState);
      } on PlatformException {
        // Keep the pose-based fallback when Core Motion is unavailable.
      }
    });
  }

  Future<void> stop() async {
    _pollTimer?.cancel();
    _pollTimer = null;
    _onChanged = null;
    _state = const MotionStabilityState.idle();
    try {
      await _channel.invokeMethod<void>('stop');
    } on PlatformException {
      // The native channel may be unavailable in widget tests.
    }
  }
}

class MembershipEntitlementService {
  MembershipEntitlementService._();

  static final instance = MembershipEntitlementService._();
  static const _channel = MethodChannel('jumping_rhythm/membership');

  Future<Set<String>?> loadActiveProductIds() async {
    if (!Platform.isIOS) return null;
    try {
      final productIds = await _channel.invokeListMethod<String>(
        'activeProductIds',
      );
      return (productIds ?? const <String>[])
          .where(ThirtyDayCourse.productIds.contains)
          .toSet();
    } on PlatformException catch (error) {
      debugPrint('[IAP] Unable to load current entitlements: ${error.code}');
      return null;
    } on MissingPluginException {
      debugPrint('[IAP] Membership entitlement channel unavailable');
      return null;
    }
  }

  Future<bool?> syncCourseAccess(CourseProgressStore progressStore) async {
    final productIds = await loadActiveProductIds();
    if (productIds == null) return null;
    final isActive = productIds.isNotEmpty;
    if (isActive) {
      await progressStore.grantCourseAccess(ThirtyDayCourse.id);
    } else {
      await progressStore.revokeCourseAccess(ThirtyDayCourse.id);
    }
    return isActive;
  }
}

class PromotionalOfferSignatureData {
  const PromotionalOfferSignatureData({
    required this.keyId,
    required this.nonce,
    required this.timestamp,
    required this.signature,
  });

  final String keyId;
  final String nonce;
  final int timestamp;
  final String signature;

  SK2SubscriptionOfferSignature toStoreKitSignature() =>
      SK2SubscriptionOfferSignature(
        keyID: keyId,
        nonce: nonce,
        timestamp: timestamp,
        signature: signature,
      );
}

class PromotionalOfferSignatureService {
  const PromotionalOfferSignatureService._();

  static const _channel = MethodChannel(
    'jumping_rhythm/promotional_offer_signer',
  );

  static Future<PromotionalOfferSignatureData> generate({
    required String productId,
    required String offerId,
    required String applicationUsername,
  }) async {
    final result = await _channel.invokeMapMethod<String, Object?>(
      'generateSignature',
      <String, Object?>{
        'productId': productId,
        'offerId': offerId,
        'applicationUsername': applicationUsername,
      },
    );
    if (result == null) throw StateError('获取免费试用优惠失败');
    return PromotionalOfferSignatureData(
      keyId: result['keyId'] as String? ?? '',
      nonce: result['nonce'] as String? ?? '',
      timestamp: result['timestamp'] as int? ?? 0,
      signature: result['signature'] as String? ?? '',
    );
  }
}

class JumpingRhythmApp extends StatefulWidget {
  const JumpingRhythmApp({super.key});

  @override
  State<JumpingRhythmApp> createState() => _JumpingRhythmAppState();
}

class HomeCourseSummary {
  const HomeCourseSummary({
    required this.planName,
    required this.dayTitle,
    required this.nextDay,
    required this.totalDays,
    required this.completedDays,
  });

  final String planName;
  final String dayTitle;
  final int nextDay;
  final int totalDays;
  final int completedDays;

  double get progress => totalDays == 0 ? 0 : completedDays / totalDays;
}

enum _HomeRecordingAccess { freeUse, member, blocked }

enum _FreeLimitAction { membership }

class _JumpingRhythmAppState extends State<JumpingRhythmApp>
    with WidgetsBindingObserver {
  int _tabIndex = duoNavigationIndex.value;
  final TrainingHistoryStore _historyStore = TrainingHistoryStore();
  final UserSettingsStore _settingsStore = UserSettingsStore();
  final CourseProgressStore _courseProgressStore = CourseProgressStore();
  List<TrainingRecord> _records = const [];
  double _weightKg = 0;
  int _dailyJumpGoal = UserSettingsStore.defaultDailyJumpGoal;
  HomeCourseSummary? _homeCourseSummary;
  bool _isOpeningRecording = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    duoNavigationIndex.addListener(_onDuoNavigationIndexChanged);
    unawaited(_loadUserData());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    duoNavigationIndex.removeListener(_onDuoNavigationIndexChanged);
    super.dispose();
  }

  void _onDuoNavigationIndexChanged() {
    final index = duoNavigationIndex.value;
    if (!mounted || index == _tabIndex) return;
    setState(() => _tabIndex = index);
    if (index == 0) unawaited(_refreshHomeCourseSummary());
  }

  void _selectTab(int index) {
    if (duoNavigationIndex.value != index) {
      duoNavigationIndex.value = index;
      return;
    }
    if (_tabIndex != index) setState(() => _tabIndex = index);
    if (index == 0) unawaited(_refreshHomeCourseSummary());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      // Review prompts are evaluated only after a completed recording. Do not
      // show one merely because eight hours elapsed while the app was away.
    }
  }

  Future<void> _loadUserData() async {
    final records = await _historyStore.load();
    final weightKg = await _settingsStore.loadWeightKg();
    final dailyJumpGoal = await _settingsStore.loadDailyJumpGoal();
    final notificationsEnabled = await _settingsStore
        .loadNotificationsEnabled();
    unawaited(_syncDailyNotification(notificationsEnabled));
    final homeCourseSummary = await _loadHomeCourseSummary();
    if (!mounted) return;
    setState(() {
      _records = records;
      _weightKg = weightKg;
      _dailyJumpGoal = dailyJumpGoal;
      _homeCourseSummary = homeCourseSummary;
    });
  }

  Future<void> _syncDailyNotification(bool notificationsEnabled) async {
    if (!notificationsEnabled) {
      await NotificationService.instance.disableDailyReminder();
      return;
    }
    final enabled = await NotificationService.instance.enableDailyReminder();
    if (enabled == false) {
      await _settingsStore.saveNotificationsEnabled(false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      HomePage(
        onStart: _openHomeRecording,
        records: _records,
        dailyGoal: _dailyJumpGoal,
        courseSummary: _homeCourseSummary,
        onOpenTraining: () => _selectTab(2),
        onOpenMotionGame: () => _openMotionGame(MotionGameType.rhythm),
        onOpenPacDotGame: () => _openMotionGame(MotionGameType.pacDots),
      ),
      StatsPage(records: _records),
      TrainingPage(
        weightKg: _weightKg,
        onWeightChanged: _saveWeight,
        onStart: _openRecording,
        onCourseChanged: _refreshHomeCourseSummary,
      ),
      ProfilePage(
        records: _records,
        weightKg: _weightKg,
        dailyGoal: _dailyJumpGoal,
        onWeightChanged: _saveWeight,
        onDailyGoalChanged: _saveDailyJumpGoal,
      ),
    ];

    return Scaffold(
      body: ValueListenableBuilder<bool>(
        valueListenable: duoVerticalNavigationActive,
        builder: (context, useVerticalNavigation, _) {
          final trailingSafeArea = MediaQuery.viewPaddingOf(context).right;
          final trailingMargin = useVerticalNavigation
              ? duoNavigationTrailingMargin(context)
              : 0.0;
          if (kDebugMode && useVerticalNavigation) {
            debugPrint(
              '[DuoLayout] vertical rail enabled, '
              'rightSafeArea=$trailingSafeArea, trailingMargin=$trailingMargin',
            );
          }
          return SafeArea(
            top: false,
            bottom: false,
            left: true,
            right: !useVerticalNavigation,
            child: Stack(
              children: [
                if (useVerticalNavigation)
                  Positioned.fill(
                    right: duoNavigationRailWidth + trailingMargin,
                    child: pages[_tabIndex],
                  )
                else
                  Positioned.fill(child: pages[_tabIndex]),
                if (useVerticalNavigation)
                  Positioned(
                    top: 0,
                    right: trailingMargin,
                    bottom: 0,
                    width: duoNavigationRailWidth,
                    child: DuoVerticalNavigationRail(
                      currentIndex: _tabIndex,
                      onSelected: _selectTab,
                    ),
                  )
                else
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: RhythmBottomNav(
                      currentIndex: _tabIndex,
                      onSelected: _selectTab,
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  void _openRecording(JumpSessionPlan plan) {
    unawaited(_openRecordingFlow(plan));
  }

  void _openHomeRecording(JumpSessionPlan plan) {
    unawaited(_openRecordingFlow(plan, enforceHomeFreeLimit: true));
  }

  void _openMotionGame(MotionGameType gameType) {
    unawaited(_openMotionGameFlow(gameType));
  }

  Future<void> _openMotionGameFlow(MotionGameType gameType) async {
    if (_isOpeningRecording || !mounted) return;
    _isOpeningRecording = true;
    try {
      final access = await _resolveHomeRecordingAccess();
      if (access == _HomeRecordingAccess.blocked || !mounted) return;
      if (access == _HomeRecordingAccess.freeUse) {
        await _settingsStore.recordHomeRecordingUsage();
      }
      if (!mounted) return;
      final weightKg = await _requireWeight();
      if (!mounted || weightKg == null) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) =>
              MotionGamePage(gameType: gameType, weightKg: weightKg),
        ),
      );
    } finally {
      _isOpeningRecording = false;
    }
  }

  Future<void> _openRecordingFlow(
    JumpSessionPlan plan, {
    bool enforceHomeFreeLimit = false,
  }) async {
    if (_isOpeningRecording) return;
    _isOpeningRecording = true;
    try {
      final homeAccess = enforceHomeFreeLimit
          ? await _resolveHomeRecordingAccess()
          : _HomeRecordingAccess.member;
      if (homeAccess == _HomeRecordingAccess.blocked) return;

      final planWithDailyGoal = plan.withDailyGoal(
        goal: _dailyJumpGoal,
        completedBeforeSession: _todayJumpCount,
      );
      await _openRecordingAfterWeight(
        planWithDailyGoal,
        recordHomeUsage: homeAccess == _HomeRecordingAccess.freeUse,
      );
    } finally {
      _isOpeningRecording = false;
    }
  }

  Future<_HomeRecordingAccess> _resolveHomeRecordingAccess() async {
    final syncedMembership = await MembershipEntitlementService.instance
        .syncCourseAccess(_courseProgressStore);
    final isMember =
        syncedMembership ??
        await _courseProgressStore.hasCourseAccess(ThirtyDayCourse.id);
    if (isMember) {
      return _HomeRecordingAccess.member;
    }

    final usageCount = await _settingsStore.loadHomeRecordingUsageCount();
    if (usageCount < UserSettingsStore.freeHomeRecordingLimit) {
      return _HomeRecordingAccess.freeUse;
    }
    if (!mounted) return _HomeRecordingAccess.blocked;

    final action = await _showFreeLimitDialog();
    if (action == _FreeLimitAction.membership && mounted) {
      final membershipActivated = await Navigator.of(context).push<bool>(
        MaterialPageRoute<bool>(builder: (_) => const MembershipPage()),
      );
      if (!mounted) return _HomeRecordingAccess.blocked;

      final refreshedMembership = await MembershipEntitlementService.instance
          .syncCourseAccess(_courseProgressStore);
      final membershipIsActive =
          membershipActivated == true ||
          refreshedMembership == true ||
          await _courseProgressStore.hasCourseAccess(ThirtyDayCourse.id);
      if (membershipIsActive) {
        return _HomeRecordingAccess.member;
      }
    }
    return _HomeRecordingAccess.blocked;
  }

  Future<_FreeLimitAction?> _showFreeLimitDialog() {
    return showDialog<_FreeLimitAction>(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black.withValues(alpha: 0.46),
      builder: (dialogContext) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: AppColors.panel,
              borderRadius: BorderRadius.circular(24),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.14),
                  blurRadius: 28,
                  offset: const Offset(0, 12),
                ),
              ],
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 14),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Image.asset(
                    'assets/membership/free_limit_sad_mascot.png',
                    width: 94,
                    height: 94,
                    fit: BoxFit.contain,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    appLocalized(context, '免费体验次数已用完'),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppColors.text,
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      fontFamily: Platform.isIOS ? 'PingFang SC' : null,
                      fontFamilyFallback: const [
                        'PingFang SC',
                        'Noto Sans CJK SC',
                      ],
                    ),
                  ),
                  const SizedBox(height: 9),
                  Text(
                    appLocalized(context, '开通会员即可继续使用全部训练功能。'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: AppColors.muted,
                      fontSize: 15,
                      height: 1.45,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 21),
                  SizedBox(
                    width: double.infinity,
                    child: _BreathingMembershipButton(
                      key: const Key('free-limit-membership-button'),
                      onPressed: () => Navigator.of(
                        dialogContext,
                      ).pop(_FreeLimitAction.membership),
                      label: appLocalized(context, '开通会员'),
                    ),
                  ),
                  const SizedBox(height: 5),
                  SizedBox(
                    width: double.infinity,
                    child: TextButton(
                      key: const Key('free-limit-dismiss-button'),
                      onPressed: () => Navigator.of(dialogContext).pop(),
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.orange,
                        minimumSize: const Size.fromHeight(44),
                        textStyle: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      child: Text(appLocalized(context, '知道了')),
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

  int get _todayJumpCount {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return _records
        .where((record) => !record.startedAt.isBefore(today))
        .fold(0, (total, record) => total + record.jumps);
  }

  Future<void> _openRecordingAfterWeight(
    JumpSessionPlan plan, {
    bool recordHomeUsage = false,
  }) async {
    final weightKg = await _requireWeight();
    if (!mounted || weightKg == null) return;
    await Future<void>.delayed(const Duration(milliseconds: 100));
    if (!mounted) return;
    final preferences = await SharedPreferences.getInstance();
    if (!mounted) return;
    final reminderDisabled =
        preferences.getBool(_recordingStabilityNoticeDisabledKey) ?? false;
    if (!reminderDisabled) {
      final doNotShowAgain = await Navigator.of(context).push<bool>(
        MaterialPageRoute<bool>(
          builder: (_) => const RecordingStabilityNoticePage(),
        ),
      );
      if (!mounted || doNotShowAgain == null) return;
      if (doNotShowAgain) {
        await preferences.setBool(_recordingStabilityNoticeDisabledKey, true);
      }
    }
    if (!mounted) return;
    if (recordHomeUsage) {
      await _settingsStore.recordHomeRecordingUsage();
    }
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => RecordingPage(
          plan: plan,
          weightKg: weightKg,
          onSessionCompleted: _saveRecord,
        ),
      ),
    );
  }

  Future<double?> _requireWeight() async {
    if (_weightKg > 0) return _weightKg;
    final storedWeightKg = await _settingsStore.loadWeightKg();
    if (!mounted) return null;
    if (storedWeightKg > 0) {
      setState(() => _weightKg = storedWeightKg);
      return storedWeightKg;
    }
    final controller = TextEditingController();
    final value = await showDialog<double>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        title: Text(appLocalized(context, '填写体重')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('体重仅用于估算本次训练消耗的卡路里，不会影响跳绳计数。'),
            const SizedBox(height: 14),
            TextField(
              controller: controller,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(hintText: '例如 60', suffixText: 'kg'),
            ),
          ],
        ),
        actions: [
          TextButton(
            key: const Key('skip-weight-button'),
            onPressed: () => Navigator.of(dialogContext).pop(0.0),
            child: const Text('跳过'),
          ),
          FilledButton(
            onPressed: () {
              final parsed = double.tryParse(controller.text);
              if (parsed == null || parsed < 25 || parsed > 250) return;
              Navigator.of(dialogContext).pop(parsed);
            },
            child: const Text('保存并继续'),
          ),
        ],
      ),
    );
    if (value == null) return null;
    if (value > 0) await _saveWeight(value);
    return value;
  }

  Future<bool> _saveRecord(TrainingRecord record) async {
    final isPersonalRecord = isNewPersonalRecord(record, _records);
    await _historyStore.add(record);
    if (record.courseId != null && record.courseDay != null) {
      await _courseProgressStore.markDayCompleted(
        record.courseId!,
        record.courseDay!,
      );
    }
    try {
      await HealthKitService.saveJumpRopeWorkout(record);
    } catch (error) {
      // A HealthKit permission or save failure must not undo the local result.
      debugPrint('Could not save workout to Apple Health: $error');
    }
    if (!mounted) return isPersonalRecord;
    setState(() => _records = [record, ..._records]);
    if (record.courseId != null) unawaited(_refreshHomeCourseSummary());
    return isPersonalRecord;
  }

  Future<HomeCourseSummary> _loadHomeCourseSummary() async {
    final selectedCourseId = await _courseProgressStore.loadSelectedCourseId();
    final customPlans = await _courseProgressStore.loadCustomPlans();
    final selectedCustomPlan = customPlans
        .where((plan) => plan.id == selectedCourseId)
        .firstOrNull;
    final resolvedCourseId = selectedCustomPlan == null
        ? ThirtyDayCourse.id
        : selectedCourseId;
    final totalDays =
        selectedCustomPlan?.duration ?? ThirtyDayCourse.days.length;
    final completed = await _courseProgressStore.loadCompletedDays(
      courseId: resolvedCourseId,
    );
    final customDays = await _courseProgressStore.loadCustomDays(
      courseId: resolvedCourseId,
    );
    final completedCount = completed.where((day) => day <= totalDays).length;
    final nextDay = math.min(completedCount + 1, totalDays);
    final officialDay = ThirtyDayCourse.days[nextDay - 1];
    final day = customDays[nextDay] ?? officialDay;
    return HomeCourseSummary(
      planName: selectedCustomPlan?.name ?? '30 天跳绳渐进计划',
      dayTitle: day.title,
      nextDay: nextDay,
      totalDays: totalDays,
      completedDays: completedCount,
    );
  }

  Future<void> _refreshHomeCourseSummary() async {
    final summary = await _loadHomeCourseSummary();
    if (!mounted) return;
    setState(() => _homeCourseSummary = summary);
  }

  Future<void> _saveWeight(double weightKg) async {
    await _settingsStore.saveWeightKg(weightKg);
    if (!mounted) return;
    setState(() => _weightKg = weightKg);
  }

  Future<void> _saveDailyJumpGoal(int goal) async {
    await _settingsStore.saveDailyJumpGoal(goal);
    if (!mounted) return;
    setState(() => _dailyJumpGoal = goal);
  }
}

class AppHeader extends StatelessWidget {
  const AppHeader({
    required this.title,
    this.showLogo = true,
    this.showBack = false,
    this.showActions = false,
    this.includeTopInset = true,
    this.onBack,
    super.key,
  });

  final String title;
  final bool showLogo;
  final bool showBack;
  final bool showActions;
  final bool includeTopInset;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final topInset = includeTopInset ? MediaQuery.paddingOf(context).top : 0.0;
    final compactTopInset = math.max(0.0, topInset - 8);
    return Container(
      height: 56 + compactTopInset,
      padding: EdgeInsets.fromLTRB(20, compactTopInset, 20, 0),
      decoration: BoxDecoration(
        color: AppColors.background,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: Row(
        children: [
          if (showBack)
            IconButton(
              onPressed: onBack ?? () => Navigator.of(context).maybePop(),
              icon: const Icon(Icons.chevron_left_rounded, size: 32),
            )
          else if (showLogo)
            const RhythmLogo(),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              appLocalized(context, title),
              style: const TextStyle(
                fontSize: 24,
                height: 1.33,
                fontWeight: FontWeight.w600,
                color: AppColors.text,
              ),
            ),
          ),
          if (!showBack && showActions) ...[
            IconButton(
              onPressed: () {},
              icon: const Icon(Icons.notifications_none_rounded, size: 22),
            ),
            const SizedBox(width: 4),
            const UserAvatar(size: 32),
          ],
        ],
      ),
    );
  }
}

class RhythmLogo extends StatelessWidget {
  const RhythmLogo({super.key});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: Image.asset(
        'assets/logo/logo.png',
        width: 32,
        height: 32,
        fit: BoxFit.cover,
      ),
    );
  }
}

class UserAvatar extends StatelessWidget {
  const UserAvatar({this.size = 36, this.imageBytes, super.key});

  final double size;
  final Uint8List? imageBytes;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        gradient: const LinearGradient(
          colors: [Color(0xff1e2a2d), Color(0xffd8a56e)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: imageBytes == null
          ? Icon(Icons.person_rounded, color: Colors.white, size: size * 0.42)
          : Image.memory(
              imageBytes!,
              fit: BoxFit.cover,
              gaplessPlayback: true,
              errorBuilder: (_, _, _) => Icon(
                Icons.person_rounded,
                color: Colors.white,
                size: size * 0.42,
              ),
            ),
    );
  }
}

class RhythmBottomNav extends StatelessWidget {
  const RhythmBottomNav({
    required this.currentIndex,
    required this.onSelected,
    super.key,
  });

  final int currentIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final compactBottomInset = bottomInset.clamp(0.0, 4.0);
    final items = [
      (Icons.home_outlined, '首页'),
      (Icons.bar_chart_rounded, '统计'),
      (Icons.fitness_center_rounded, '训练'),
      (Icons.person_outline_rounded, '我的'),
    ];

    return Container(
      height: 64 + compactBottomInset,
      padding: const EdgeInsets.fromLTRB(20, 3, 20, 3),
      decoration: BoxDecoration(
        color: AppColors.background.withValues(alpha: 0.94),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 8,
            offset: const Offset(0, -1),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          for (var i = 0; i < items.length; i++)
            InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => onSelected(i),
              child: SizedBox(
                width: 64,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      items[i].$1,
                      size: 22,
                      color: i == currentIndex
                          ? AppColors.orange
                          : AppColors.muted,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      appLocalized(context, items[i].$2),
                      style: TextStyle(
                        fontSize: 12,
                        color: i == currentIndex
                            ? AppColors.orange
                            : AppColors.muted,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class ScreenScaffold extends StatelessWidget {
  const ScreenScaffold({
    required this.title,
    required this.child,
    this.showHeaderActions = false,
    super.key,
  });

  final String title;
  final Widget child;
  final bool showHeaderActions;

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return Column(
      children: [
        AppHeader(
          title: appLocalized(context, title),
          showActions: showHeaderActions,
        ),
        Expanded(
          child: ValueListenableBuilder<bool>(
            valueListenable: duoVerticalNavigationActive,
            builder: (context, hasVerticalNavigation, _) {
              return SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  20,
                  hasVerticalNavigation ? 8 : 24,
                  20,
                  (hasVerticalNavigation ? 20 : 96) + bottomInset,
                ),
                child: child,
              );
            },
          ),
        ),
      ],
    );
  }
}

enum JumpTrainingMode { timed, targetCount, targetPace, free }

class JumpSessionPlan {
  const JumpSessionPlan({
    required this.mode,
    this.targetDuration,
    this.targetJumps,
    this.targetBpm,
    this.restDuration = Duration.zero,
    this.repeatCount = 1,
    this.courseId,
    this.courseDay,
    this.courseBlocks = const [],
    this.dailyGoalJumps,
    this.todayJumpsBeforeSession = 0,
    this.isOneMinuteChallenge = false,
  });

  final JumpTrainingMode mode;
  final Duration? targetDuration;
  final int? targetJumps;
  final int? targetBpm;
  final Duration restDuration;
  final int repeatCount;
  final String? courseId;
  final int? courseDay;
  final List<WorkoutBlock> courseBlocks;
  final int? dailyGoalJumps;
  final int todayJumpsBeforeSession;
  final bool isOneMinuteChallenge;

  bool get hasCourseSequence => courseBlocks.isNotEmpty;

  JumpSessionPlan withDailyGoal({
    required int goal,
    required int completedBeforeSession,
  }) {
    return JumpSessionPlan(
      mode: mode,
      targetDuration: targetDuration,
      targetJumps: targetJumps,
      targetBpm: targetBpm,
      restDuration: restDuration,
      repeatCount: repeatCount,
      courseId: courseId,
      courseDay: courseDay,
      courseBlocks: courseBlocks,
      dailyGoalJumps: goal,
      todayJumpsBeforeSession: completedBeforeSession,
      isOneMinuteChallenge: isOneMinuteChallenge,
    );
  }

  bool isComplete(RecordingSessionState state) {
    return switch (mode) {
      JumpTrainingMode.timed =>
        targetDuration != null && state.elapsed >= targetDuration!,
      JumpTrainingMode.targetCount =>
        targetJumps != null && state.jumpState.totalJumps >= targetJumps!,
      JumpTrainingMode.targetPace || JumpTrainingMode.free => false,
    };
  }

  bool isGroupComplete({
    required Duration groupElapsed,
    required int groupJumps,
  }) {
    return switch (mode) {
      JumpTrainingMode.timed || JumpTrainingMode.targetPace =>
        targetDuration != null && groupElapsed >= targetDuration!,
      JumpTrainingMode.targetCount =>
        targetJumps != null && groupJumps >= targetJumps!,
      JumpTrainingMode.free => false,
    };
  }
}

class HomePage extends StatefulWidget {
  const HomePage({
    required this.onStart,
    this.records = const [],
    this.dailyGoal = UserSettingsStore.defaultDailyJumpGoal,
    this.courseSummary,
    this.onOpenTraining,
    this.onOpenMotionGame,
    this.onOpenPacDotGame,
    super.key,
  });

  final ValueChanged<JumpSessionPlan> onStart;
  final List<TrainingRecord> records;
  final int dailyGoal;
  final HomeCourseSummary? courseSummary;
  final VoidCallback? onOpenTraining;
  final VoidCallback? onOpenMotionGame;
  final VoidCallback? onOpenPacDotGame;

  @override
  State<HomePage> createState() => _HomePageState();
}

Future<int?> showDailyGoalSettingsDialog(
  BuildContext context, {
  required int currentGoal,
}) async {
  var draftGoal = '$currentGoal';
  String? errorText;
  return showDialog<int>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (context, setDialogState) => AlertDialog(
        title: const Text('设置今日目标'),
        content: TextFormField(
          key: const Key('daily-goal-input'),
          initialValue: draftGoal,
          onChanged: (value) => draftGoal = value,
          autofocus: true,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            labelText: '目标次数',
            suffixText: '次',
            errorText: errorText,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('取消'),
          ),
          FilledButton(
            key: const Key('daily-goal-save'),
            onPressed: () {
              final parsed = int.tryParse(draftGoal.trim());
              if (parsed == null || parsed < 1 || parsed > 100000) {
                setDialogState(() => errorText = '请输入 1–100,000');
                return;
              }
              Navigator.of(dialogContext).pop(parsed);
            },
            child: const Text('保存'),
          ),
        ],
      ),
    ),
  );
}

class _HomePageState extends State<HomePage> {
  late int _dailyGoal;

  @override
  void initState() {
    super.initState();
    _dailyGoal = widget.dailyGoal;
  }

  @override
  void didUpdateWidget(covariant HomePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.dailyGoal != widget.dailyGoal) {
      _dailyGoal = widget.dailyGoal;
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: duoClosedPostureActive,
      builder: (context, isDuoFolded, _) =>
          _buildHomeContent(context, compactDuoLayout: isDuoFolded),
    );
  }

  Widget _buildHomeContent(
    BuildContext context, {
    required bool compactDuoLayout,
  }) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final todayRecords = widget.records
        .where((record) => !record.startedAt.isBefore(today))
        .toList();
    final todayJumps = todayRecords.fold<int>(
      0,
      (total, record) => total + record.jumps,
    );
    final todayCalories = todayRecords.fold<double>(
      0,
      (total, record) => total + record.calories,
    );
    final bestOneMinuteChallenge = widget.records
        .where((record) => record.isOneMinuteChallenge)
        .map((record) => record.jumps)
        .fold<int>(0, math.max);
    final courseSummary = widget.courseSummary;
    final goalProgress = math.min(1.0, todayJumps / _dailyGoal);

    return ScreenScaffold(
      title: '跳跳跳绳',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            key: const Key('daily-goal-card'),
            width: double.infinity,
            padding: EdgeInsets.all(compactDuoLayout ? 14 : 24),
            decoration: BoxDecoration(
              color: AppColors.text,
              borderRadius: BorderRadius.circular(18),
              gradient: const LinearGradient(
                colors: [Color(0xff191c1e), Color(0xff3a2b21)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.12),
                  blurRadius: 24,
                  offset: const Offset(0, 12),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  height: compactDuoLayout ? 16 : 17,
                  child: Text(
                    appLocalized(context, '今日目标'),
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                SizedBox(height: compactDuoLayout ? 2 : 10),
                Text(
                  appLocalized(context, '完成 ${formatInteger(_dailyGoal)} 次跳绳'),
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: compactDuoLayout ? 20 : 28,
                    height: compactDuoLayout ? 1.15 : 1.2,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: compactDuoLayout ? 8 : 24),
                LinearProgressIndicator(
                  value: goalProgress,
                  minHeight: compactDuoLayout ? 6 : 8,
                  color: AppColors.orange,
                  backgroundColor: Colors.white24,
                  borderRadius: BorderRadius.all(Radius.circular(99)),
                ),
                SizedBox(height: compactDuoLayout ? 8 : 18),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        appLocalized(context, '已完成 $todayJumps 次'),
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: compactDuoLayout ? 12 : 14,
                        ),
                      ),
                    ),
                    FilledButton.icon(
                      key: const Key('daily-goal-start-button'),
                      onPressed: () => widget.onStart(
                        const JumpSessionPlan(mode: JumpTrainingMode.free),
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.orange,
                        foregroundColor: Colors.white,
                        fixedSize: Size.fromHeight(compactDuoLayout ? 36 : 48),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      icon: Icon(
                        Icons.videocam_rounded,
                        size: compactDuoLayout ? 18 : 24,
                      ),
                      label: Text(appLocalized(context, '开始跳绳')),
                    ),
                  ],
                ),
              ],
            ),
          ),
          SizedBox(height: compactDuoLayout ? 8 : 18),
          SectionTitle('定时定数', size: compactDuoLayout ? 20 : 24),
          SizedBox(height: compactDuoLayout ? 8 : 12),
          _CompetitiveStartPanel(
            compactDuoLayout: compactDuoLayout,
            onStart: widget.onStart,
            onOpenMotionGame: widget.onOpenMotionGame,
            onOpenPacDotGame: widget.onOpenPacDotGame,
          ),
          const SizedBox(height: 28),
          const SectionTitle('快速训练'),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: MetricCard(
                  key: const Key('one-minute-challenge-card'),
                  icon: Icons.timer_rounded,
                  label: '一分钟挑战',
                  value: '$bestOneMinuteChallenge',
                  unit: '次',
                  onTap: () => widget.onStart(
                    const JumpSessionPlan(
                      mode: JumpTrainingMode.timed,
                      targetDuration: Duration(minutes: 1),
                      isOneMinuteChallenge: true,
                    ),
                  ),
                ),
              ),
              SizedBox(width: 12),
              Expanded(
                child: MetricCard(
                  icon: Icons.local_fire_department_rounded,
                  label: '今日消耗',
                  value: '${todayCalories.round()}',
                  unit: 'kcal',
                ),
              ),
            ],
          ),
          const SizedBox(height: 28),
          const SectionTitle('训练计划'),
          const SizedBox(height: 12),
          PlanCompactCard(
            key: const Key('home-training-plan-card'),
            title: courseSummary?.planName ?? '30 天跳绳渐进计划',
            subtitle: courseSummary == null
                ? '正在读取训练计划'
                : '第 ${courseSummary.nextDay}/${courseSummary.totalDays} 天 · ${courseSummary.dayTitle}',
            progress: courseSummary?.progress ?? 0,
            onTap: widget.onOpenTraining,
          ),
        ],
      ),
    );
  }
}

class _CompetitiveStartPanel extends StatefulWidget {
  const _CompetitiveStartPanel({
    required this.compactDuoLayout,
    required this.onStart,
    this.onOpenMotionGame,
    this.onOpenPacDotGame,
  });

  final bool compactDuoLayout;
  final ValueChanged<JumpSessionPlan> onStart;
  final VoidCallback? onOpenMotionGame;
  final VoidCallback? onOpenPacDotGame;

  @override
  State<_CompetitiveStartPanel> createState() => _CompetitiveStartPanelState();
}

class _CompetitiveStartPanelState extends State<_CompetitiveStartPanel> {
  JumpTrainingMode _mode = JumpTrainingMode.timed;
  int _durationSeconds = 60;
  int _targetJumps = 100;
  int _targetBpm = 120;
  int _restSeconds = 0;
  int _repeatCount = 1;
  bool _isMotionGameSelected = false;

  JumpSessionPlan get _plan {
    return switch (_mode) {
      JumpTrainingMode.timed => JumpSessionPlan(
        mode: _mode,
        targetDuration: Duration(seconds: _durationSeconds),
        restDuration: Duration(seconds: _restSeconds),
        repeatCount: _repeatCount,
      ),
      JumpTrainingMode.targetCount => JumpSessionPlan(
        mode: _mode,
        targetJumps: _targetJumps,
        restDuration: Duration(seconds: _restSeconds),
        repeatCount: _repeatCount,
      ),
      JumpTrainingMode.targetPace => JumpSessionPlan(
        mode: _mode,
        targetDuration: Duration(seconds: _durationSeconds),
        targetBpm: _targetBpm,
        restDuration: Duration(seconds: _restSeconds),
        repeatCount: _repeatCount,
      ),
      JumpTrainingMode.free => const JumpSessionPlan(
        mode: JumpTrainingMode.free,
      ),
    };
  }

  String get _targetLabel {
    return switch (_mode) {
      JumpTrainingMode.timed =>
        '${_durationSeconds ~/ 60}:${_durationSeconds.remainder(60).toString().padLeft(2, '0')}',
      JumpTrainingMode.targetCount => '$_targetJumps 次',
      JumpTrainingMode.targetPace => '$_targetBpm 次/分',
      JumpTrainingMode.free => '自由训练',
    };
  }

  String get _targetHint {
    return switch (_mode) {
      JumpTrainingMode.timed => '完成目标时长后结束',
      JumpTrainingMode.targetCount => '完成目标次数后结束',
      JumpTrainingMode.targetPace => '按目标速度训练',
      JumpTrainingMode.free => '不设目标，随时结束',
    };
  }

  bool get _canAdjust => _mode != JumpTrainingMode.free;

  String get _settingsLabel {
    if (_restSeconds == 0 && _repeatCount == 1) {
      return '+ 休息 / 循环';
    }
    return '休息 $_restSeconds秒 · $_repeatCount 组';
  }

  Future<void> _showTrainingSettings() async {
    if (_mode == JumpTrainingMode.free) return;

    const restOptions = [0, ...TrainingAudioAssets.restSecondValues];
    var draftRestIndex = restOptions.indexOf(_restSeconds);
    var draftRepeatIndex = [1, 2, 3, 4, 5, 10].indexOf(_repeatCount);
    if (draftRestIndex < 0) draftRestIndex = 0;
    if (draftRepeatIndex < 0) draftRepeatIndex = 0;

    final result = await showModalBottomSheet<(int, int)>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            const repeatOptions = [1, 2, 3, 4, 5, 10];
            final bottomInset = MediaQuery.paddingOf(context).bottom;
            return Container(
              key: const Key('training-settings-sheet'),
              padding: EdgeInsets.fromLTRB(20, 20, 20, 16 + bottomInset),
              decoration: const BoxDecoration(
                color: AppColors.panel,
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    appLocalized(context, '调整目标 / 休息'),
                    style: TextStyle(
                      color: AppColors.text,
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    appLocalized(context, '练习多于 1 组时，可设置组间休息时间'),
                    style: TextStyle(color: AppColors.muted, fontSize: 14),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: _TrainingPicker(
                          key: const Key('training-rest-picker'),
                          label: '休息时间',
                          values: restOptions
                              .map((value) => '$value秒')
                              .toList(),
                          index: draftRestIndex,
                          onSelectedItemChanged: (index) {
                            setSheetState(() => draftRestIndex = index);
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _TrainingPicker(
                          key: const Key('training-repeat-picker'),
                          label: '循环次数',
                          values: repeatOptions
                              .map((value) => '$value组')
                              .toList(),
                          index: draftRepeatIndex,
                          onSelectedItemChanged: (index) {
                            setSheetState(() => draftRepeatIndex = index);
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          key: const Key('training-settings-cancel'),
                          onPressed: () => Navigator.of(context).pop(),
                          child: Text(appLocalized(context, '取消')),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton(
                          key: const Key('training-settings-confirm'),
                          onPressed: () => Navigator.of(context).pop((
                            restOptions[draftRestIndex],
                            repeatOptions[draftRepeatIndex],
                          )),
                          child: Text(appLocalized(context, '确定')),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );

    if (!mounted || result == null) return;
    setState(() {
      _restSeconds = result.$1;
      _repeatCount = result.$2;
    });
  }

  void _adjust(int direction) {
    if (!_canAdjust) return;
    setState(() {
      switch (_mode) {
        case JumpTrainingMode.timed:
          final currentIndex = workoutSecondOptions.indexOf(_durationSeconds);
          final nextIndex = (currentIndex + direction).clamp(
            0,
            workoutSecondOptions.length - 1,
          );
          _durationSeconds = workoutSecondOptions[nextIndex];
        case JumpTrainingMode.targetCount:
          final currentIndex = workoutCountOptions.indexOf(_targetJumps);
          final nextIndex = (currentIndex + direction).clamp(
            0,
            workoutCountOptions.length - 1,
          );
          _targetJumps = workoutCountOptions[nextIndex];
        case JumpTrainingMode.targetPace:
          final currentIndex = workoutPaceOptions.indexOf(_targetBpm);
          final nextIndex = (currentIndex + direction).clamp(
            0,
            workoutPaceOptions.length - 1,
          );
          _targetBpm = workoutPaceOptions[nextIndex];
        case JumpTrainingMode.free:
          break;
      }
    });
  }

  Widget _buildMotionGameContent() {
    return Column(
      children: [
        _MotionGameChoiceCard(
          key: const Key('motion-game-choice-pac-dots'),
          selected: true,
          icon: Icons.circle_rounded,
          iconAsset: _fruitGameLogoAsset,
          title: '水果吃吃吃',
          description: '左右移动吃水果，吃得越多分越高',
          onTap: widget.onOpenPacDotGame ?? () {},
        ),
        const SizedBox(height: 14),
        SizedBox(
          width: double.infinity,
          height: 50,
          child: FilledButton.icon(
            key: const Key('motion-game-start-button'),
            onPressed: widget.onOpenPacDotGame,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.orange,
              foregroundColor: Colors.white,
              disabledBackgroundColor: AppColors.line,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            icon: const Icon(Icons.play_arrow_rounded),
            label: Text(
              '进入水果吃吃吃',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    const modes = [
      (mode: JumpTrainingMode.timed, label: '定时', icon: Icons.timer_outlined),
      (
        mode: JumpTrainingMode.targetCount,
        label: '定数',
        icon: Icons.tag_rounded,
      ),
      (
        mode: JumpTrainingMode.targetPace,
        label: '定速',
        icon: Icons.speed_rounded,
      ),
      (
        mode: JumpTrainingMode.free,
        label: '自由',
        icon: Icons.all_inclusive_rounded,
      ),
    ];

    return AppCard(
      radius: 22,
      padding: EdgeInsets.fromLTRB(
        16,
        widget.compactDuoLayout ? 8 : 16,
        16,
        widget.compactDuoLayout ? 8 : 18,
      ),
      child: Column(
        children: [
          _CompetitiveModeSegmentedTab(
            key: const Key('competitive-mode-row'),
            height: widget.compactDuoLayout ? 42 : 52,
            normalSelected: !_isMotionGameSelected,
            onNormalTap: () => setState(() => _isMotionGameSelected = false),
            onMotionTap: () => setState(() => _isMotionGameSelected = true),
          ),
          SizedBox(height: widget.compactDuoLayout ? 6 : 18),
          if (_isMotionGameSelected)
            _buildMotionGameContent()
          else ...[
            Row(
              key: const Key('training-mode-row'),
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (final item in modes)
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(
                        right: item == modes.last ? 0 : 8,
                      ),
                      child: _JumpModeTab(
                        key: Key(
                          'training-mode-${item.mode.name}'
                          '${_mode == item.mode ? '-selected' : ''}',
                        ),
                        compact: widget.compactDuoLayout,
                        label: item.label,
                        icon: item.icon,
                        selected: _mode == item.mode,
                        onTap: () => setState(() => _mode = item.mode),
                      ),
                    ),
                  ),
              ],
            ),
            SizedBox(height: widget.compactDuoLayout ? 8 : 18),
            Row(
              children: [
                _CircularAdjustButton(
                  key: const Key('training-adjust-decrease'),
                  icon: Icons.remove_rounded,
                  compact: widget.compactDuoLayout,
                  onPressed: _canAdjust ? () => _adjust(-1) : null,
                ),
                Expanded(
                  child: SizedBox(
                    height: widget.compactDuoLayout ? 100 : 136,
                    child: Column(
                      children: [
                        SizedBox(
                          height: widget.compactDuoLayout ? 42 : 58,
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 180),
                            layoutBuilder: (currentChild, previousChildren) {
                              return Stack(
                                alignment: Alignment.center,
                                children: [
                                  ...previousChildren,
                                  currentChild ?? const SizedBox.shrink(),
                                ],
                              );
                            },
                            child: FittedBox(
                              key: ValueKey(_targetLabel),
                              fit: BoxFit.scaleDown,
                              child: Text(
                                _targetLabel,
                                textAlign: TextAlign.center,
                                softWrap: false,
                                style: TextStyle(
                                  color: _mode == JumpTrainingMode.free
                                      ? AppColors.muted
                                      : AppColors.text,
                                  fontSize: 54,
                                  height: 1,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 0,
                                ),
                              ),
                            ),
                          ),
                        ),
                        SizedBox(height: widget.compactDuoLayout ? 6 : 14),
                        Text(
                          appLocalized(context, _targetHint),
                          style: TextStyle(
                            color: AppColors.muted.withValues(alpha: 0.8),
                            fontSize: widget.compactDuoLayout ? 12 : 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (_mode != JumpTrainingMode.free) ...[
                          SizedBox(height: widget.compactDuoLayout ? 2 : 8),
                          OutlinedButton.icon(
                            key: const Key('training-rest-repeat-button'),
                            onPressed: _showTrainingSettings,
                            icon: const Icon(Icons.tune_rounded, size: 16),
                            label: Text(appLocalized(context, _settingsLabel)),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.muted,
                              backgroundColor: AppColors.softPanel,
                              side: const BorderSide(color: AppColors.line),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              minimumSize: Size(
                                0,
                                widget.compactDuoLayout ? 28 : 36,
                              ),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              shape: const StadiumBorder(),
                              textStyle: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                _CircularAdjustButton(
                  key: const Key('training-adjust-increase'),
                  icon: Icons.add_rounded,
                  compact: widget.compactDuoLayout,
                  onPressed: _canAdjust ? () => _adjust(1) : null,
                ),
              ],
            ),
            const SizedBox(height: 0),
            TextButton(
              key: const Key('home-start-button'),
              onPressed: () => widget.onStart(_plan),
              style: TextButton.styleFrom(
                padding: EdgeInsets.zero,
                foregroundColor: Colors.white,
                minimumSize: const Size(0, 0),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Container(
                width: widget.compactDuoLayout ? 96 : 116,
                height: widget.compactDuoLayout ? 96 : 116,
                decoration: BoxDecoration(shape: BoxShape.circle),
                child: Center(
                  child: Container(
                    key: const Key('home-start-button-circle'),
                    width: widget.compactDuoLayout ? 90 : 104,
                    height: widget.compactDuoLayout ? 90 : 104,
                    decoration: BoxDecoration(
                      color: AppColors.orange,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: const Color(0xff9cf0f2),
                        width: 3,
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.play_arrow_rounded,
                          size: widget.compactDuoLayout ? 32 : 40,
                        ),
                        SizedBox(height: widget.compactDuoLayout ? 3 : 2),
                        Text(
                          appLocalized(context, '开始跳绳'),
                          style: TextStyle(
                            fontSize: widget.compactDuoLayout ? 16 : 18,
                            height: widget.compactDuoLayout ? 1.1 : null,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _JumpModeTab extends StatelessWidget {
  const _JumpModeTab({
    super.key,
    required this.compact,
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final bool compact;
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        height: compact ? 44 : 58,
        padding: EdgeInsets.symmetric(vertical: compact ? 4 : 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          color: selected
              ? AppColors.orange.withValues(alpha: 0.12)
              : Colors.white.withValues(alpha: 0.001),
          border: Border.all(
            color: selected
                ? AppColors.orange.withValues(alpha: 0.28)
                : AppColors.line,
            width: 1,
          ),
        ),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 76,
                height: 21,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        icon,
                        size: 17,
                        color: selected ? AppColors.orange : AppColors.muted,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        appLocalized(context, label),
                        style: TextStyle(
                          color: selected ? AppColors.orange : AppColors.muted,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SizedBox(height: compact ? 4 : 7),
              AnimatedOpacity(
                duration: const Duration(milliseconds: 180),
                opacity: selected ? 1 : 0,
                child: Container(
                  height: 4,
                  width: 30,
                  decoration: BoxDecoration(
                    color: AppColors.orange,
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CompetitiveModeSegmentedTab extends StatelessWidget {
  const _CompetitiveModeSegmentedTab({
    required this.normalSelected,
    required this.onNormalTap,
    required this.onMotionTap,
    this.height = 52,
    super.key,
  });

  final bool normalSelected;
  final VoidCallback onNormalTap;
  final VoidCallback onMotionTap;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.softPanel,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.line),
      ),
      child: Row(
        children: [
          Expanded(
            child: _buildSegment(
              key: const Key('competitive-mode-normal'),
              label: '跳绳',
              icon: Icons.sports_score_rounded,
              selected: normalSelected,
              onTap: onNormalTap,
            ),
          ),
          Expanded(
            child: _buildSegment(
              key: const Key('competitive-mode-motion'),
              label: '体感游戏',
              icon: Icons.directions_run_rounded,
              selected: !normalSelected,
              onTap: onMotionTap,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSegment({
    required Key key,
    required String label,
    required IconData icon,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: GestureDetector(
        key: key,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          width: double.infinity,
          height: double.infinity,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? AppColors.orange : Colors.transparent,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 17,
                color: selected ? Colors.white : AppColors.muted,
              ),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(
                  color: selected ? Colors.white : AppColors.muted,
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MotionGameChoiceCard extends StatelessWidget {
  const _MotionGameChoiceCard({
    required this.selected,
    required this.icon,
    this.iconAsset,
    required this.title,
    required this.description,
    required this.onTap,
    super.key,
  });

  final bool selected;
  final IconData icon;
  final String? iconAsset;
  final String title;
  final String description;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: selected
                ? AppColors.orange.withValues(alpha: 0.12)
                : AppColors.softPanel,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected ? AppColors.orange : AppColors.line,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  color: selected
                      ? AppColors.orange
                      : AppColors.orange.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: SizedBox(
                  width: 46,
                  height: 46,
                  child: iconAsset == null
                      ? Icon(
                          icon,
                          color: selected ? Colors.white : AppColors.orange,
                        )
                      : ClipRRect(
                          borderRadius: BorderRadius.circular(13),
                          child: Image.asset(
                            iconAsset!,
                            key: const Key('fruit-game-logo'),
                            fit: BoxFit.cover,
                          ),
                        ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: AppColors.text,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      description,
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 12,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                selected
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_off_rounded,
                color: selected ? AppColors.orange : AppColors.muted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CircularAdjustButton extends StatelessWidget {
  const _CircularAdjustButton({
    required this.icon,
    this.compact = false,
    required this.onPressed,
    super.key,
  });

  final IconData icon;
  final bool compact;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: onPressed,
      style: IconButton.styleFrom(
        fixedSize: Size.square(compact ? 44 : 52),
        backgroundColor: AppColors.softPanel,
        foregroundColor: AppColors.muted,
        shape: const CircleBorder(),
      ),
      icon: Icon(icon, size: compact ? 22 : 26),
    );
  }
}

class _TrainingPicker extends StatelessWidget {
  const _TrainingPicker({
    required this.label,
    required this.values,
    required this.index,
    required this.onSelectedItemChanged,
    super.key,
  });

  final String label;
  final List<String> values;
  final int index;
  final ValueChanged<int> onSelectedItemChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          appLocalized(context, label),
          style: const TextStyle(
            color: AppColors.muted,
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 4),
        SizedBox(
          height: 116,
          child: CupertinoPicker(
            itemExtent: 38,
            scrollController: FixedExtentScrollController(initialItem: index),
            onSelectedItemChanged: onSelectedItemChanged,
            children: [
              for (final value in values)
                Center(
                  child: Text(
                    value,
                    style: const TextStyle(
                      color: AppColors.text,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

enum RecordingStatus { idle, initializing, ready, recording, finished, failed }

class CameraPoseFrame {
  const CameraPoseFrame({
    required this.image,
    required this.timestamp,
    required this.generation,
  });

  final CameraImage image;
  final Duration timestamp;
  final int generation;
}

class RecordingSessionState {
  const RecordingSessionState({
    required this.status,
    required this.elapsed,
    required this.jumpState,
    this.poseOverlay,
    this.videoPath,
    this.errorMessage,
  });

  const RecordingSessionState.idle()
    : status = RecordingStatus.idle,
      elapsed = Duration.zero,
      jumpState = const JumpCounterState.initial(),
      poseOverlay = null,
      videoPath = null,
      errorMessage = null;

  final RecordingStatus status;
  final Duration elapsed;
  final JumpCounterState jumpState;
  final PoseOverlayData? poseOverlay;
  final String? videoPath;
  final String? errorMessage;

  RecordingSessionState copyWith({
    RecordingStatus? status,
    Duration? elapsed,
    JumpCounterState? jumpState,
    PoseOverlayData? poseOverlay,
    bool clearPoseOverlay = false,
    String? videoPath,
    String? errorMessage,
  }) {
    return RecordingSessionState(
      status: status ?? this.status,
      elapsed: elapsed ?? this.elapsed,
      jumpState: jumpState ?? this.jumpState,
      poseOverlay: clearPoseOverlay ? null : poseOverlay ?? this.poseOverlay,
      videoPath: videoPath ?? this.videoPath,
      errorMessage: errorMessage ?? this.errorMessage,
    );
  }
}

class PoseOverlayData {
  PoseOverlayData({
    required Map<PoseLandmarkType, Offset> landmarks,
    Map<PoseLandmarkType, double> opacities = const {},
  }) : landmarks = Map<PoseLandmarkType, Offset>.unmodifiable(landmarks),
       opacities = Map<PoseLandmarkType, double>.unmodifiable(opacities);

  /// Landmark coordinates normalized to the camera frame, in the range 0–1.
  final Map<PoseLandmarkType, Offset> landmarks;
  final Map<PoseLandmarkType, double> opacities;

  double opacityFor(PoseLandmarkType type) => opacities[type] ?? 1;
}

abstract class RecordingSession extends ValueNotifier<RecordingSessionState> {
  RecordingSession(super.value);

  Future<void> initialize();

  Future<void> startRecording() async {}

  Future<void> setCountingEnabled(bool enabled);

  Future<void> setActionTitle(String title) async {}

  Future<void> setBackgroundMusicDucked(bool ducked) async {}

  Future<void> stop();

  Future<void> switchCamera();

  Future<void> close();

  Widget buildPreview({bool showPoseOverlay = true});
}

class CameraPoseRecordingSession extends RecordingSession {
  CameraPoseRecordingSession()
    : _poseDetector = PoseDetector(
        options: PoseDetectorOptions(
          model: PoseDetectionModel.accurate,
          mode: PoseDetectionMode.stream,
        ),
      ),
      super(const RecordingSessionState.idle());

  final JumpCounter _counter = JumpCounter(requireFullBodyForCounting: true);
  final UnifiedJumpCounter _unifiedCounter = UnifiedJumpCounter();
  final UnifiedJumpCounter _visualRawCounter = UnifiedJumpCounter();
  final VisualStillnessGate _visualStillness = VisualStillnessGate();
  final _alternatingFrames = AlternatingFrameBuffer<CameraPoseFrame>();
  final _visualHops = VisualHopTracker();
  bool _visualStillnessFailed = false;
  String? _lastVisualStillnessPolicy;
  final BackgroundMotionShadow _backgroundShadow = BackgroundMotionShadow();
  final List<String> _backgroundShadowRows = [];
  bool? _lastBackgroundBlocked;
  int _lastShadowSequence = 0;
  int _lastShadowCount = 0;
  bool _backgroundShadowFailed = false;
  bool _backgroundShadowCountingEnabled = false;
  Duration? _lastBackgroundShadowDiagnosticAt;
  Duration? _lastBackgroundShadowMissingAt;
  int _lastUnifiedSequence = -1;
  int _lastBilateralRevision = -1;
  Duration? _lastUnifiedDiagnosticAt;
  static const bool _useLegacyJumpCounter = bool.fromEnvironment(
    'USE_LEGACY_JUMP_COUNTER',
    defaultValue: false,
  );
  JumpCounterState get _activeJumpState =>
      _useLegacyJumpCounter ? _counter.state : _unifiedCounter.state;
  final ExerciseCounter _jumpingJackCounter = ExerciseCounter(
    ExerciseMotion.jumpingJack,
  );
  final ExerciseCounter _highKneesCounter = ExerciseCounter(
    ExerciseMotion.highKnees,
  );
  final ExerciseCounter _kickbackCounter = ExerciseCounter(
    ExerciseMotion.kickback,
  );
  String _actionTitle = '跳绳';
  int _completedActionCount = 0;
  final PoseDetector _poseDetector;
  PoseDetector? _baseDetector;
  var _poseBudget = PoseInferenceBudget();
  final PoseOverlaySmoother _poseOverlaySmoother = PoseOverlaySmoother();
  final MotionStabilityService _motionService = MotionStabilityService();
  final AudioPlayer _jumpSoundPlayer = AudioPlayer();
  Future<void>? _jumpSoundReady;
  int _feedbackRequest = 0;
  final AudioPlayer _backgroundMusicPlayer = AudioPlayer();

  static const double _jumpFeedbackVolume = 0.72;
  static const double _backgroundMusicVolume = 0.14;
  static const double _duckedBackgroundMusicVolume = 0.035;

  CameraController? _controller;
  List<CameraDescription> _cameras = const [];
  int _cameraIndex = 0;
  Timer? _timer;
  Timer? _poseHealthTimer;
  DateTime? _startedAt;
  DateTime? _lastIngressAt;
  DateTime? _lastInferenceBeginAt;
  DateTime? _lastInferenceEndAt;
  DateTime? _lastIngressLogAt;
  DateTime? _lastInferenceBoundaryLogAt;
  Stopwatch? _frameClock;
  CameraPoseFrame? _pendingPoseFrame;
  int _frameGeneration = 0;
  int _lastPerformanceBucket = -1;
  int _framesReceived = 0;
  int _framesOverwritten = 0;
  int _framesProcessed = 0;
  int _inputImageRejected = 0;
  int _inferenceStarted = 0;
  int _inferenceCompleted = 0;
  int _inferenceErrors = 0;
  int _inferenceInFlight = 0;
  String? _lastInputRejectReason;
  bool _isProcessingFrame = false;
  bool _isStopping = false;
  bool _isDisposed = false;
  Future<void>? _stopFuture;
  Future<void>? _cameraSwitchFuture;

  @override
  Future<void> initialize() async {
    if (_isDisposed) return;

    debugPrint(
      '[JumpDiagConfig] version=20261223-per-event1 enabled=$_jumpDiagnosticLogs '
      'active=${_useLegacyJumpCounter ? "legacy" : "unified"} '
      'JumpDecisionAndJumpSamples=legacyShadow UnifiedJump=unified '
      'backgroundShadow=$_backgroundShadowEnabled '
      'debug=$kDebugMode profile=$kProfileMode release=$kReleaseMode',
    );
    value = value.copyWith(status: RecordingStatus.initializing);

    try {
      if (!Platform.isIOS) {
        throw StateError('当前版本只支持 iOS 录制计数');
      }

      final discoveredCameras = await availableCameras();
      // iOS may expose multiple physical lenses (wide, ultra-wide, telephoto)
      // with the same lens direction. Keep one stable camera per direction so
      // repeated taps can only alternate between back and front cameras.
      _cameras = [
        for (final direction in [
          CameraLensDirection.back,
          CameraLensDirection.front,
        ])
          ...discoveredCameras
              .where((camera) => camera.lensDirection == direction)
              .take(1),
      ];
      if (_cameras.isEmpty) {
        throw StateError('未找到可用摄像头');
      }

      final camera = _cameras.firstWhere(
        (camera) => camera.lensDirection == CameraLensDirection.back,
        orElse: () => _cameras.first,
      );
      _cameraIndex = _cameras.indexOf(camera);

      final controller = _createCameraController(camera);
      _controller = controller;

      _counter.reset();
      _unifiedCounter.reset();
      _visualRawCounter.reset();
      _visualStillness.reset();
      _visualStillnessFailed = false;
      _backgroundShadow.reset();
      _resetExerciseCounters();
      _completedActionCount = 0;
      _counter.setCountingEnabled(false);
      _unifiedCounter.setCountingEnabled(false);
      _visualRawCounter.setCountingEnabled(false);
      _backgroundShadow.setCountingEnabled(false);
      _backgroundShadowCountingEnabled = false;
      await _motionService.start(_handleMotionState);
      await controller.initialize();
      _frameClock = Stopwatch()..start();
      await controller.startImageStream(_processFrame);
      _startPoseHealthWatchdog();

      value = value.copyWith(
        status: RecordingStatus.ready,
        elapsed: Duration.zero,
        jumpState: _activeJumpState,
      );
    } catch (error) {
      value = value.copyWith(
        status: RecordingStatus.failed,
        errorMessage: error.toString(),
      );
    }
  }

  @override
  Future<void> startRecording() async {
    final cameraSwitchFuture = _cameraSwitchFuture;
    if (cameraSwitchFuture != null) {
      await cameraSwitchFuture;
    }

    final controller = _controller;
    if (controller == null || _isStopping || _isDisposed) return;

    try {
      if (controller.value.isStreamingImages) {
        await controller.stopImageStream();
      }
      _counter.reset();
      _unifiedCounter.reset();
      _visualRawCounter.reset();
      _backgroundShadow.reset();
      _resetExerciseCounters();
      _completedActionCount = 0;
      _counter.setCountingEnabled(false);
      _unifiedCounter.setCountingEnabled(false);
      _visualRawCounter.setCountingEnabled(false);
      _backgroundShadow.setCountingEnabled(false);
      _backgroundShadowCountingEnabled = false;
      _resetPoseFramePipeline(restartClock: true);
      await controller.startVideoRecording(onAvailable: _processFrame);
      await _startBackgroundMusic();
      _jumpSoundReady = _prepareJumpSound();

      _startedAt = DateTime.now();
      debugPrint(
        '[RecordingSync] phase=started wall=${_startedAt!.toIso8601String()} '
        'captureMs=${_frameClock?.elapsedMilliseconds ?? -1} '
        'note=log_capture_clock_not_source_video_clock',
      );
      _startElapsedTimer();
      value = value.copyWith(
        status: RecordingStatus.recording,
        elapsed: Duration.zero,
        jumpState: _activeJumpState,
      );
    } catch (error) {
      value = value.copyWith(
        status: RecordingStatus.failed,
        errorMessage: error.toString(),
      );
    }
  }

  @override
  Future<void> stop() => _stopFuture ??= _stopSession();

  Future<void> _stopSession() async {
    if (_isStopping) return;
    _isStopping = true;
    final stopFrameMs = _frameClock?.elapsed.inMilliseconds;
    if (kDebugMode) {
      debugPrint(
        '[RecordingStop] phase=request wall=${DateTime.now().toIso8601String()} '
        'captureMs=${stopFrameMs ?? "-"} jumps=${value.jumpState.totalJumps} '
        'received=$_framesReceived processed=$_framesProcessed '
        'overwritten=$_framesOverwritten inFlight=$_inferenceInFlight '
        'traceSuppressed=${_jumpTraceGate.suppressed}',
      );
    }
    _timer?.cancel();
    _stopPoseHealthWatchdog();
    _resetPoseFramePipeline();

    try {
      final controller = _controller;
      String? path;
      await _backgroundMusicPlayer.stop();
      if (controller != null && controller.value.isStreamingImages) {
        await controller.stopImageStream();
      }
      if (controller != null && controller.value.isRecordingVideo) {
        final file = await controller.stopVideoRecording();
        path = file.path;
      }

      value = value.copyWith(status: RecordingStatus.finished, videoPath: path);
      if (kDebugMode) {
        debugPrint(
          '[RecordingStop] phase=finished wall=${DateTime.now().toIso8601String()} '
          'captureMs=${stopFrameMs ?? "-"} jumps=${value.jumpState.totalJumps}',
        );
      }
    } catch (error) {
      if (kDebugMode) {
        debugPrint(
          '[RecordingStop] phase=error wall=${DateTime.now().toIso8601String()} error=$error',
        );
      }
      value = value.copyWith(
        status: RecordingStatus.failed,
        errorMessage: error.toString(),
      );
    }
  }

  @override
  Future<void> setCountingEnabled(bool enabled) async {
    _counter.setCountingEnabled(enabled);
    _alternatingFrames.reset();
    _visualHops.reset();
    _unifiedCounter.setCountingEnabled(enabled);
    if (_backgroundShadowEnabled) _visualRawCounter.setCountingEnabled(enabled);
    if (_backgroundShadowEnabled) _backgroundShadow.setCountingEnabled(enabled);
    _backgroundShadowCountingEnabled = enabled;
    _jumpingJackCounter.setCountingEnabled(enabled);
    _highKneesCounter.setCountingEnabled(enabled);
    _kickbackCounter.setCountingEnabled(enabled);
  }

  void _startElapsedTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      final startedAt = _startedAt;
      if (startedAt == null || _isDisposed) return;
      value = value.copyWith(elapsed: DateTime.now().difference(startedAt));
    });
  }

  @override
  Future<void> setActionTitle(String title) async {
    if (_actionTitle == title) return;
    _flushBackgroundShadowRows();
    _completedActionCount = value.jumpState.totalJumps;
    _actionTitle = title;
    _activeExerciseCounter?.reset();
    _counter.reset();
    _unifiedCounter.reset();
    _visualRawCounter.reset();
    _visualStillness.reset();
    _backgroundShadow.reset();
  }

  ExerciseCounter? get _activeExerciseCounter => switch (_actionTitle) {
    '开合跳' => _jumpingJackCounter,
    '高抬腿' => _highKneesCounter,
    '后踢腿' => _kickbackCounter,
    _ => null,
  };

  void _resetExerciseCounters() {
    _jumpingJackCounter.reset();
    _highKneesCounter.reset();
    _kickbackCounter.reset();
  }

  @override
  Future<void> setBackgroundMusicDucked(bool ducked) async {
    if (_isStopping || _isDisposed) return;
    try {
      await _backgroundMusicPlayer.setVolume(
        ducked ? _duckedBackgroundMusicVolume : _backgroundMusicVolume,
      );
    } on Exception {
      // Music volume changes must never interrupt a spoken training cue.
    }
  }

  @override
  Future<void> switchCamera() async {
    final activeSwitch = _cameraSwitchFuture;
    if (activeSwitch != null) {
      await activeSwitch;
      return;
    }

    final switchFuture = _switchCameraInternal();
    _cameraSwitchFuture = switchFuture;
    try {
      await switchFuture;
    } finally {
      if (identical(_cameraSwitchFuture, switchFuture)) {
        _cameraSwitchFuture = null;
      }
    }
  }

  Future<void> _switchCameraInternal() async {
    final controller = _controller;
    if (controller == null ||
        _cameras.length < 2 ||
        _isStopping ||
        _isDisposed) {
      return;
    }

    final nextIndex = (_cameraIndex + 1) % _cameras.length;
    final nextCamera = _cameras[nextIndex];
    _poseOverlaySmoother.reset();
    value = value.copyWith(clearPoseOverlay: true);

    try {
      // Use the camera plugin's native input switch. No zoom or focus API is
      // involved. Image detection is paused only while a non-recording
      // preview is being reconfigured.
      final wasStreamingImages =
          controller.value.isStreamingImages &&
          !controller.value.isRecordingVideo;
      if (wasStreamingImages) {
        await controller.stopImageStream();
      }
      await controller.setDescription(nextCamera);
      _backgroundShadow.resetTracking();
      if (_backgroundShadowEnabled) {
        _flushBackgroundShadowRows();
        debugPrint(
          '[BackgroundShadowReset] reason=camera_switch '
          'generation=$_frameGeneration '
          'ts=${_frameClock?.elapsedMilliseconds ?? -1}',
        );
      }
      _visualStillness.reset();
      if (wasStreamingImages) {
        await controller.startImageStream(_processFrame);
      }
      _cameraIndex = nextIndex;
    } catch (error) {
      value = value.copyWith(
        status: RecordingStatus.failed,
        errorMessage: error.toString(),
      );
    }
  }

  @override
  Widget buildPreview({bool showPoseOverlay = true}) {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) {
      return const ColoredBox(color: Color(0xff07090a));
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final surfaceWidth = constraints.maxWidth;
        final surfaceHeight = constraints.maxHeight;
        if (!surfaceWidth.isFinite ||
            !surfaceHeight.isFinite ||
            surfaceWidth <= 0 ||
            surfaceHeight <= 0) {
          return const ColoredBox(color: Color(0xff07090a));
        }

        final cameraAspectRatio = controller.value.aspectRatio;
        final previewAspectRatio = cameraAspectRatio > 0
            ? 1 / cameraAspectRatio
            : 9 / 16;
        // Fill the whole surface while preserving the camera image ratio.
        // BoxFit.cover crops the excess edges; it never stretches the person.
        final previewWidth = surfaceWidth;
        final previewHeight = previewWidth / previewAspectRatio;

        return ClipRect(
          child: ColoredBox(
            color: const Color(0xff07090a),
            child: FittedBox(
              fit: BoxFit.cover,
              alignment: Alignment.center,
              child: SizedBox(
                width: previewWidth,
                height: previewHeight,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    buildNonMirroredCameraPreview(controller),
                    PoseOverlayLayer(
                      show: showPoseOverlay,
                      poseOverlay: value.poseOverlay,
                      mirrorX:
                          controller.description.lensDirection ==
                          CameraLensDirection.front,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  CameraController _createCameraController(CameraDescription camera) {
    return CameraController(
      camera,
      ResolutionPreset.medium,
      enableAudio: false,
      fps: 30,
      imageFormatGroup: ImageFormatGroup.bgra8888,
    );
  }

  void _processFrame(CameraImage image) {
    if (_isStopping || _isDisposed) return;

    final ingressAt = DateTime.now();
    final frame = CameraPoseFrame(
      image: image,
      // Capture time must be recorded before pose inference. Using the
      // completion time compresses or stretches motion when inference latency
      // varies from frame to frame.
      timestamp: _frameClock?.elapsed ?? Duration.zero,
      generation: _frameGeneration,
    );
    if (_actionTitle == '跳绳' &&
        !_useLegacyJumpCounter &&
        _unifiedCounter.wantsVisualHops &&
        image.planes.isNotEmpty &&
        image.format.group == ImageFormatGroup.bgra8888) {
      final plane = image.planes.first;
      _visualHops.capture(
        frame.timestamp,
        plane.bytes,
        image.width,
        image.height,
        plane.bytesPerRow,
      );
    }
    final region = _unifiedCounter.alternatingRegion;
    if (region != null &&
        _actionTitle == '跳绳' &&
        !_useLegacyJumpCounter &&
        !_visualStillnessFailed &&
        !_backgroundShadowFailed &&
        image.format.group == ImageFormatGroup.bgra8888 &&
        image.planes.isNotEmpty) {
      final plane = image.planes.first;
      _alternatingFrames.observe(
        frame,
        frame.timestamp,
        plane.bytes,
        image.width,
        image.height,
        plane.bytesPerRow,
        region.x,
        region.feet,
        region.span,
      );
    } else {
      _alternatingFrames.reset();
    }
    _framesReceived++;
    final overwritten = _pendingPoseFrame != null;
    if (overwritten) _framesOverwritten++;
    _pendingPoseFrame = frame;
    _lastIngressAt = ingressAt;
    _logPoseIngress(image, ingressAt, overwritten: overwritten);
    if (_isProcessingFrame) return;
    unawaited(_drainPoseFrames());
  }

  void _logPoseIngress(
    CameraImage image,
    DateTime timestamp, {
    required bool overwritten,
  }) {
    if (!kDebugMode || !_verbosePoseLogs) return;
    final previous = _lastIngressLogAt;
    if (previous != null &&
        timestamp.difference(previous) < const Duration(milliseconds: 500)) {
      return;
    }
    _lastIngressLogAt = timestamp;
    debugPrint(
      '[PoseIngress] received=$_framesReceived '
      'processed=$_framesProcessed overwritten=$_framesOverwritten '
      'overwrittenNow=$overwritten pending=${_pendingPoseFrame != null} '
      'inFlight=$_inferenceInFlight '
      'image=${image.width}x${image.height} '
      'formatRaw=${image.format.raw} planes=${image.planes.length} '
      'bytes=${image.planes.fold<int>(0, (sum, plane) => sum + plane.bytes.length)} '
      'cameraStreaming=${_controller?.value.isStreamingImages ?? false} '
      'videoRecording=${_controller?.value.isRecordingVideo ?? false}',
    );
  }

  void _startPoseHealthWatchdog() {
    _poseHealthTimer?.cancel();
    _poseHealthTimer = Timer.periodic(const Duration(milliseconds: 500), (_) {
      _logPoseHealth();
    });
  }

  void _stopPoseHealthWatchdog() {
    _poseHealthTimer?.cancel();
    _poseHealthTimer = null;
  }

  void _logPoseHealth() {
    if (!_jumpDiagnosticLogs || _isDisposed || _isStopping) return;
    final status = value.status;
    if (status != RecordingStatus.ready &&
        status != RecordingStatus.recording) {
      return;
    }
    final now = DateTime.now();
    debugPrint(
      '[PoseHealth] status=${status.name} '
      'received=$_framesReceived processed=$_framesProcessed '
      'overwritten=$_framesOverwritten pending=${_pendingPoseFrame != null} '
      'inFlight=$_inferenceInFlight started=$_inferenceStarted '
      'completed=$_inferenceCompleted errors=$_inferenceErrors '
      'inputRejected=$_inputImageRejected '
      'lastIngressAgo=${_wallClockAge(now, _lastIngressAt)} '
      'lastInferenceBeginAgo=${_wallClockAge(now, _lastInferenceBeginAt)} '
      'lastInferenceEndAgo=${_wallClockAge(now, _lastInferenceEndAt)} '
      'counter=${_activeExerciseCounter == null ? "jump" : "exercise"} '
      'lastReject=${_lastInputRejectReason ?? '-'} '
      'cameraStreaming=${_controller?.value.isStreamingImages ?? false} '
      'videoRecording=${_controller?.value.isRecordingVideo ?? false}',
    );
  }

  String _wallClockAge(DateTime now, DateTime? timestamp) {
    if (timestamp == null) return '-';
    return '${math.max(0, now.difference(timestamp).inMilliseconds)}ms';
  }

  Future<void> _drainPoseFrames() async {
    if (_isProcessingFrame) return;
    _isProcessingFrame = true;

    try {
      while (!_isStopping && !_isDisposed) {
        final frame = _pendingPoseFrame;
        _pendingPoseFrame = null;
        if (frame == null) break;
        final extra = _alternatingFrames.take(frame.timestamp);
        for (final key in extra) {
          if (_isStopping ||
              _isDisposed ||
              key.generation != _frameGeneration ||
              _unifiedCounter.alternatingRegion == null ||
              _backgroundShadowFailed ||
              _visualStillnessFailed) {
            break;
          }
          _framesProcessed++;
          if (_framesOverwritten > 0) _framesOverwritten--;
          await _processPoseFrame(key);
        }
        if (_isStopping ||
            _isDisposed ||
            frame.generation != _frameGeneration) {
          break;
        }
        // Avoid another recovery batch if inference itself stays overloaded.
        if (extra.isNotEmpty) _alternatingFrames.reset();
        _framesProcessed++;
        await _processPoseFrame(frame);
      }
    } finally {
      _isProcessingFrame = false;
      // A camera callback can arrive after the loop observes an empty slot.
      // Start one more drain without creating concurrent detector calls.
      if (_pendingPoseFrame != null && !_isStopping && !_isDisposed) {
        unawaited(_drainPoseFrames());
      }
    }
  }

  Future<void> _processPoseFrame(CameraPoseFrame frame) async {
    final image = frame.image;
    final receivedAtStart = _framesReceived;
    final inferenceStartedAt = DateTime.now();
    final inferenceClock = Stopwatch()..start();
    var inferenceSlotReleased = false;
    _inferenceStarted++;
    _inferenceInFlight++;
    _lastInferenceBeginAt = inferenceStartedAt;
    _logPoseInferenceBoundary(
      phase: 'begin',
      frame: frame,
      elapsed: Duration.zero,
    );
    try {
      final inputImage = _inputImageFromCameraImage(image);
      if (inputImage == null) {
        _poseOverlaySmoother.reset();
        if (value.poseOverlay != null) {
          value = value.copyWith(clearPoseOverlay: true);
        }
        inferenceClock.stop();
        _inferenceInFlight = math.max(0, _inferenceInFlight - 1);
        inferenceSlotReleased = true;
        _logPoseInferenceBoundary(
          phase: 'input_rejected',
          frame: frame,
          elapsed: inferenceClock.elapsed,
          reason: _lastInputRejectReason,
        );
        return;
      }

      final budget = _poseBudget;
      final useBase = _actionTitle == '跳绳' && budget.useBase;
      final detector = useBase
          ? (_baseDetector ??= PoseDetector(options: PoseDetectorOptions()))
          : _poseDetector;
      final List<Pose> poses;
      try {
        poses = await detector.processImage(inputImage);
      } catch (_) {
        if (useBase) budget.rejectBase();
        rethrow;
      }
      if (_isStopping || _isDisposed || frame.generation != _frameGeneration) {
        return;
      }
      inferenceClock.stop();
      _inferenceInFlight = math.max(0, _inferenceInFlight - 1);
      inferenceSlotReleased = true;
      _inferenceCompleted++;
      if (_actionTitle == '跳绳') {
        budget.observe(frame.timestamp, inferenceClock.elapsed);
        if (kDebugMode && !useBase && budget.useBase) {
          debugPrint(
            '[PosePerformance] switch=base ts=${frame.timestamp.inMilliseconds} '
            'fps=${budget.fps.toStringAsFixed(1)} meanMs=${budget.meanMs}',
          );
        }
      }
      if (kDebugMode &&
          frame.timestamp.inSeconds ~/ 10 != _lastPerformanceBucket) {
        _lastPerformanceBucket = frame.timestamp.inSeconds ~/ 10;
        debugPrint(
          '[PosePerformance] ts=${frame.timestamp.inMilliseconds} '
          'model=${detector.options.model.name} fps=${budget.fps.toStringAsFixed(1)} '
          'meanMs=${budget.meanMs} thermal=${_motionService.thermalState} received=$_framesReceived '
          'processed=$_framesProcessed overwritten=$_framesOverwritten',
        );
      }
      _lastInferenceEndAt = DateTime.now();
      _logPoseInferenceBoundary(
        phase: 'end',
        reason: kDebugMode && inferenceClock.elapsedMilliseconds >= 180
            ? 'ingressDuringInference=${_framesReceived - receivedAtStart} '
                  'pending=${_pendingPoseFrame != null} model=${detector.options.model.name} '
                  'thermal=${_motionService.thermalState}'
            : null,
        frame: frame,
        elapsed: inferenceClock.elapsed,
        poses: poses.length,
      );
      final currentTimestamp = _frameClock?.elapsed ?? frame.timestamp;
      final captureAge = currentTimestamp - frame.timestamp;
      final poseOverlay = _poseOverlayFromPoses(
        poses,
        image.width,
        image.height,
      );
      final sample = _sampleFromPoses(
        poses,
        image.width,
        image.height,
        timestamp: frame.timestamp,
      );
      if (sample == null) {
        final active = _activeExerciseCounter;
        if (active == null) {
          _counter.invalidatePose();
          _unifiedCounter.invalidatePose();
          _visualStillness.reset();
          if (_backgroundShadowEnabled) {
            _visualRawCounter.invalidatePose();
            _backgroundShadow.invalidatePose();
            _logBackgroundShadowMissing(frame.timestamp);
          }
        } else {
          active.invalidatePose();
        }
        final rawState = active?.state ?? _activeJumpState;
        final renderedPoseOverlay = _smoothPoseOverlay(
          poseOverlay,
          frame.timestamp,
        );
        _logPoseDiagnostics(
          poses,
          null,
          active?.state ?? _counter.state,
          counter: _counter,
          frameTimestamp: frame.timestamp,
          imageWidth: image.width,
          imageHeight: image.height,
          inferenceLatency: inferenceClock.elapsed,
          captureAge: captureAge.isNegative ? Duration.zero : captureAge,
        );
        value = value.copyWith(
          jumpState: rawState.copyWith(
            totalJumps: _completedActionCount + rawState.totalJumps,
          ),
          poseOverlay: renderedPoseOverlay,
          clearPoseOverlay: renderedPoseOverlay == null,
        );
        return;
      }

      final active = _activeExerciseCounter;
      final JumpCounterState rawState;
      if (active == null) {
        if (_useLegacyJumpCounter || _jumpDiagnosticLogs) {
          _counter.update(sample);
        }
        if (_backgroundShadowEnabled) _visualRawCounter.update(sample);
        var visualBlocked = false;
        final visualClock = Stopwatch()..start();
        if (!_visualStillnessFailed) {
          try {
            final plane = image.planes.first;
            visualBlocked = _visualStillness.update(
              bgra: plane.bytes,
              width: image.width,
              height: image.height,
              bytesPerRow: plane.bytesPerRow,
              sample: sample,
            );
          } catch (error, stack) {
            _visualStillnessFailed = true;
            _visualStillness.reset();
            debugPrint(
              '[VisualStillnessError] ts=${frame.timestamp.inMilliseconds} '
              'error=$error stack=$stack',
            );
          }
        }
        visualClock.stop();
        _updateWithSceneMotion(
          frame,
          sample,
          inferenceClock.elapsed,
          visualBlocked: visualBlocked,
          visualTime: visualClock.elapsed,
        );
        rawState = _activeJumpState;
        final lastUnifiedLog = _lastUnifiedDiagnosticAt;
        final unifiedLogDue =
            lastUnifiedLog == null ||
            frame.timestamp < lastUnifiedLog ||
            frame.timestamp - lastUnifiedLog >=
                const Duration(milliseconds: 500);
        if (_jumpDiagnosticLogs &&
            (_lastUnifiedSequence != _unifiedCounter.sequence ||
                _lastBilateralRevision != _unifiedCounter.bilateralRevision ||
                unifiedLogDue)) {
          _lastUnifiedSequence = _unifiedCounter.sequence;
          _lastBilateralRevision = _unifiedCounter.bilateralRevision;
          _lastUnifiedDiagnosticAt = frame.timestamp;
          debugPrint(
            '[UnifiedJump] ts=${frame.timestamp.inMilliseconds} '
            'active=${_useLegacyJumpCounter ? "legacy" : "unified"} '
            'legacyCount=${_counter.state.totalJumps} '
            '${_unifiedCounter.diagnostics}',
          );
        }
      } else {
        rawState = active.update(sample);
      }
      final jumpState = rawState.copyWith(
        totalJumps: _completedActionCount + rawState.totalJumps,
      );
      final renderedPoseOverlay = _smoothPoseOverlay(
        poseOverlay,
        frame.timestamp,
      );
      final counted = jumpState.totalJumps > value.jumpState.totalJumps;
      // Publish the confirmed count before dispatching audio or diagnostics.
      value = value.copyWith(
        jumpState: jumpState,
        poseOverlay: renderedPoseOverlay,
        clearPoseOverlay: renderedPoseOverlay == null,
      );
      if (counted) unawaited(_playJumpSound());
      _logPoseDiagnostics(
        poses,
        sample,
        active == null ? _counter.state : jumpState,
        counter: _counter,
        frameTimestamp: frame.timestamp,
        imageWidth: image.width,
        imageHeight: image.height,
        inferenceLatency: inferenceClock.elapsed,
        captureAge: captureAge.isNegative ? Duration.zero : captureAge,
      );
    } catch (error) {
      if (_isStopping || _isDisposed || frame.generation != _frameGeneration) {
        return;
      }
      inferenceClock.stop();
      if (!inferenceSlotReleased) {
        _inferenceInFlight = math.max(0, _inferenceInFlight - 1);
        _inferenceErrors++;
        _lastInferenceEndAt = DateTime.now();
        _logPoseInferenceBoundary(
          phase: 'error',
          frame: frame,
          elapsed: inferenceClock.elapsed,
          reason: error.toString(),
          force: true,
        );
      }
      if (kDebugMode) {
        debugPrint(
          '[PoseError] frameTs=${frame.timestamp.inMilliseconds}ms '
          'infer=${inferenceClock.elapsedMilliseconds}ms error=$error',
        );
      }
      final active = _activeExerciseCounter;
      if (active == null) {
        _counter.invalidatePose();
        _unifiedCounter.invalidatePose();
      } else {
        active.invalidatePose();
      }
      final rawState = active?.state ?? _activeJumpState;
      value = value.copyWith(
        jumpState: rawState.copyWith(
          totalJumps: _completedActionCount + rawState.totalJumps,
        ),
        clearPoseOverlay: true,
      );
      _poseOverlaySmoother.reset();
    }
  }

  void _logPoseInferenceBoundary({
    required String phase,
    required CameraPoseFrame frame,
    required Duration elapsed,
    int? poses,
    String? reason,
    bool force = false,
  }) {
    if (!kDebugMode) return;
    final anomaly =
        force ||
        phase == 'input_rejected' ||
        phase == 'error' ||
        elapsed >= const Duration(milliseconds: 180);
    if (!_verbosePoseLogs && !anomaly) return;
    final now = DateTime.now();
    final previous = _lastInferenceBoundaryLogAt;
    if (!anomaly &&
        previous != null &&
        now.difference(previous) < const Duration(milliseconds: 500)) {
      return;
    }
    _lastInferenceBoundaryLogAt = now;
    debugPrint(
      '[PoseInference] phase=$phase '
      'frameTs=${frame.timestamp.inMilliseconds}ms '
      'generation=${frame.generation} '
      'elapsed=${elapsed.inMilliseconds}ms '
      'poses=${poses ?? '-'} '
      'inFlight=$_inferenceInFlight '
      'received=$_framesReceived processed=$_framesProcessed '
      'overwritten=$_framesOverwritten '
      'reason=${reason ?? '-'}',
    );
  }

  void _resetPoseFramePipeline({bool restartClock = false}) {
    _flushJumpSamples();
    _flushBackgroundShadowRows();
    _visualStillness.reset();
    _visualStillnessFailed = false;
    _lastVisualStillnessPolicy = null;
    _backgroundShadow.resetTracking();
    _lastBackgroundBlocked = null;
    _lastShadowSequence = 0;
    _lastShadowCount = 0;
    _backgroundShadowFailed = false;
    _lastBackgroundShadowDiagnosticAt = null;
    _lastBackgroundShadowMissingAt = null;
    _poseOverlaySmoother.reset();
    _alternatingFrames.reset();
    _visualHops.reset();
    _frameGeneration++;
    _poseBudget = PoseInferenceBudget();
    _lastPerformanceBucket = -1;
    _pendingPoseFrame = null;
    _frameClock?.stop();
    _frameClock = restartClock ? (Stopwatch()..start()) : null;
    _framesReceived = 0;
    _framesOverwritten = 0;
    _framesProcessed = 0;
    _inputImageRejected = 0;
    _inferenceStarted = 0;
    _inferenceCompleted = 0;
    _inferenceErrors = 0;
    _inferenceInFlight = 0;
    _lastIngressAt = null;
    _lastInferenceBeginAt = null;
    _lastInferenceEndAt = null;
    _lastIngressLogAt = null;
    _lastInferenceBoundaryLogAt = null;
    _lastInputRejectReason = null;
    _lastPoseDiagnosticAt = null;
    _lastDiagnosticCount = -1;
    _lastLoggedDecision = null;
    _lastLoggedGuarded = null;
    _lastLoggedActivity = null;
    _jumpTraceGate.reset();
    _lastLoggedFootCycleSequence = 0;
    _lastLoggedCandidateSequence = 0;
    _lastJumpGuardDiagnostic = null;
    _lastJumpSampleAt = null;
  }

  Future<void> _prepareJumpSound() async {
    try {
      await _jumpSoundPlayer.setReleaseMode(ReleaseMode.stop);
      if (_isStopping || _isDisposed) return;
      await _jumpSoundPlayer.setVolume(_jumpFeedbackVolume);
      if (_isStopping || _isDisposed) return;
      await _jumpSoundPlayer.setSource(AssetSource(TrainingAudioAssets.jump));
    } catch (error) {
      _jumpSoundReady = null;
      if (kDebugMode) debugPrint('[JumpSound] preload failed: $error');
    }
  }

  Future<void> _playJumpSound() async {
    if (_isStopping || _isDisposed) return;
    final request = ++_feedbackRequest;
    bool cancelled() =>
        _isStopping || _isDisposed || request != _feedbackRequest;
    try {
      await _jumpSoundReady;
      if (cancelled()) return;
      if (_jumpSoundReady == null) {
        await _jumpSoundPlayer.play(
          AssetSource(TrainingAudioAssets.jump),
          volume: _jumpFeedbackVolume,
        );
        return;
      }
      if (_jumpSoundPlayer.state == PlayerState.playing) {
        await _jumpSoundPlayer.stop();
      }
      if (!cancelled()) await _jumpSoundPlayer.resume();
    } catch (error) {
      _jumpSoundReady = null;
      if (kDebugMode) debugPrint('[JumpSound] playback failed: $error');
    }
  }

  Future<void> _startBackgroundMusic() async {
    await _backgroundMusicPlayer.setReleaseMode(ReleaseMode.loop);
    await _backgroundMusicPlayer.play(
      AssetSource(TrainingAudioAssets.backgroundMusic),
      volume: _backgroundMusicVolume,
    );
  }

  final JumpTraceGate _jumpTraceGate = JumpTraceGate();
  int _lastLoggedFootCycleSequence = 0;
  int _lastLoggedCandidateSequence = 0;
  String? _lastJumpGuardDiagnostic;
  final List<String> _jumpSamples = [];
  Duration? _lastJumpSampleAt;

  void _flushJumpSamples() {
    if (_jumpSamples.isEmpty) return;
    debugPrint(
      '[JumpSamples] columns=ts,dt,count,lf,rf,la,ra,lk,rk,hip,head,shoulder,leftShoulderX,rightShoulderX,span,offset,reliable,full,guard rows=${_jumpSamples.join(";")}',
    );
    _jumpSamples.clear();
  }

  void _flushBackgroundShadowRows() {
    if (_backgroundShadowRows.isEmpty) return;
    if (!_jumpDiagnosticLogs) {
      debugPrint(
        '[JumpReplay] us,count,hip,left,right,span,x,width,inferMs,bg,still,guard rows=${_backgroundShadowRows.join(";")}',
      );
      _backgroundShadowRows.clear();
      return;
    }
    debugPrint(
      '[BackgroundShadowFrames] generation=$_frameGeneration '
      'columns=ts,display,unified,shadow,actualSeq,shadowSeq,enabled,nativeGuard,'
      'nativeWarning,blocked,matched,discontinuity,bg,hip,left,right,span,'
      'bodyX,bodyWidth,inferMs,shadowMs,visualBlocked,rawCount,visualMs,visualPolicy '
      'rows=${_backgroundShadowRows.join(";")}',
    );
    _backgroundShadowRows.clear();
  }

  void _logBackgroundShadowMissing(Duration timestamp) {
    if (!_jumpDiagnosticLogs || _backgroundShadowFailed) return;
    final lastMissing = _lastBackgroundShadowMissingAt;
    if (lastMissing != null &&
        timestamp >= lastMissing &&
        timestamp - lastMissing < const Duration(milliseconds: 500)) {
      return;
    }
    _lastBackgroundShadowMissingAt = timestamp;
    _flushBackgroundShadowRows();
    debugPrint(
      '[BackgroundShadowMissing] generation=$_frameGeneration '
      'ts=${timestamp.inMilliseconds} enabled=$_backgroundShadowCountingEnabled '
      'display=${_completedActionCount + _activeJumpState.totalJumps} '
      'unified=${_unifiedCounter.state.totalJumps} '
      'shadow=${_backgroundShadow.counter.state.totalJumps}',
    );
  }

  void _updateWithSceneMotion(
    CameraPoseFrame frame,
    JumpPoseSample sample,
    Duration inferenceTime, {
    required bool visualBlocked,
    required Duration visualTime,
  }) {
    final clock = Stopwatch()..start();
    BackgroundShadowFrame? result;
    if (!_backgroundShadowFailed &&
        (_actionTitle == '跳绳' || _backgroundShadowEnabled)) {
      try {
        final plane = frame.image.planes.first;
        result = _backgroundShadow.observe(
          runShadow: _backgroundShadowEnabled,
          sample: sample,
          bgra: plane.bytes,
          width: frame.image.width,
          height: frame.image.height,
          bytesPerRow: plane.bytesPerRow,
        );
      } catch (error, stack) {
        _backgroundShadowFailed = true;
        debugPrint('[SceneMotionError] error=$error stack=$stack');
      }
    }
    clock.stop();
    if (_actionTitle == '跳绳' && result?.wouldBlock == true) {
      _alternatingFrames.reset();
      _visualHops.reset();
      _unifiedCounter.discardBackgroundMotion();
    } else {
      final sequence = _unifiedCounter.sequence;
      _unifiedCounter.updateWithVisualStillness(
        sample,
        visuallyStill: visualBlocked,
      );
      if (result != null &&
          !visualBlocked &&
          !_visualStillnessFailed &&
          _actionTitle == '跳绳' &&
          !_useLegacyJumpCounter &&
          sequence == _unifiedCounter.sequence) {
        final accepted = _unifiedCounter.tryVisualHop(sample, _visualHops);
        if (accepted && kDebugMode) {
          debugPrint('[VisualHop] ts=${sample.timestamp.inMilliseconds}');
        }
      }
    }
    if (result == null) return;
    if (!_jumpDiagnosticLogs) {
      // Keep one compact replay trace in Debug without running shadow counters.
      if (kDebugMode && _backgroundShadowCountingEnabled) {
        _backgroundShadowRows.add(
          [
            frame.timestamp.inMicroseconds,
            _unifiedCounter.state.totalJumps,
            sample.hipY,
            sample.leftFootY,
            sample.rightFootY,
            sample.bodySpan,
            sample.bodyCenterX,
            sample.bodyWidth,
            inferenceTime.inMilliseconds,
            result.wouldBlock ? 1 : 0,
            visualBlocked ? 1 : 0,
            _motionService.state.guarded ? 1 : 0,
          ].join(','),
        );
        if (_backgroundShadowRows.length >= 6) _flushBackgroundShadowRows();
      }
      return;
    }
    _lastBackgroundShadowMissingAt = null;
    try {
      final actual = _unifiedCounter;
      final shadow = _backgroundShadow.counter;
      final motion = _motionService.state;
      String f(double? value) => value?.toStringAsFixed(6) ?? '-';
      _backgroundShadowRows.add(
        [
          frame.timestamp.inMilliseconds,
          _completedActionCount + _activeJumpState.totalJumps,
          actual.state.totalJumps,
          shadow.state.totalJumps,
          actual.sequence,
          shadow.sequence,
          _backgroundShadowCountingEnabled ? 1 : 0,
          motion.guarded ? 1 : 0,
          motion.shouldWarn ? 1 : 0,
          result.wouldBlock ? 1 : 0,
          result.backgroundMatched ? 1 : 0,
          result.trackingDiscontinuity ? 1 : 0,
          f(result.backgroundOffset),
          f(sample.hipY),
          f(sample.leftFootY),
          f(sample.rightFootY),
          f(sample.bodySpan),
          f(sample.bodyCenterX),
          f(sample.bodyWidth),
          inferenceTime.inMilliseconds,
          clock.elapsedMilliseconds,
          visualBlocked ? 1 : 0,
          _visualRawCounter.state.totalJumps,
          visualTime.inMilliseconds,
          actual.visualStillnessDecision,
        ].join(','),
      );
      if (_backgroundShadowRows.length >= 5) _flushBackgroundShadowRows();
      final lastDiagnostic = _lastBackgroundShadowDiagnosticAt;
      final diagnosticDue =
          lastDiagnostic == null ||
          frame.timestamp < lastDiagnostic ||
          frame.timestamp - lastDiagnostic >= const Duration(seconds: 1);
      final suppressionChanged =
          (_lastVisualStillnessPolicy == 'suppressing') !=
          (actual.visualStillnessDecision == 'suppressing');
      if (diagnosticDue ||
          _lastBackgroundBlocked != result.wouldBlock ||
          _lastShadowSequence != shadow.sequence ||
          _lastShadowCount != shadow.state.totalJumps ||
          suppressionChanged ||
          result.trackingDiscontinuity) {
        _lastBackgroundShadowDiagnosticAt = frame.timestamp;
        _lastBackgroundBlocked = result.wouldBlock;
        _lastShadowSequence = shadow.sequence;
        _lastShadowCount = shadow.state.totalJumps;
        debugPrint(
          '[BackgroundShadowDecision] generation=$_frameGeneration '
          'ts=${frame.timestamp.inMilliseconds} active=${_useLegacyJumpCounter ? "legacy" : "unified"} '
          'completed=$_completedActionCount '
          'display=${_completedActionCount + _activeJumpState.totalJumps} '
          'unified=${actual.state.totalJumps} '
          'shadow=${shadow.state.totalJumps} enabled=$_backgroundShadowCountingEnabled '
          'raw=${_visualRawCounter.state.totalJumps} visualBlock=$visualBlocked '
          'visualPolicy=${actual.visualStillnessDecision} '
          'visualMs=${visualTime.inMilliseconds} visual={${_visualStillness.diagnostic}} '
          'nativeGuard=${motion.guarded} nativeWarning=${motion.shouldWarn} '
          'block=${result.wouldBlock} inferMs=${inferenceTime.inMilliseconds} '
          'shadowMs=${clock.elapsedMilliseconds} '
          'tracking={${result.trackerDiagnostic}} '
          'classifier={${result.classifierDiagnostic}} '
          'shadowCounter={${shadow.diagnostics}}',
        );
      }
      _lastVisualStillnessPolicy = actual.visualStillnessDecision;
    } catch (error, stack) {
      clock.stop();
      _backgroundShadowFailed = true;
      _flushBackgroundShadowRows();
      debugPrint(
        '[BackgroundShadowError] generation=$_frameGeneration '
        'ts=${frame.timestamp.inMilliseconds} error=$error stack=$stack',
      );
    }
  }

  DateTime? _lastPoseDiagnosticAt;
  int _lastDiagnosticCount = -1;
  String? _lastLoggedDecision;
  bool? _lastLoggedGuarded;
  JumpActivity? _lastLoggedActivity;

  void _logPoseDiagnostics(
    List<Pose> poses,
    JumpPoseSample? sample,
    JumpCounterState jumpState, {
    required JumpCounter counter,
    required Duration frameTimestamp,
    required int imageWidth,
    required int imageHeight,
    required Duration inferenceLatency,
    required Duration captureAge,
  }) {
    if (!_jumpDiagnosticLogs) return;
    final guardDiagnostic =
        'external=${counter.cameraGuardMode} drift=${counter.isBodyDrifting} '
        'guarded=${jumpState.isCameraMotionGuarded} '
        'warning=${jumpState.isCameraShaking}';
    if (_lastJumpGuardDiagnostic != guardDiagnostic) {
      _lastJumpGuardDiagnostic = guardDiagnostic;
      debugPrint(
        '[JumpGuard] ts=${frameTimestamp.inMilliseconds} '
        'jumps=${jumpState.totalJumps} $guardDiagnostic '
        'counter=${_activeExerciseCounter == null ? "jump" : "exercise"}',
      );
    }
    if (_activeExerciseCounter == null) {
      String f(double? value) => value?.toStringAsFixed(4) ?? '-';
      final dt = _lastJumpSampleAt == null
          ? -1
          : (frameTimestamp - _lastJumpSampleAt!).inMilliseconds;
      _lastJumpSampleAt = frameTimestamp;
      _jumpSamples.add(
        '${frameTimestamp.inMilliseconds},$dt,${jumpState.totalJumps},'
        '${f(sample?.leftFootY)},${f(sample?.rightFootY)},'
        '${f(sample?.leftAnkleY)},${f(sample?.rightAnkleY)},'
        '${f(sample?.leftKneeY)},${f(sample?.rightKneeY)},'
        '${f(sample?.hipY)},${f(sample?.headY)},${f(sample?.shoulderY)},'
        '${f(sample?.leftShoulderX)},${f(sample?.rightShoulderX)},'
        '${f(sample?.bodySpan)},${f(sample?.lowerBodyOffset)},'
        '${jumpState.isPoseReliable ? 1 : 0},${jumpState.isFullBodyVisible ? 1 : 0},${jumpState.isCameraMotionGuarded ? 1 : 0}',
      );
      if (_jumpSamples.length >= 6) _flushJumpSamples();
      for (final event in counter.candidateTraceSince(
        _lastLoggedCandidateSequence,
      )) {
        debugPrint('[JumpCandidate] seq=${event.$1} ${event.$2}');
        _lastLoggedCandidateSequence = event.$1;
      }
    }
    // Bound normal output, but retain each count and key guard/calibration
    // transition. The paired lines use the same capture timestamp.
    final shouldLogJump =
        _activeExerciseCounter == null &&
        _jumpTraceGate.shouldLog(
          timestamp: frameTimestamp,
          count: jumpState.totalJumps,
          eventKey:
              '${counter.traceEventKey}/${sample == null}/${jumpState.isPoseReliable}/${jumpState.isFullBodyVisible}',
        );
    if (shouldLogJump) {
      if (counter.footCycleSequence != _lastLoggedFootCycleSequence) {
        debugPrint(
          '[FootCycle] ts=${frameTimestamp.inMilliseconds} '
          'seq=${counter.footCycleSequence} ${counter.footCycleDiagnostics}',
        );
        _lastLoggedFootCycleSequence = counter.footCycleSequence;
      }
      debugPrint(
        '[JumpDecision] ts=${frameTimestamp.inMilliseconds} '
        'infer=${inferenceLatency.inMilliseconds} age=${captureAge.inMilliseconds} '
        'jumps=${jumpState.totalJumps} bpm=${jumpState.currentBpm} suppressed=${_jumpTraceGate.suppressed} sample=${sample == null ? "missing" : "ok"} '
        'candidateSeq=${counter.candidateSequence} candidate=${counter.candidateDiagnostics} '
        'fullBody=${jumpState.isFullBodyVisible} reliable=${jumpState.isPoseReliable} '
        'head=${sample?.headY?.toStringAsFixed(4) ?? "-"} '
        'shoulder=${sample?.shoulderY?.toStringAsFixed(4) ?? "-"} '
        'hip=${sample?.hipY?.toStringAsFixed(4) ?? "-"} '
        'knee=${sample?.kneeY?.toStringAsFixed(4) ?? "-"} '
        'center=${sample?.centerY.toStringAsFixed(4) ?? "-"} '
        'span=${sample?.bodySpan.toStringAsFixed(4) ?? "-"} '
        'offset=${sample?.lowerBodyOffset.toStringAsFixed(4) ?? "-"} '
        'cx=${sample?.bodyCenterX.toStringAsFixed(4) ?? "-"} '
        'width=${sample?.bodyWidth.toStringAsFixed(4) ?? "-"} '
        '${counter.decisionDiagnostics(sample, frameTimestamp)}',
      );
      debugPrint(
        '[AlternatingTrace] ts=${frameTimestamp.inMilliseconds} '
        'infer=${inferenceLatency.inMilliseconds} age=${captureAge.inMilliseconds} '
        'jumps=${jumpState.totalJumps} '
        'feet=${sample?.leftFootY?.toStringAsFixed(3) ?? "-"}/${sample?.rightFootY?.toStringAsFixed(3) ?? "-"} '
        'ankle=${sample?.leftAnkleY?.toStringAsFixed(3) ?? "-"}/${sample?.rightAnkleY?.toStringAsFixed(3) ?? "-"} '
        'knee=${sample?.leftKneeY?.toStringAsFixed(3) ?? "-"}/${sample?.rightKneeY?.toStringAsFixed(3) ?? "-"} '
        'hip=${sample?.hipY?.toStringAsFixed(3) ?? "-"} '
        'fullBody=${jumpState.isFullBodyVisible} '
        '${counter.alternatingDiagnostics}',
      );
    }
    final now = DateTime.now();
    final countChanged = _lastDiagnosticCount != jumpState.totalJumps;
    final decisionChanged = _lastLoggedDecision != counter.lastDecision;
    final guardChanged =
        _lastLoggedGuarded != jumpState.isCameraMotionGuarded ||
        _lastLoggedActivity != jumpState.activity;
    final qualitySignal =
        poses.isEmpty ||
        sample == null ||
        sample.leftFootY == null ||
        sample.rightFootY == null ||
        inferenceLatency >= const Duration(milliseconds: 180) ||
        captureAge >= const Duration(milliseconds: 220);
    final active =
        counter.isMotionActive ||
        jumpState.activity != JumpActivity.unknown ||
        jumpState.totalJumps > 0;
    final periodicLogDue =
        _lastPoseDiagnosticAt == null ||
        now.difference(_lastPoseDiagnosticAt!) >=
            const Duration(milliseconds: 400);
    final qualityAnomaly = qualitySignal && periodicLogDue;
    if (!countChanged &&
        !decisionChanged &&
        !guardChanged &&
        !qualityAnomaly &&
        !(active && periodicLogDue)) {
      return;
    }
    _lastPoseDiagnosticAt = now;
    _lastDiagnosticCount = jumpState.totalJumps;
    _lastLoggedDecision = counter.lastDecision;
    _lastLoggedGuarded = jumpState.isCameraMotionGuarded;
    _lastLoggedActivity = jumpState.activity;

    if (poses.isEmpty ||
        sample == null ||
        sample.leftFootY == null ||
        sample.rightFootY == null) {
      debugPrint(
        '[PoseQuality] captureTs=${frameTimestamp.inMilliseconds}ms '
        'infer=${inferenceLatency.inMilliseconds}ms '
        'captureAge=${captureAge.inMilliseconds}ms poses=${poses.length} '
        'sample=${sample == null ? 'null' : 'ok'} '
        'quality=(confidence:${sample?.confidence.toStringAsFixed(2) ?? '-'} '
        'visible:${sample?.visibleLandmarkCount ?? '-'} '
        'feet:${sample?.leftFootY != null && sample?.rightFootY != null}) '
        'received=$_framesReceived processed=$_framesProcessed '
        'overwritten=$_framesOverwritten pending=${_pendingPoseFrame != null} '
        'jumps=${jumpState.totalJumps} reliable='
        '${jumpState.isPoseReliable} '
        'activity=${jumpState.activity.name} '
        'reason=${counter.lastDecision}',
      );
      return;
    }
    // JumpDecision and AlternatingTrace carry the per-frame count data.
    // PoseTrace is much longer and overlaps those records.
    if (_activeExerciseCounter == null && !_verbosePoseLogs) return;
    debugPrint(
      '[PoseTrace] captureTs=${frameTimestamp.inMilliseconds}ms '
      'infer=${inferenceLatency.inMilliseconds}ms '
      'captureAge=${captureAge.inMilliseconds}ms poses=${poses.length} '
      'fullBody=${jumpState.isFullBodyVisible} '
      'reliable=${jumpState.isPoseReliable} '
      'guarded=${jumpState.isCameraMotionGuarded} '
      'shake=${jumpState.isCameraShaking} '
      'activity=${jumpState.activity.name} '
      'activityConfidence=${jumpState.activityConfidence.toStringAsFixed(2)} '
      'cameraGuardMode=${counter.cameraGuardMode} '
      'jumps=${jumpState.totalJumps} '
      'bpm=${jumpState.currentBpm} '
      'streak=${jumpState.currentStreak} '
      'quality=(confidence:${sample.confidence.toStringAsFixed(2)} '
      'visible:${sample.visibleLandmarkCount} '
      'feet:${sample.leftFootY != null && sample.rightFootY != null}) '
      'cycle={${counter.referenceCycleDiagnostics}} '
      'metrics={${counter.diagnosticsFor(sample)}}',
    );
  }

  void _handleMotionState(MotionStabilityState motionState) {
    if (_isDisposed || _isStopping) return;
    debugPrint(
      '[MotionFlow] nativeState guarded=${motionState.guarded} '
      'shouldWarn=${motionState.shouldWarn} '
      'previousGuarded=${_counter.state.isCameraMotionGuarded} '
      'previousWarning=${_counter.state.isCameraShaking}',
    );
    _counter.setExternalCameraMotion(
      guarded: motionState.guarded,
      shouldWarn: motionState.shouldWarn,
    );
    if (motionState.guarded || motionState.shouldWarn) {
      _alternatingFrames.reset();
      _visualHops.reset();
    }
    _unifiedCounter.setExternalCameraMotion(
      guarded: motionState.guarded,
      shouldWarn: motionState.shouldWarn,
    );
    if (_backgroundShadowEnabled) {
      _visualRawCounter.setExternalCameraMotion(
        guarded: motionState.guarded,
        shouldWarn: motionState.shouldWarn,
      );
    }
    if (_backgroundShadowEnabled) {
      _backgroundShadow.setExternalCameraMotion(
        guarded: motionState.guarded,
        shouldWarn: motionState.shouldWarn,
      );
    }
    for (final counter in [
      _jumpingJackCounter,
      _highKneesCounter,
      _kickbackCounter,
    ]) {
      counter.setExternalCameraMotion(
        guarded: motionState.guarded,
        shouldWarn: motionState.shouldWarn,
      );
    }
    value = value.copyWith(jumpState: _activeJumpState);
  }

  InputImage? _inputImageFromCameraImage(CameraImage image) {
    InputImage? reject(String reason) {
      _inputImageRejected++;
      _lastInputRejectReason = reason;
      return null;
    }

    final controller = _controller;
    if (controller == null) return reject('controller_null');
    if (image.planes.isEmpty) return reject('planes_empty');

    final format = InputImageFormatValue.fromRawValue(image.format.raw);
    if (format == null) return reject('unknown_format_raw_${image.format.raw}');
    if (format != InputImageFormat.bgra8888) {
      return reject('unsupported_format_${format.name}');
    }

    final rotation = InputImageRotationValue.fromRawValue(
      controller.description.sensorOrientation,
    );
    if (rotation == null) {
      return reject(
        'unsupported_rotation_${controller.description.sensorOrientation}',
      );
    }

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

  JumpPoseSample? _sampleFromPoses(
    List<Pose> poses,
    int imageWidth,
    int imageHeight, {
    required Duration timestamp,
  }) {
    if (poses.isEmpty || imageWidth == 0 || imageHeight == 0) return null;

    final landmarks = poses.first.landmarks;
    final headPoints =
        [
          landmarks[PoseLandmarkType.nose],
          landmarks[PoseLandmarkType.leftEar],
          landmarks[PoseLandmarkType.rightEar],
        ].whereType<PoseLandmark>().where(
          (point) => _isVisibleLandmark(point, imageWidth, imageHeight),
        );
    final footPoints =
        [
          landmarks[PoseLandmarkType.leftAnkle],
          landmarks[PoseLandmarkType.rightAnkle],
          landmarks[PoseLandmarkType.leftHeel],
          landmarks[PoseLandmarkType.rightHeel],
          landmarks[PoseLandmarkType.leftFootIndex],
          landmarks[PoseLandmarkType.rightFootIndex],
        ].whereType<PoseLandmark>().where(
          (point) => _isVisibleLandmark(point, imageWidth, imageHeight),
        );
    final wristPoints =
        [
          landmarks[PoseLandmarkType.leftWrist],
          landmarks[PoseLandmarkType.rightWrist],
        ].whereType<PoseLandmark>().where(
          (point) => _isVisibleLandmark(point, imageWidth, imageHeight),
        );
    final headY = _averageLandmarkY(
      [
        landmarks[PoseLandmarkType.nose],
        landmarks[PoseLandmarkType.leftEar],
        landmarks[PoseLandmarkType.rightEar],
      ],
      imageWidth,
      imageHeight,
    );
    final hipY = _averageLandmarkY(
      [
        landmarks[PoseLandmarkType.leftHip],
        landmarks[PoseLandmarkType.rightHip],
      ],
      imageWidth,
      imageHeight,
    );
    final shoulderY = _averageLandmarkY(
      [
        landmarks[PoseLandmarkType.leftShoulder],
        landmarks[PoseLandmarkType.rightShoulder],
      ],
      imageWidth,
      imageHeight,
    );
    final kneeY = _averageLandmarkY(
      [
        landmarks[PoseLandmarkType.leftKnee],
        landmarks[PoseLandmarkType.rightKnee],
      ],
      imageWidth,
      imageHeight,
    );
    final points = [
      landmarks[PoseLandmarkType.leftShoulder],
      landmarks[PoseLandmarkType.rightShoulder],
      landmarks[PoseLandmarkType.leftHip],
      landmarks[PoseLandmarkType.rightHip],
      landmarks[PoseLandmarkType.leftKnee],
      landmarks[PoseLandmarkType.rightKnee],
      landmarks[PoseLandmarkType.leftAnkle],
      landmarks[PoseLandmarkType.rightAnkle],
      landmarks[PoseLandmarkType.leftHeel],
      landmarks[PoseLandmarkType.rightHeel],
      landmarks[PoseLandmarkType.leftFootIndex],
      landmarks[PoseLandmarkType.rightFootIndex],
    ].nonNulls.toList();

    final visiblePoints = points
        .where((point) => _isVisibleLandmark(point, imageWidth, imageHeight))
        .toList();
    if (visiblePoints.length < 6) return null;

    final confidence =
        visiblePoints.map((point) => point.likelihood).reduce((a, b) => a + b) /
        visiblePoints.length;
    final centerY =
        visiblePoints.map((point) => point.y).reduce((a, b) => a + b) /
        visiblePoints.length /
        imageHeight;
    final minY = visiblePoints
        .map((point) => point.y)
        .reduce((a, b) => a < b ? a : b);
    final maxY = visiblePoints
        .map((point) => point.y)
        .reduce((a, b) => a > b ? a : b);
    final minX = visiblePoints
        .map((point) => point.x)
        .reduce((a, b) => a < b ? a : b);
    final maxX = visiblePoints
        .map((point) => point.x)
        .reduce((a, b) => a > b ? a : b);
    final bodySpan = (maxY - minY) / imageHeight;
    final bodyCenterX = (minX + maxX) / 2 / imageWidth;
    final bodyWidth = (maxX - minX) / imageWidth;
    final lowerBodyOffset = _lowerBodyOffset(
      landmarks[PoseLandmarkType.leftKnee],
      landmarks[PoseLandmarkType.rightKnee],
      landmarks[PoseLandmarkType.leftAnkle],
      landmarks[PoseLandmarkType.rightAnkle],
      imageHeight,
      bodySpan,
    );
    final leftFootY = _footContactY(
      landmarks[PoseLandmarkType.leftAnkle],
      landmarks[PoseLandmarkType.leftHeel],
      landmarks[PoseLandmarkType.leftFootIndex],
      imageWidth,
      imageHeight,
    );
    final rightFootY = _footContactY(
      landmarks[PoseLandmarkType.rightAnkle],
      landmarks[PoseLandmarkType.rightHeel],
      landmarks[PoseLandmarkType.rightFootIndex],
      imageWidth,
      imageHeight,
    );
    final leftKneeY = _landmarkY(
      landmarks[PoseLandmarkType.leftKnee],
      imageWidth,
      imageHeight,
    );
    final rightKneeY = _landmarkY(
      landmarks[PoseLandmarkType.rightKnee],
      imageWidth,
      imageHeight,
    );
    final leftAnkleY = _landmarkY(
      landmarks[PoseLandmarkType.leftAnkle],
      imageWidth,
      imageHeight,
    );
    final rightAnkleY = _landmarkY(
      landmarks[PoseLandmarkType.rightAnkle],
      imageWidth,
      imageHeight,
    );
    final leftShoulderVisible = _isVisibleLandmark(
      landmarks[PoseLandmarkType.leftShoulder],
      imageWidth,
      imageHeight,
    );
    final rightShoulderVisible = _isVisibleLandmark(
      landmarks[PoseLandmarkType.rightShoulder],
      imageWidth,
      imageHeight,
    );
    final leftHipVisible = _isVisibleLandmark(
      landmarks[PoseLandmarkType.leftHip],
      imageWidth,
      imageHeight,
    );
    final rightHipVisible = _isVisibleLandmark(
      landmarks[PoseLandmarkType.rightHip],
      imageWidth,
      imageHeight,
    );
    final leftKneeVisible = _isVisibleLandmark(
      landmarks[PoseLandmarkType.leftKnee],
      imageWidth,
      imageHeight,
    );
    final rightKneeVisible = _isVisibleLandmark(
      landmarks[PoseLandmarkType.rightKnee],
      imageWidth,
      imageHeight,
    );
    return JumpPoseSample(
      timestamp: timestamp,
      centerY: centerY,
      confidence: confidence,
      bodySpan: bodySpan,
      visibleLandmarkCount: visiblePoints.length,
      leftFootY: leftFootY,
      rightFootY: rightFootY,
      leftKneeY: leftKneeY,
      rightKneeY: rightKneeY,
      leftAnkleY: leftAnkleY,
      rightAnkleY: rightAnkleY,
      lowerBodyOffset: lowerBodyOffset,
      bodyCenterX: bodyCenterX,
      bodyWidth: bodyWidth,
      bodyTopY: headPoints.isEmpty
          ? null
          : headPoints.map((point) => point.y).reduce(math.min) / imageHeight,
      bodyBottomY: footPoints.isEmpty
          ? null
          : footPoints.map((point) => point.y).reduce(math.max) / imageHeight,
      handsVisible: wristPoints.isNotEmpty,
      headY: headY,
      shoulderY: shoulderY,
      hipY: hipY,
      kneeY: kneeY,
      headVisible: headY != null,
      kneesVisible: leftKneeVisible && rightKneeVisible,
      feetVisible: leftFootY != null && rightFootY != null,
      upperBodyVisible:
          (leftShoulderVisible || rightShoulderVisible) &&
          wristPoints.isNotEmpty,
      torsoVisible:
          (leftShoulderVisible || rightShoulderVisible) &&
          (leftHipVisible || rightHipVisible),
      lowerBodyVisible:
          leftKneeVisible &&
          rightKneeVisible &&
          leftFootY != null &&
          rightFootY != null,
      leftShoulderX: _landmarkX(
        landmarks[PoseLandmarkType.leftShoulder],
        imageWidth,
        imageHeight,
      ),
      rightShoulderX: _landmarkX(
        landmarks[PoseLandmarkType.rightShoulder],
        imageWidth,
        imageHeight,
      ),
      leftAnkleX: _landmarkX(
        landmarks[PoseLandmarkType.leftAnkle],
        imageWidth,
        imageHeight,
      ),
      rightAnkleX: _landmarkX(
        landmarks[PoseLandmarkType.rightAnkle],
        imageWidth,
        imageHeight,
      ),
    );
  }

  PoseOverlayData? _poseOverlayFromPoses(
    List<Pose> poses,
    int imageWidth,
    int imageHeight,
  ) {
    if (poses.isEmpty || imageWidth <= 0 || imageHeight <= 0) return null;

    const overlayLandmarks = [
      PoseLandmarkType.nose,
      PoseLandmarkType.leftShoulder,
      PoseLandmarkType.rightShoulder,
      PoseLandmarkType.leftElbow,
      PoseLandmarkType.rightElbow,
      PoseLandmarkType.leftWrist,
      PoseLandmarkType.rightWrist,
      PoseLandmarkType.leftHip,
      PoseLandmarkType.rightHip,
      PoseLandmarkType.leftKnee,
      PoseLandmarkType.rightKnee,
      PoseLandmarkType.leftAnkle,
      PoseLandmarkType.rightAnkle,
    ];
    final source = poses.first.landmarks;
    final visible = <PoseLandmarkType, Offset>{};
    for (final type in overlayLandmarks) {
      final point = source[type];
      if (point == null ||
          point.likelihood < 0.45 ||
          point.x < 0 ||
          point.x > imageWidth ||
          point.y < 0 ||
          point.y > imageHeight) {
        continue;
      }
      visible[type] = Offset(point.x / imageWidth, point.y / imageHeight);
    }
    if (visible.length < 3) return null;
    return PoseOverlayData(landmarks: visible);
  }

  PoseOverlayData? _smoothPoseOverlay(
    PoseOverlayData? rawOverlay,
    Duration timestamp,
  ) {
    final smoothedOverlay = _poseOverlaySmoother.update(
      landmarks: rawOverlay?.landmarks ?? const {},
      timestamp: timestamp,
    );
    if (smoothedOverlay == null) return null;
    return PoseOverlayData(
      landmarks: smoothedOverlay.landmarks,
      opacities: smoothedOverlay.opacities,
    );
  }

  bool _isVisibleLandmark(
    PoseLandmark? point,
    int imageWidth,
    int imageHeight,
  ) {
    if (point == null || point.likelihood < 0.5) return false;
    return point.x >= 0 &&
        point.x <= imageWidth &&
        point.y >= 0 &&
        point.y <= imageHeight;
  }

  double? _averageLandmarkY(
    List<PoseLandmark?> landmarks,
    int imageWidth,
    int imageHeight,
  ) {
    final visible = landmarks
        .where((point) => _isVisibleLandmark(point, imageWidth, imageHeight))
        .whereType<PoseLandmark>()
        .toList();
    if (visible.isEmpty) return null;
    return visible.map((point) => point.y).reduce((a, b) => a + b) /
        visible.length /
        imageHeight;
  }

  double? _landmarkY(PoseLandmark? point, int imageWidth, int imageHeight) {
    if (!_isVisibleLandmark(point, imageWidth, imageHeight)) return null;
    return point!.y / imageHeight;
  }

  double? _landmarkX(PoseLandmark? point, int imageWidth, int imageHeight) {
    if (!_isVisibleLandmark(point, imageWidth, imageHeight)) return null;
    return point!.x / imageWidth;
  }

  double _lowerBodyOffset(
    PoseLandmark? leftKnee,
    PoseLandmark? rightKnee,
    PoseLandmark? leftAnkle,
    PoseLandmark? rightAnkle,
    int imageHeight,
    double bodySpan,
  ) {
    final leftPoints = [leftKnee, leftAnkle].nonNulls.toList();
    final rightPoints = [rightKnee, rightAnkle].nonNulls.toList();
    if (leftPoints.isEmpty || rightPoints.isEmpty || bodySpan <= 0) {
      return 0.0;
    }

    final leftAverage =
        leftPoints.map((point) => point.y).reduce((a, b) => a + b) /
        leftPoints.length;
    final rightAverage =
        rightPoints.map((point) => point.y).reduce((a, b) => a + b) /
        rightPoints.length;
    return (leftAverage - rightAverage) / imageHeight / bodySpan;
  }

  double? _footContactY(
    PoseLandmark? ankle,
    PoseLandmark? heel,
    PoseLandmark? footIndex,
    int imageWidth,
    int imageHeight,
  ) {
    final points = [ankle, heel, footIndex]
        .whereType<PoseLandmark>()
        .where((point) => _isVisibleLandmark(point, imageWidth, imageHeight))
        .toList();
    if (points.isEmpty) return null;
    // The lowest landmark is useful for contact, but a single jittering heel
    // or toe can move it by several pixels. The median is more stable while
    // still following the actual foot when all three points move together.
    final yValues = points.map((point) => point.y).toList()..sort();
    return yValues[yValues.length ~/ 2] / imageHeight;
  }

  @override
  Future<void> close() async {
    _isDisposed = true;
    _timer?.cancel();
    await _motionService.stop();
    await stop();
    await _jumpSoundPlayer.dispose();
    await _backgroundMusicPlayer.dispose();
    await _controller?.dispose();
    await _poseDetector.close();
    await _baseDetector?.close();
    super.dispose();
  }
}

const _recordingStabilityNoticeDisabledKey =
    'recording_stability_notice_disabled';

class RecordingStabilityNoticePage extends StatefulWidget {
  const RecordingStabilityNoticePage({super.key});

  @override
  State<RecordingStabilityNoticePage> createState() =>
      _RecordingStabilityNoticePageState();
}

class _RecordingStabilityNoticePageState
    extends State<RecordingStabilityNoticePage> {
  bool _doNotShowAgain = false;

  void _confirm() {
    Navigator.of(context).pop(_doNotShowAgain);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title: Text(appLocalized(context, '录制前提醒')),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                appLocalized(context, '录制准备'),
                style: const BodyMutedStyle(),
              ),
              const SizedBox(height: 5),
              Text(
                appLocalized(context, '请保持设备稳定'),
                style: const BodyTitleStyle(size: 24),
              ),
              const SizedBox(height: 18),
              Expanded(
                child: AppCard(
                  radius: 18,
                  child: Center(
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 112,
                            height: 112,
                            decoration: const BoxDecoration(
                              color: Color(0xffffeee2),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.video_stable_rounded,
                              size: 54,
                              color: AppColors.orange,
                            ),
                          ),
                          const SizedBox(height: 28),
                          Text(
                            appLocalized(context, '拍摄过程中请尽量保持设备稳定'),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: AppColors.text,
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            appLocalized(
                              context,
                              '设备发生明显晃动时，为保证计数准确，系统可能会暂时暂停记录；设备稳定后将自动继续。',
                            ),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: AppColors.muted,
                              fontSize: 15,
                              height: 1.65,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              InkWell(
                key: const Key('recording-notice-do-not-show-row'),
                borderRadius: BorderRadius.circular(12),
                onTap: () {
                  setState(() => _doNotShowAgain = !_doNotShowAgain);
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Checkbox.adaptive(
                        key: const Key('recording-notice-do-not-show'),
                        value: _doNotShowAgain,
                        activeColor: AppColors.orange,
                        onChanged: (value) {
                          setState(() => _doNotShowAgain = value ?? false);
                        },
                      ),
                      Text(
                        appLocalized(context, '不再提醒'),
                        style: TextStyle(
                          color: AppColors.muted,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  key: const Key('recording-notice-confirm-button'),
                  onPressed: _confirm,
                  icon: const Icon(Icons.videocam_rounded),
                  label: Text(appLocalized(context, '确认，进入录制')),
                  style: FilledButton.styleFrom(shape: const StadiumBorder()),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class RecordingPage extends StatefulWidget {
  const RecordingPage({
    this.recordingSession,
    this.plan,
    this.weightKg = 60,
    this.onSessionCompleted,
    this.onCriticalVoiceAssetRequested,
    super.key,
  });

  final RecordingSession? recordingSession;
  final JumpSessionPlan? plan;
  final double weightKg;
  final Future<bool> Function(TrainingRecord record)? onSessionCompleted;
  final ValueChanged<String>? onCriticalVoiceAssetRequested;

  @override
  State<RecordingPage> createState() => _RecordingPageState();
}

String formatElapsedDuration(Duration elapsed) {
  final minutes = elapsed.inMinutes.remainder(60).toString().padLeft(2, '0');
  final seconds = elapsed.inSeconds.remainder(60).toString().padLeft(2, '0');
  return '$minutes:$seconds';
}

String formatInteger(int value) {
  final digits = value.toString();
  final formatted = StringBuffer();
  for (var index = 0; index < digits.length; index++) {
    if (index > 0 && (digits.length - index) % 3 == 0) {
      formatted.write(',');
    }
    formatted.write(digits[index]);
  }
  return formatted.toString();
}

String trainingModeLabel(String mode) {
  return switch (mode) {
    'timed' => '定时跳绳',
    'targetCount' => '定数跳绳',
    'targetPace' => '定速跳绳',
    _ => '自由跳绳',
  };
}

String formatRecordDate(DateTime date) {
  final now = DateTime.now();
  final sameDay =
      date.year == now.year && date.month == now.month && date.day == now.day;
  if (sameDay) {
    return '今天 ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
  }
  return '${date.month}/${date.day} ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
}

String formatRecordDuration(Duration duration) {
  if (duration.inMinutes == 0) return '${duration.inSeconds} 秒';
  return '${duration.inMinutes} 分钟';
}

enum _RecordingPhase {
  detecting,
  announcingAction,
  countdown,
  training,
  completingAction,
  resting,
  completed,
}

enum _ActionAnnouncement { initial, nextAction, nextGroup }

class _RecordingPageState extends State<RecordingPage> {
  late final RecordingSession _recordingSession;
  late final bool _ownsRecordingSession;
  Timer? _bodyDetectionTimer;
  Timer? _bodyDetectionLossTimer;
  Timer? _countdownTimer;
  Timer? _restTimer;
  Timer? _dailyGoalMessageTimer;
  int _countdownSeconds = 3;
  int _restSecondsRemaining = 0;
  int _currentGroup = 1;
  int _completedGroups = 0;
  int _currentBlockIndex = 0;
  int _sessionStartJumps = 0;
  Duration _groupStartElapsed = Duration.zero;
  int _groupStartJumps = 0;
  Duration _completedRestDuration = Duration.zero;
  Duration _completedActionDuration = Duration.zero;
  Duration? _restStartedElapsed;
  _RecordingPhase _phase = _RecordingPhase.detecting;
  _ActionAnnouncement _currentActionAnnouncement = _ActionAnnouncement.initial;
  bool _hasStartedPreview = false;
  bool _hasStartedCountdown = false;
  bool _hasRecordingStarted = false;
  bool _isCountingActive = false;
  bool _countingGateOpen = false;
  bool _isSwitchingCamera = false;
  bool _showPoseOverlay = true;
  bool _poseOverlayChanged = false;
  static const _poseOverlayPreferenceKey = 'recording_show_pose_overlay';
  bool _isCompletingSession = false;
  bool _isStopHoldActive = false;
  bool _isTransitioningGroup = false;
  bool _isEndingRest = false;
  bool _isExiting = false;
  bool _isExitConfirmationShowing = false;
  bool _allowRoutePop = false;
  bool _wasCameraMotionGuarded = false;
  bool _wasCameraShaking = false;
  bool _lastTenCuePlayed = false;
  bool _dailyGoalCuePlayed = false;
  bool _dailyGoalMessageVisible = false;
  int _lastEncouragementJump = 0;
  DateTime? _lastEncouragementAt;
  DateTime? _lastStabilityWarningAt;
  int _flowGeneration = 0;
  final AudioPlayer _voicePlayer = AudioPlayer();
  final Map<String, Future<AudioPool>> _criticalVoicePools = {};
  Future<void> _criticalVoiceChain = Future<void>.value();
  int _criticalVoiceOperations = 0;

  JumpSessionPlan get _plan =>
      widget.plan ?? const JumpSessionPlan(mode: JumpTrainingMode.free);

  WorkoutBlock? get _currentCourseBlock =>
      _plan.hasCourseSequence ? _plan.courseBlocks[_currentBlockIndex] : null;

  WorkoutBlock? get _currentExecutionBlock {
    final courseBlock = _currentCourseBlock;
    if (courseBlock != null) return courseBlock;
    return switch (_plan.mode) {
      JumpTrainingMode.targetCount when _plan.targetJumps != null =>
        WorkoutBlock(
          title: '跳绳',
          type: WorkoutBlockType.jumpCount,
          value: _plan.targetJumps!,
        ),
      JumpTrainingMode.timed || JumpTrainingMode.targetPace
          when _plan.targetDuration != null =>
        WorkoutBlock(
          title: '跳绳',
          type: WorkoutBlockType.timedExercise,
          value: _plan.targetDuration!.inSeconds,
        ),
      JumpTrainingMode.free ||
      JumpTrainingMode.targetCount ||
      JumpTrainingMode.timed ||
      JumpTrainingMode.targetPace => null,
    };
  }

  @override
  void initState() {
    super.initState();
    unawaited(_loadPoseOverlayPreference());
    final dailyGoal = _plan.dailyGoalJumps;
    _dailyGoalCuePlayed =
        dailyGoal != null && _plan.todayJumpsBeforeSession >= dailyGoal;
    _recordingSession = widget.recordingSession ?? CameraPoseRecordingSession();
    _ownsRecordingSession = widget.recordingSession == null;
    if (_ownsRecordingSession) {
      unawaited(_preloadTrainingVoiceAssets());
    }
    unawaited(_startPreview());
  }

  Future<void> _loadPoseOverlayPreference() async {
    final preferences = await SharedPreferences.getInstance();
    final show = preferences.getBool(_poseOverlayPreferenceKey) ?? true;
    if (!mounted || _poseOverlayChanged) return;
    setState(() => _showPoseOverlay = show);
  }

  Future<void> _togglePoseOverlay() async {
    _poseOverlayChanged = true;
    final show = !_showPoseOverlay;
    setState(() => _showPoseOverlay = show);
    final preferences = await SharedPreferences.getInstance();
    await preferences.setBool(_poseOverlayPreferenceKey, show);
  }

  @override
  void dispose() {
    _flowGeneration += 1;
    _bodyDetectionTimer?.cancel();
    _bodyDetectionLossTimer?.cancel();
    _countdownTimer?.cancel();
    _restTimer?.cancel();
    _dailyGoalMessageTimer?.cancel();
    if (_ownsRecordingSession) {
      unawaited(_recordingSession.close());
    }
    unawaited(_disposeCriticalVoicePools());
    unawaited(_voicePlayer.dispose());
    super.dispose();
  }

  Future<void> _announceActionAndStart(_ActionAnnouncement announcement) async {
    if (!mounted || _isExiting || _isCompletingSession) return;
    final generation = _flowGeneration;
    setState(() {
      _phase = _RecordingPhase.announcingAction;
      _currentActionAnnouncement = announcement;
      _isCountingActive = false;
      _countingGateOpen = false;
      _countdownSeconds = 0;
    });
    await _recordingSession.setCountingEnabled(false);
    await _recordingSession.setActionTitle(
      _currentExecutionBlock?.title ?? '跳绳',
    );
    await _playCriticalVoiceSequence(_actionAnnouncementAssets(announcement));
    if (!_isCurrentFlow(generation)) return;
    await _runActionCountdown(generation);
  }

  List<String> _actionAnnouncementAssets(_ActionAnnouncement announcement) {
    if (announcement == _ActionAnnouncement.initial &&
        _plan.isOneMinuteChallenge) {
      return [TrainingAudioAssets.oneMinuteChallenge];
    }
    final prefix = switch (announcement) {
      _ActionAnnouncement.initial => TrainingAudioAssets.start,
      _ActionAnnouncement.nextAction => TrainingAudioAssets.nextAction,
      _ActionAnnouncement.nextGroup => TrainingAudioAssets.nextGroup,
    };
    final targetBpm = _plan.targetBpm;
    if (!_plan.hasCourseSequence &&
        _plan.mode == JumpTrainingMode.targetPace &&
        targetBpm != null) {
      return [
        prefix,
        TrainingAudioAssets.skip,
        ?TrainingAudioAssets.numberAudioByValue[targetBpm],
        TrainingAudioAssets.countUnit,
        TrainingAudioAssets.perMinuteUnit,
      ];
    }
    final block = _currentExecutionBlock;
    if (block == null) {
      return [prefix, TrainingAudioAssets.skip];
    }
    return [prefix, ...courseBlockAudioAssets(block, includeNext: false)];
  }

  Future<void> _runActionCountdown(int generation) async {
    if (!_isCurrentFlow(generation)) return;
    setState(() => _phase = _RecordingPhase.countdown);
    for (var value = 3; value >= 1; value--) {
      if (!_isCurrentFlow(generation)) return;
      setState(() => _countdownSeconds = value);
      final startedAt = DateTime.now();
      final asset = TrainingAudioAssets.countdownByValue[value];
      if (asset != null) {
        await _playCriticalVoiceSequence([asset]);
      }
      if (!_isCurrentFlow(generation)) return;
      final elapsed = DateTime.now().difference(startedAt);
      final delay = const Duration(seconds: 1) - elapsed;
      if (delay > Duration.zero) {
        await Future<void>.delayed(delay);
      }
    }
    if (!_isCurrentFlow(generation)) return;
    setState(() => _countdownSeconds = 0);
    await _playCriticalVoiceSequence([TrainingAudioAssets.start]);
    if (!_isCurrentFlow(generation)) return;
    await _beginCurrentAction();
  }

  Future<void> _beginCurrentAction() async {
    if (!_hasRecordingStarted) {
      await _recordingSession.startRecording();
      _hasRecordingStarted = true;
      _sessionStartJumps = _recordingSession.value.jumpState.totalJumps;
    }
    if (!mounted || _isExiting) return;
    if (_recordingSession.value.status != RecordingStatus.recording) return;
    final state = _recordingSession.value;
    setState(() {
      _groupStartElapsed = state.elapsed;
      _groupStartJumps = state.jumpState.totalJumps;
      _lastTenCuePlayed = false;
      _isCountingActive = true;
      _isTransitioningGroup = false;
      _phase = _RecordingPhase.training;
    });
    _syncCountingGate(state);
  }

  bool _isCurrentFlow(int generation) {
    return mounted && !_isExiting && generation == _flowGeneration;
  }

  Future<void> _startPreview() async {
    if (_hasStartedPreview) return;
    _hasStartedPreview = true;
    await _recordingSession.initialize();
    if (!mounted ||
        _recordingSession.value.status != RecordingStatus.ready ||
        _recordingSession.value.jumpState.isFullBodyVisible) {
      return;
    }
    unawaited(_playVoice(TrainingAudioAssets.enterFrame));
  }

  Future<void> _playVoice(String assetPath) async {
    if (!mounted || _isExiting || _criticalVoiceOperations > 0) return;
    try {
      await _voicePlayer.stop();
      await _voicePlayer.play(AssetSource(assetPath), volume: 0.95);
    } on Exception {
      // Optional prompts must never block or end a training session.
    }
  }

  Future<void> _playCriticalVoiceSequence(List<String> assetPaths) {
    if (!mounted || _isExiting || assetPaths.isEmpty) {
      return Future<void>.value();
    }
    for (final assetPath in assetPaths) {
      widget.onCriticalVoiceAssetRequested?.call(assetPath);
    }
    if (!_ownsRecordingSession) {
      return Future<void>.value();
    }
    _criticalVoiceOperations += 1;
    final operation = _criticalVoiceChain.then((_) async {
      try {
        if (!mounted || _isExiting) return;
        await _recordingSession.setBackgroundMusicDucked(true);
        await _playPooledVoiceSequence(assetPaths);
      } finally {
        if (_criticalVoiceOperations > 0) _criticalVoiceOperations -= 1;
        if (_criticalVoiceOperations == 0) {
          await _recordingSession.setBackgroundMusicDucked(false);
        }
      }
    });
    final safeOperation = operation.catchError((Object _) {});
    _criticalVoiceChain = safeOperation;
    return safeOperation;
  }

  Future<void> _preloadTrainingVoiceAssets() async {
    final assets = <String>{
      TrainingAudioAssets.start,
      TrainingAudioAssets.countdownOne,
      TrainingAudioAssets.countdownTwo,
      TrainingAudioAssets.countdownThree,
      TrainingAudioAssets.actionCompleted,
      TrainingAudioAssets.nextAction,
      TrainingAudioAssets.nextGroup,
      TrainingAudioAssets.rest,
      TrainingAudioAssets.breakOver,
      TrainingAudioAssets.lastTenTimes,
      TrainingAudioAssets.lastTenSeconds,
      TrainingAudioAssets.sessionCompleted,
      TrainingAudioAssets.todayGoalCompleted,
      ..._actionAnnouncementAssets(_ActionAnnouncement.initial),
      for (final block in _plan.courseBlocks)
        ...courseBlockAudioAssets(block, includeNext: false),
    };
    await Future.wait([for (final asset in assets) _preloadVoiceAsset(asset)]);
  }

  Future<void> _preloadVoiceAsset(String assetPath) async {
    try {
      await _criticalVoicePoolFor(assetPath);
    } on Exception {
      // Playback will skip an unavailable prompt without blocking training.
    }
  }

  Future<AudioPool> _criticalVoicePoolFor(String assetPath) {
    return _criticalVoicePools.putIfAbsent(
      assetPath,
      () => AudioPool.createFromAsset(
        path: assetPath,
        minPlayers: 1,
        maxPlayers: 1,
        playerMode: PlayerMode.mediaPlayer,
      ),
    );
  }

  Future<void> _playPooledVoiceSequence(List<String> assetPaths) async {
    final pools = await Future.wait([
      for (final assetPath in assetPaths) _criticalVoicePoolFor(assetPath),
    ]);
    for (var index = 0; index < pools.length; index++) {
      if (!mounted || _isExiting) return;
      final pool = pools[index];
      final isLast = index == pools.length - 1;
      StopFunction? stop;
      try {
        final duration = await pool.getDuration() ?? const Duration(seconds: 2);
        stop = await pool.start(volume: 0.95);
        final transitionLead = isLast
            ? Duration.zero
            : const Duration(milliseconds: 45);
        final waitDuration = duration > transitionLead
            ? duration - transitionLead
            : duration;
        await Future<void>.delayed(waitDuration);
      } on Exception {
        // Skip one damaged prompt and continue the critical sequence.
      } finally {
        await stop?.call();
      }
    }
  }

  Future<void> _disposeCriticalVoicePools() async {
    final pools = _criticalVoicePools.values.toList();
    _criticalVoicePools.clear();
    try {
      await Future.wait([
        for (final pool in pools) pool.then((it) => it.dispose()),
      ]);
    } on Exception {
      // A partially initialized pool should not block page disposal.
    }
  }

  void _startBodyDetectionCountdown() {
    if (_hasStartedCountdown || _bodyDetectionTimer != null) return;
    _bodyDetectionTimer = Timer(const Duration(milliseconds: 500), () {
      _bodyDetectionTimer = null;
      if (!mounted || _hasStartedCountdown) return;
      setState(() => _hasStartedCountdown = true);
      unawaited(_announceActionAndStart(_ActionAnnouncement.initial));
    });
  }

  void _resetBodyDetectionCountdown() {
    _flowGeneration += 1;
    _bodyDetectionTimer?.cancel();
    _bodyDetectionTimer = null;
    _bodyDetectionLossTimer?.cancel();
    _bodyDetectionLossTimer = null;
    _countdownTimer?.cancel();
    _countdownTimer = null;
    _restTimer?.cancel();
    _restTimer = null;
    _phase = _RecordingPhase.detecting;
    if (!mounted) return;
    setState(() {
      _hasStartedCountdown = false;
      _countdownSeconds = 3;
      _isCountingActive = false;
      _countingGateOpen = false;
    });
    unawaited(_recordingSession.setCountingEnabled(false));
  }

  void _syncBodyDetectionCountdown(RecordingSessionState state) {
    if ((state.status != RecordingStatus.ready &&
            state.status != RecordingStatus.recording) ||
        _phase == _RecordingPhase.announcingAction ||
        _phase == _RecordingPhase.training ||
        _phase == _RecordingPhase.completingAction ||
        _phase == _RecordingPhase.resting ||
        _phase == _RecordingPhase.completed) {
      return;
    }

    final fullBodyVisible = state.jumpState.isFullBodyVisible;
    if (fullBodyVisible && !_hasStartedCountdown) {
      _bodyDetectionLossTimer?.cancel();
      _bodyDetectionLossTimer = null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _startBodyDetectionCountdown();
      });
      return;
    }

    // Full-body detection only gates the start of the countdown. Once the
    // countdown has started, camera shake or a transient pose miss must not
    // send the user back to the detection screen.
    if (!fullBodyVisible &&
        !_hasStartedCountdown &&
        (_countdownTimer != null || _bodyDetectionTimer != null)) {
      _bodyDetectionLossTimer ??= Timer(const Duration(milliseconds: 800), () {
        _bodyDetectionLossTimer = null;
        if (!mounted || _recordingSession.value.jumpState.isFullBodyVisible) {
          return;
        }
        _resetBodyDetectionCountdown();
      });
    }
  }

  void _syncCountingGate(RecordingSessionState state) {
    final isMotionGuarded = state.jumpState.isCameraMotionGuarded;
    final isShaking = state.jumpState.isCameraShaking;
    if (isMotionGuarded != _wasCameraMotionGuarded ||
        isShaking != _wasCameraShaking) {
      debugPrint(
        '[MotionFlow] recordingState guarded=$isMotionGuarded '
        'warning=$isShaking activity=${state.jumpState.activity.name} '
        'counting=$_isCountingActive jumps=${state.jumpState.totalJumps} '
        'stabilityBanner=$isMotionGuarded',
      );
    }
    if (_isCountingActive &&
        !_isStopHoldActive &&
        !_isCompletingSession &&
        ((isMotionGuarded && !_wasCameraMotionGuarded) ||
            (isShaking && !_wasCameraShaking))) {
      final now = DateTime.now();
      final warningCooldownPassed =
          _lastStabilityWarningAt == null ||
          now.difference(_lastStabilityWarningAt!) >=
              const Duration(seconds: 5);
      if (warningCooldownPassed) {
        _lastStabilityWarningAt = now;
        debugPrint(
          '[MotionFlow] playStableVoice reason=motionWarning '
          'guarded=$isMotionGuarded warning=$isShaking',
        );
        unawaited(_playCriticalVoiceSequence([TrainingAudioAssets.keepStable]));
      }
    }
    _wasCameraMotionGuarded = isMotionGuarded;
    _wasCameraShaking = isShaking;

    _announceDailyGoalIfNeeded(state);
    final totalJumps = state.jumpState.totalJumps;
    final encouragement = _encouragementAssetFor(totalJumps);
    final now = DateTime.now();
    final cooldownPassed =
        _lastEncouragementAt == null ||
        now.difference(_lastEncouragementAt!) >= const Duration(seconds: 4);
    if (_isCountingActive &&
        encouragement != null &&
        totalJumps != _lastEncouragementJump &&
        cooldownPassed) {
      _lastEncouragementJump = totalJumps;
      _lastEncouragementAt = now;
      unawaited(_playVoice(encouragement));
    }

    final shouldCount =
        _isCountingActive &&
        state.status == RecordingStatus.recording &&
        !isShaking;
    if (shouldCount == _countingGateOpen) return;
    _countingGateOpen = shouldCount;
    unawaited(_recordingSession.setCountingEnabled(shouldCount));
  }

  void _announceDailyGoalIfNeeded(RecordingSessionState state) {
    final dailyGoal = _plan.dailyGoalJumps;
    if (_dailyGoalCuePlayed ||
        !_isCountingActive ||
        dailyGoal == null ||
        state.status != RecordingStatus.recording) {
      return;
    }
    final sessionJumps = math.max(
      0,
      state.jumpState.totalJumps - _sessionStartJumps,
    );
    if (_plan.todayJumpsBeforeSession + sessionJumps < dailyGoal) return;
    _dailyGoalCuePlayed = true;
    _showDailyGoalCompletionMessage();
    unawaited(
      _playCriticalVoiceSequence([TrainingAudioAssets.todayGoalCompleted]),
    );
  }

  void _showDailyGoalCompletionMessage() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _dailyGoalMessageTimer?.cancel();
      setState(() => _dailyGoalMessageVisible = true);
      _dailyGoalMessageTimer = Timer(const Duration(seconds: 3), () {
        if (mounted) setState(() => _dailyGoalMessageVisible = false);
      });
    });
  }

  String? _encouragementAssetFor(int totalJumps) {
    if (totalJumps <= 0 || totalJumps % 10 != 0) return null;
    switch ((totalJumps ~/ 10) % 5) {
      case 0:
        return TrainingAudioAssets.veryGood;
      case 1:
        return TrainingAudioAssets.good;
      case 2:
        return TrainingAudioAssets.goodRhythm;
      case 3:
        return TrainingAudioAssets.continueTraining;
      default:
        return TrainingAudioAssets.good;
    }
  }

  Future<void> _switchCamera() async {
    if (_isSwitchingCamera) return;

    setState(() => _isSwitchingCamera = true);
    try {
      await _recordingSession.switchCamera();
    } finally {
      if (mounted) {
        setState(() => _isSwitchingCamera = false);
      } else {
        _isSwitchingCamera = false;
      }
    }
  }

  Future<bool> _confirmExit() async {
    if (_isExiting || _isExitConfirmationShowing) return false;
    _isExitConfirmationShowing = true;
    try {
      final shouldExit = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (context) {
          return AlertDialog(
            title: Text(appLocalized(context, '退出跳绳')),
            content: Text(appLocalized(context, '确定要退出当前录制吗？')),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: Text(appLocalized(context, '取消')),
              ),
              FilledButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: Text(appLocalized(context, '退出')),
              ),
            ],
          );
        },
      );
      if (shouldExit == true && mounted) {
        setState(() => _isExiting = true);
        _flowGeneration += 1;
        _bodyDetectionTimer?.cancel();
        _countdownTimer?.cancel();
        _restTimer?.cancel();
        unawaited(_stopRecordingSessionForExit());
        if (mounted) {
          setState(() => _allowRoutePop = true);
          await WidgetsBinding.instance.endOfFrame;
          if (mounted) Navigator.of(context).pop();
        }
      }
    } finally {
      _isExitConfirmationShowing = false;
    }
    return false;
  }

  Future<void> _stopRecordingSessionForExit() async {
    try {
      await _recordingSession.stop();
    } catch (error) {
      debugPrint('[RecordingExit] Session stop failed: $error');
    }
  }

  Future<void> _stopAndOpenSummary(RecordingSessionState state) async {
    if (_isCompletingSession || state.status != RecordingStatus.recording) {
      return;
    }

    final completedCourseSequence =
        !_plan.hasCourseSequence || _phase == _RecordingPhase.completed;
    final completedGroups = _plan.mode == JumpTrainingMode.free
        ? 1
        : _completedGroups;
    final activeDurationAtStop = _activeDurationFor(state.elapsed);
    _isCompletingSession = true;
    _flowGeneration += 1;
    _restTimer?.cancel();
    _restTimer = null;
    _isCountingActive = false;
    _countingGateOpen = false;
    _phase = _RecordingPhase.completed;
    await _recordingSession.setCountingEnabled(false);
    await _playCriticalVoiceSequence([TrainingAudioAssets.sessionCompleted]);

    await _recordingSession.stop();
    if (!mounted) return;
    final finishedState = _recordingSession.value;
    final activeDuration = activeDurationAtStop;
    final averagePace = calculateAveragePace(
      jumps: finishedState.jumpState.totalJumps,
      duration: activeDuration,
    );
    final calories = estimateJumpRopeCalories(
      activeDuration: activeDuration,
      weightKg: widget.weightKg,
      bpm: averagePace,
    );
    final completedAt = DateTime.now();
    final record = TrainingRecord(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      startedAt: completedAt.subtract(finishedState.elapsed),
      endedAt: completedAt,
      jumps: finishedState.jumpState.totalJumps,
      duration: activeDuration,
      bpm: averagePace,
      calories: calories,
      mode: _plan.mode.name,
      groups: completedGroups,
      isOneMinuteChallenge: _plan.isOneMinuteChallenge,
      targetDurationSeconds: _plan.targetDuration?.inSeconds,
      targetJumps: _plan.targetJumps,
      targetBpm: _plan.targetBpm,
      courseId: completedCourseSequence ? _plan.courseId : null,
      courseDay: completedCourseSequence ? _plan.courseDay : null,
    );
    final isPersonalRecord =
        await widget.onSessionCompleted?.call(record) ?? false;
    if (!mounted) return;
    final summaryFuture = Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => RecordingSummaryPage(
          state: finishedState.copyWith(
            jumpState: finishedState.jumpState.copyWith(
              currentBpm: averagePace,
            ),
          ),
          plan: _plan,
          completedGroups: completedGroups,
          calories: calories,
          activeDuration: activeDuration,
          isPersonalRecord: isPersonalRecord,
        ),
      ),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(
        ReviewPromptService.instance.markCountedAndMaybeRequest(record.jumps),
      );
    });
    await summaryFuture;
  }

  Future<void> _beginNextGroup() async {
    if (!mounted || _isCompletingSession) return;
    setState(() {
      _currentGroup += 1;
      _currentBlockIndex = 0;
      _restSecondsRemaining = 0;
      _isCountingActive = false;
      _countingGateOpen = false;
      _isEndingRest = false;
    });
    await _announceActionAndStart(_ActionAnnouncement.nextGroup);
  }

  Future<void> _beginRest() async {
    if (!mounted || _isCompletingSession) return;
    _restTimer?.cancel();
    _restSecondsRemaining = _plan.restDuration.inSeconds;
    setState(() {
      _isEndingRest = false;
      _isCountingActive = false;
      _phase = _RecordingPhase.resting;
      _countingGateOpen = false;
    });
    await _recordingSession.setCountingEnabled(false);
    await _playCriticalVoiceSequence([
      TrainingAudioAssets.rest,
      ?TrainingAudioAssets.numberAudioByValue[_plan.restDuration.inSeconds],
      TrainingAudioAssets.secondUnit,
    ]);
    if (!mounted ||
        _isExiting ||
        _isCompletingSession ||
        _phase != _RecordingPhase.resting ||
        _isEndingRest) {
      return;
    }
    _restStartedElapsed = _recordingSession.value.elapsed;

    _restTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_restSecondsRemaining <= 1) {
        timer.cancel();
        _restTimer = null;
        unawaited(_finishRestAndBeginNextGroup());
        return;
      }
      setState(() => _restSecondsRemaining -= 1);
    });
  }

  Future<void> _finishRestAndBeginNextGroup() async {
    if (!mounted ||
        _phase != _RecordingPhase.resting ||
        _isEndingRest ||
        _isExiting ||
        _isCompletingSession) {
      return;
    }
    _restTimer?.cancel();
    _restTimer = null;
    _completeRestDuration();
    setState(() {
      _isEndingRest = true;
      _restSecondsRemaining = 0;
    });
    await _playCriticalVoiceSequence([TrainingAudioAssets.breakOver]);
    if (!mounted || _isExiting || _isCompletingSession) return;
    await _beginNextGroup();
  }

  void _completeRestDuration() {
    final restStarted = _restStartedElapsed;
    if (restStarted == null) return;
    final elapsed = _recordingSession.value.elapsed - restStarted;
    _completedRestDuration += elapsed;
    _restStartedElapsed = null;
  }

  Duration _activeDurationFor(Duration elapsed) {
    if (_plan.mode != JumpTrainingMode.free) {
      var active = _completedActionDuration;
      if (_phase == _RecordingPhase.training) {
        final current = elapsed - _groupStartElapsed;
        if (!current.isNegative) active += current;
      }
      return active;
    }
    var restDuration = _completedRestDuration;
    final restStarted = _restStartedElapsed;
    if (restStarted != null) {
      restDuration += elapsed - restStarted;
    }
    final active = elapsed - restDuration;
    return active.isNegative ? Duration.zero : active;
  }

  void _completeCurrentAction() {
    if (_isTransitioningGroup || _isCompletingSession) return;
    _isTransitioningGroup = true;
    final state = _recordingSession.value;
    final actionDuration = state.elapsed - _groupStartElapsed;
    if (!actionDuration.isNegative) {
      _completedActionDuration += actionDuration;
    }
    final completesCurrentGroup =
        !_plan.hasCourseSequence ||
        _currentBlockIndex == _plan.courseBlocks.length - 1;
    if (completesCurrentGroup) {
      _completedGroups += 1;
    }
    _isCountingActive = false;
    _countingGateOpen = false;
    _phase = _RecordingPhase.completingAction;
    unawaited(_recordingSession.setCountingEnabled(false));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _isExiting) return;
      setState(() {});
      unawaited(_finishCurrentActionTransition());
    });
  }

  Future<void> _finishCurrentActionTransition() async {
    await _playCriticalVoiceSequence([TrainingAudioAssets.actionCompleted]);
    if (!mounted || _isExiting || _isCompletingSession) return;

    if (_plan.hasCourseSequence &&
        _currentBlockIndex < _plan.courseBlocks.length - 1) {
      setState(() => _currentBlockIndex += 1);
      await _announceActionAndStart(_ActionAnnouncement.nextAction);
      return;
    }

    if (_completedGroups >= _plan.repeatCount) {
      setState(() => _phase = _RecordingPhase.completed);
      await _stopAndOpenSummary(_recordingSession.value);
      return;
    }

    if (_plan.restDuration > Duration.zero) {
      await _beginRest();
    } else {
      await _beginNextGroup();
    }
  }

  void _syncPlanCompletion(RecordingSessionState state) {
    if (!_isCountingActive ||
        _isCompletingSession ||
        _phase != _RecordingPhase.training ||
        state.status != RecordingStatus.recording) {
      return;
    }

    final groupElapsed = state.elapsed - _groupStartElapsed;
    final groupJumps = state.jumpState.totalJumps - _groupStartJumps;
    final block = _currentExecutionBlock;
    _announceLastTenIfNeeded(block, groupElapsed, groupJumps);
    final isComplete = block == null
        ? _plan.isGroupComplete(
            groupElapsed: groupElapsed,
            groupJumps: groupJumps,
          )
        : switch (block.type) {
            WorkoutBlockType.jumpCount => groupJumps >= block.value,
            WorkoutBlockType.timedExercise || WorkoutBlockType.rest =>
              groupElapsed >= Duration(seconds: block.value),
          };
    if (isComplete) {
      _completeCurrentAction();
    }
  }

  void _announceLastTenIfNeeded(
    WorkoutBlock? block,
    Duration groupElapsed,
    int groupJumps,
  ) {
    if (_lastTenCuePlayed || block == null || block.value <= 10) return;
    final shouldAnnounce = switch (block.type) {
      WorkoutBlockType.jumpCount => block.value - groupJumps <= 10,
      WorkoutBlockType.timedExercise ||
      WorkoutBlockType.rest => block.value - groupElapsed.inSeconds <= 10,
    };
    if (!shouldAnnounce) return;
    _lastTenCuePlayed = true;
    final asset = block.type == WorkoutBlockType.jumpCount
        ? TrainingAudioAssets.lastTenTimes
        : TrainingAudioAssets.lastTenSeconds;
    unawaited(_playCriticalVoiceSequence([asset]));
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return PopScope(
      canPop: _allowRoutePop,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          unawaited(_confirmExit());
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              AppHeader(
                title: appLocalized(
                  context,
                  _plan.hasCourseSequence ? '正在训练' : '正在跳绳',
                ),
                showBack: true,
                showLogo: false,
                includeTopInset: false,
                onBack: () {
                  unawaited(_confirmExit());
                },
              ),
              Expanded(
                child: ValueListenableBuilder<RecordingSessionState>(
                  valueListenable: _recordingSession,
                  builder: (context, recordingState, _) {
                    final fullBodyVisible =
                        recordingState.jumpState.isFullBodyVisible;
                    final executionBlock = _currentExecutionBlock;
                    final isHomepagePacePlan =
                        !_plan.hasCourseSequence &&
                        _plan.mode == JumpTrainingMode.targetPace &&
                        _plan.targetBpm != null;
                    final announcementLabel =
                        switch (_currentActionAnnouncement) {
                          _ActionAnnouncement.initial => '准备开始',
                          _ActionAnnouncement.nextAction => '下一个动作',
                          _ActionAnnouncement.nextGroup => '下一组',
                        };
                    _syncBodyDetectionCountdown(recordingState);
                    _syncPlanCompletion(recordingState);
                    _syncCountingGate(recordingState);

                    return Stack(
                      children: [
                        Positioned.fill(
                          child: Container(
                            key: const Key('recording-preview-surface'),
                            clipBehavior: Clip.hardEdge,
                            decoration: const BoxDecoration(
                              gradient: LinearGradient(
                                colors: [Color(0xff07090a), Color(0xff34251d)],
                                begin: Alignment.topCenter,
                                end: Alignment.bottomRight,
                              ),
                            ),
                            child: _recordingSession.buildPreview(
                              showPoseOverlay: _showPoseOverlay,
                            ),
                          ),
                        ),
                        Positioned.fill(
                          child: Container(
                            color: Colors.black.withValues(alpha: 0.12),
                          ),
                        ),
                        Positioned(
                          left: 20,
                          right: 20,
                          top: 16,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  RecordingIconButton(
                                    key: const Key('camera-switch-button'),
                                    icon: Icons.cameraswitch_rounded,
                                    tooltip: '切换摄像头',
                                    onPressed: _switchCamera,
                                  ),
                                  const SizedBox(width: 8),
                                  RecordingIconButton(
                                    key: const Key('pose-overlay-toggle'),
                                    icon: Icons.accessibility_new_rounded,
                                    tooltip: _showPoseOverlay
                                        ? '隐藏人体描线'
                                        : '显示人体描线',
                                    showSlash: !_showPoseOverlay,
                                    onPressed: _togglePoseOverlay,
                                  ),
                                ],
                              ),
                              RecordingBadge(status: recordingState.status),
                            ],
                          ),
                        ),
                        if (recordingState.jumpState.isCameraMotionGuarded)
                          Positioned(
                            left: 36,
                            right: 36,
                            top: 84,
                            child: const ShakeWarningBanner(),
                          ),
                        if (!_hasStartedCountdown && !_isCountingActive)
                          const Positioned.fill(
                            child: IgnorePointer(
                              child: Center(
                                child: Opacity(opacity: 0.34, child: Reticle()),
                              ),
                            ),
                          ),
                        if ((recordingState.status == RecordingStatus.ready ||
                                recordingState.status ==
                                    RecordingStatus.recording) &&
                            !fullBodyVisible &&
                            !_hasStartedCountdown &&
                            !_isCountingActive)
                          const Positioned(
                            left: 24,
                            right: 24,
                            top: 92,
                            child: BodyDetectionHint(),
                          ),
                        if (_plan.repeatCount > 1 &&
                            (_phase == _RecordingPhase.training ||
                                _phase == _RecordingPhase.resting))
                          Positioned(
                            top: 84,
                            left: 20,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.42),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 7,
                                ),
                                child: Text(
                                  appLocalized(
                                    context,
                                    '第 $_currentGroup / ${_plan.repeatCount} 组',
                                  ),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        if (_currentCourseBlock case final block?)
                          Positioned(
                            top: 84,
                            right: 20,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.62),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 7,
                                ),
                                child: Text(
                                  appLocalized(
                                    context,
                                    '${block.title} · ${block.targetLabel}  '
                                    '动作 ${_currentBlockIndex + 1}/${_plan.courseBlocks.length}',
                                  ),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        if (_phase == _RecordingPhase.resting)
                          Positioned.fill(
                            child: Container(
                              color: Colors.black.withValues(alpha: 0.18),
                              alignment: Alignment.center,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    appLocalized(context, '休息中'),
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 24,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    '$_restSecondsRemaining',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 72,
                                      height: 1,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                  const SizedBox(height: 24),
                                  OutlinedButton.icon(
                                    key: const Key('skip-rest-button'),
                                    onPressed: _isEndingRest
                                        ? null
                                        : () => unawaited(
                                            _finishRestAndBeginNextGroup(),
                                          ),
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: Colors.white,
                                      disabledForegroundColor: Colors.white54,
                                      side: BorderSide(
                                        color: Colors.white.withValues(
                                          alpha: 0.72,
                                        ),
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 22,
                                        vertical: 12,
                                      ),
                                      shape: const StadiumBorder(),
                                    ),
                                    icon: const Icon(
                                      Icons.skip_next_rounded,
                                      size: 20,
                                    ),
                                    label: Text(
                                      appLocalized(context, '跳过休息'),
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        if (_phase == _RecordingPhase.announcingAction)
                          Positioned.fill(
                            child: ActionAnnouncementOverlay(
                              stageLabel: announcementLabel,
                              actionTitle: executionBlock?.title ?? '跳绳',
                              targetLabel: isHomepagePacePlan
                                  ? '${_plan.targetBpm} 次/分'
                                  : executionBlock?.targetLabel ?? '自由训练',
                            ),
                          ),
                        if (_countdownSeconds > 0 && _hasStartedCountdown)
                          Positioned.fill(
                            child: Container(
                              color: Colors.black.withValues(alpha: 0.16),
                              alignment: Alignment.center,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    appLocalized(context, '准备中'),
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 18,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                  Text(
                                    '$_countdownSeconds',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 88,
                                      height: 1,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        if (_dailyGoalMessageVisible)
                          Positioned.fill(
                            child: IgnorePointer(
                              child: Center(
                                child: Container(
                                  key: const Key(
                                    'daily-goal-completed-message',
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 28,
                                    vertical: 18,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.72),
                                    borderRadius: BorderRadius.circular(18),
                                    border: Border.all(
                                      color: AppColors.orange.withValues(
                                        alpha: 0.75,
                                      ),
                                    ),
                                  ),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.check_circle_rounded,
                                        color: AppColors.orange,
                                        size: 34,
                                      ),
                                      SizedBox(height: 8),
                                      Text(
                                        appLocalized(context, '今日目标已完成'),
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 22,
                                          fontWeight: FontWeight.w700,
                                          fontFamily: Platform.isIOS
                                              ? 'PingFang SC'
                                              : null,
                                          fontFamilyFallback: const [
                                            'PingFang TC',
                                            'Noto Sans CJK SC',
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        if (recordingState.status ==
                            RecordingStatus.initializing)
                          const Center(
                            child: CircularProgressIndicator(
                              color: AppColors.orange,
                            ),
                          ),
                        if (recordingState.status == RecordingStatus.failed)
                          Positioned(
                            left: 24,
                            right: 24,
                            bottom: 188 + bottomInset,
                            child: Text(
                              appLocalized(
                                context,
                                recordingState.errorMessage ?? '录制初始化失败',
                              ),
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: Colors.white),
                            ),
                          ),
                        if (_isCountingActive ||
                            _phase == _RecordingPhase.resting ||
                            _phase == _RecordingPhase.completed)
                          Positioned(
                            key: const ValueKey('recording-dashboard-layer'),
                            left: 16,
                            right: 16,
                            bottom: math.max(0, bottomInset - 8),
                            child: RecordingDashboard(
                              key: const ValueKey('recording-dashboard'),
                              state: recordingState,
                              onStop: () => _stopAndOpenSummary(recordingState),
                              onStopHoldChanged: (isHolding) {
                                _isStopHoldActive = isHolding;
                              },
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ActionAnnouncementOverlay extends StatelessWidget {
  const ActionAnnouncementOverlay({
    required this.stageLabel,
    required this.actionTitle,
    required this.targetLabel,
    super.key,
  });

  final String stageLabel;
  final String actionTitle;
  final String targetLabel;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: ColoredBox(
        key: const Key('action-announcement-overlay'),
        color: Colors.black.withValues(alpha: 0.34),
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  appLocalized(context, stageLabel),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.82),
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  appLocalized(context, actionTitle),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 56,
                    height: 1.05,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 18),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.orange,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    appLocalized(context, targetLabel),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class RecordingIconButton extends StatelessWidget {
  const RecordingIconButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.showSlash = false,
    super.key,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  final bool showSlash;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: onPressed,
      tooltip: appLocalized(context, tooltip),
      style: IconButton.styleFrom(
        backgroundColor: Colors.black.withValues(alpha: 0.36),
        foregroundColor: Colors.white,
        fixedSize: const Size(48, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      icon: showSlash
          ? SizedBox(
              width: 24,
              height: 24,
              child: Stack(
                alignment: Alignment.center,
                fit: StackFit.expand,
                children: [
                  Icon(icon, size: 22),
                  const CustomPaint(painter: _IconSlashPainter()),
                ],
              ),
            )
          : Icon(icon, size: 22),
    );
  }
}

class _IconSlashPainter extends CustomPainter {
  const _IconSlashPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final start = Offset(size.width * 0.12, size.height * 0.12);
    final end = Offset(size.width * 0.88, size.height * 0.88);
    canvas.drawLine(
      start,
      end,
      Paint()
        ..color = Colors.white
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _IconSlashPainter oldDelegate) => false;
}

class RecordingBadge extends StatelessWidget {
  const RecordingBadge({required this.status, super.key});

  final RecordingStatus status;

  @override
  Widget build(BuildContext context) {
    final label = switch (status) {
      RecordingStatus.initializing => '准备中',
      RecordingStatus.ready => '等待开始',
      RecordingStatus.recording => '录制中',
      RecordingStatus.finished => '已保存',
      RecordingStatus.failed => '需重试',
      RecordingStatus.idle => '待开始',
    };
    final color = status == RecordingStatus.failed
        ? AppColors.danger
        : AppColors.orange;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 9),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.42),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircleAvatar(radius: 4, backgroundColor: color),
          const SizedBox(width: 8),
          Text(
            appLocalized(context, label),
            style: TextStyle(
              color: color,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class ShakeWarningBanner extends StatelessWidget {
  const ShakeWarningBanner({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.72),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.video_stable_rounded, color: Colors.white, size: 20),
            SizedBox(width: 10),
            Flexible(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    appLocalized(context, '抖动幅度过大，请保持设备稳定'),
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  SizedBox(height: 2),
                  Text(
                    appLocalized(context, '稳定后将自动继续计数'),
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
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
}

class BodyDetectionHint extends StatelessWidget {
  const BodyDetectionHint({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.62),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Text(
          appLocalized(context, '请将全身入镜'),
          style: TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class Reticle extends StatelessWidget {
  const Reticle({super.key});

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: SizedBox(
        width: 340,
        height: 620,
        child: Image.asset('assets/outline.png', fit: BoxFit.contain),
      ),
    );
  }
}

class PoseOverlayLayer extends StatelessWidget {
  const PoseOverlayLayer({
    required this.show,
    required this.poseOverlay,
    required this.mirrorX,
    super.key,
  });

  final bool show;
  final PoseOverlayData? poseOverlay;
  final bool mirrorX;

  @override
  Widget build(BuildContext context) {
    final overlay = poseOverlay;
    if (!show || overlay == null) return const SizedBox.shrink();
    return IgnorePointer(
      child: CustomPaint(
        key: const Key('pose-overlay-paint'),
        painter: PoseOverlayPainter(poseOverlay: overlay, mirrorX: mirrorX),
      ),
    );
  }
}

class PoseOverlayPainter extends CustomPainter {
  const PoseOverlayPainter({required this.poseOverlay, required this.mirrorX});

  final PoseOverlayData poseOverlay;
  final bool mirrorX;

  static const _connections = <List<PoseLandmarkType>>[
    [PoseLandmarkType.leftShoulder, PoseLandmarkType.rightShoulder],
    [PoseLandmarkType.leftShoulder, PoseLandmarkType.leftElbow],
    [PoseLandmarkType.leftElbow, PoseLandmarkType.leftWrist],
    [PoseLandmarkType.rightShoulder, PoseLandmarkType.rightElbow],
    [PoseLandmarkType.rightElbow, PoseLandmarkType.rightWrist],
    [PoseLandmarkType.leftShoulder, PoseLandmarkType.leftHip],
    [PoseLandmarkType.rightShoulder, PoseLandmarkType.rightHip],
    [PoseLandmarkType.leftHip, PoseLandmarkType.rightHip],
    [PoseLandmarkType.leftHip, PoseLandmarkType.leftKnee],
    [PoseLandmarkType.leftKnee, PoseLandmarkType.leftAnkle],
    [PoseLandmarkType.rightHip, PoseLandmarkType.rightKnee],
    [PoseLandmarkType.rightKnee, PoseLandmarkType.rightAnkle],
  ];

  @override
  void paint(Canvas canvas, Size size) {
    Offset? screenPoint(PoseLandmarkType type) {
      final normalized = poseOverlay.landmarks[type];
      if (normalized == null) return null;
      final x = mirrorX ? 1 - normalized.dx : normalized.dx;
      return Offset(x * size.width, normalized.dy * size.height);
    }

    final glowPaint = Paint()
      ..color = const Color(0x554fff00)
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round
      ..isAntiAlias = true;
    final linePaint = Paint()
      ..color = const Color(0xffb6ff36)
      ..strokeWidth = 2.8
      ..strokeCap = StrokeCap.round
      ..isAntiAlias = true;

    void drawSegment(Offset start, Offset end, {double opacity = 1}) {
      final visibleOpacity = opacity.clamp(0.0, 1.0).toDouble();
      glowPaint.color = const Color(
        0x554fff00,
      ).withValues(alpha: (0x55 / 255) * visibleOpacity);
      linePaint.color = const Color(
        0xffb6ff36,
      ).withValues(alpha: visibleOpacity);
      canvas.drawLine(start, end, glowPaint);
      canvas.drawLine(start, end, linePaint);
    }

    for (final connection in _connections) {
      final start = screenPoint(connection[0]);
      final end = screenPoint(connection[1]);
      if (start != null && end != null) {
        drawSegment(
          start,
          end,
          opacity: math
              .min(
                poseOverlay.opacityFor(connection[0]),
                poseOverlay.opacityFor(connection[1]),
              )
              .toDouble(),
        );
      }
    }

    final nose = screenPoint(PoseLandmarkType.nose);
    final leftShoulder = screenPoint(PoseLandmarkType.leftShoulder);
    final rightShoulder = screenPoint(PoseLandmarkType.rightShoulder);
    if (nose != null && leftShoulder != null && rightShoulder != null) {
      drawSegment(
        nose,
        Offset(
          (leftShoulder.dx + rightShoulder.dx) / 2,
          (leftShoulder.dy + rightShoulder.dy) / 2,
        ),
        opacity: math
            .min(
              poseOverlay.opacityFor(PoseLandmarkType.nose),
              math.min(
                poseOverlay.opacityFor(PoseLandmarkType.leftShoulder),
                poseOverlay.opacityFor(PoseLandmarkType.rightShoulder),
              ),
            )
            .toDouble(),
      );
    } else if (nose != null && leftShoulder != null) {
      drawSegment(
        nose,
        leftShoulder,
        opacity: math
            .min(
              poseOverlay.opacityFor(PoseLandmarkType.nose),
              poseOverlay.opacityFor(PoseLandmarkType.leftShoulder),
            )
            .toDouble(),
      );
    } else if (nose != null && rightShoulder != null) {
      drawSegment(
        nose,
        rightShoulder,
        opacity: math
            .min(
              poseOverlay.opacityFor(PoseLandmarkType.nose),
              poseOverlay.opacityFor(PoseLandmarkType.rightShoulder),
            )
            .toDouble(),
      );
    }

    final outerDotPaint = Paint()
      ..color = const Color(0xff222820)
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;
    final borderPaint = Paint()
      ..color = const Color(0xffd8e2d0)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..isAntiAlias = true;
    final innerDotPaint = Paint()
      ..color = const Color(0xfff6fff0)
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    for (final type in poseOverlay.landmarks.keys) {
      final point = screenPoint(type);
      if (point == null) continue;
      final opacity = poseOverlay.opacityFor(type).clamp(0.0, 1.0).toDouble();
      outerDotPaint.color = const Color(0xff222820).withValues(alpha: opacity);
      borderPaint.color = const Color(0xffd8e2d0).withValues(alpha: opacity);
      innerDotPaint.color = const Color(0xfff6fff0).withValues(alpha: opacity);
      canvas.drawCircle(point, 4.5, outerDotPaint);
      canvas.drawCircle(point, 4.5, borderPaint);
      canvas.drawCircle(point, 2.2, innerDotPaint);
    }
  }

  @override
  bool shouldRepaint(covariant PoseOverlayPainter oldDelegate) =>
      oldDelegate.poseOverlay != poseOverlay || oldDelegate.mirrorX != mirrorX;
}

class HumanGuidePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final human = Path()
      ..addOval(
        Rect.fromCenter(
          center: Offset(size.width * 0.5, size.height * 0.13),
          width: size.width * 0.22,
          height: size.width * 0.22,
        ),
      )
      ..addRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(
            size.width * 0.37,
            size.height * 0.25,
            size.width * 0.63,
            size.height * 0.59,
          ),
          Radius.circular(size.width * 0.08),
        ),
      )
      ..moveTo(size.width * 0.39, size.height * 0.29)
      ..quadraticBezierTo(
        size.width * 0.25,
        size.height * 0.39,
        size.width * 0.19,
        size.height * 0.61,
      )
      ..quadraticBezierTo(
        size.width * 0.18,
        size.height * 0.67,
        size.width * 0.24,
        size.height * 0.68,
      )
      ..quadraticBezierTo(
        size.width * 0.30,
        size.height * 0.69,
        size.width * 0.34,
        size.height * 0.62,
      )
      ..quadraticBezierTo(
        size.width * 0.39,
        size.height * 0.47,
        size.width * 0.46,
        size.height * 0.35,
      )
      ..close()
      ..moveTo(size.width * 0.61, size.height * 0.29)
      ..quadraticBezierTo(
        size.width * 0.75,
        size.height * 0.39,
        size.width * 0.81,
        size.height * 0.61,
      )
      ..quadraticBezierTo(
        size.width * 0.82,
        size.height * 0.67,
        size.width * 0.76,
        size.height * 0.68,
      )
      ..quadraticBezierTo(
        size.width * 0.70,
        size.height * 0.69,
        size.width * 0.66,
        size.height * 0.62,
      )
      ..quadraticBezierTo(
        size.width * 0.61,
        size.height * 0.47,
        size.width * 0.54,
        size.height * 0.35,
      )
      ..close()
      ..moveTo(size.width * 0.45, size.height * 0.54)
      ..quadraticBezierTo(
        size.width * 0.39,
        size.height * 0.73,
        size.width * 0.34,
        size.height * 0.93,
      )
      ..quadraticBezierTo(
        size.width * 0.33,
        size.height * 0.98,
        size.width * 0.40,
        size.height * 0.98,
      )
      ..quadraticBezierTo(
        size.width * 0.47,
        size.height * 0.97,
        size.width * 0.50,
        size.height * 0.70,
      )
      ..close()
      ..moveTo(size.width * 0.55, size.height * 0.54)
      ..quadraticBezierTo(
        size.width * 0.61,
        size.height * 0.73,
        size.width * 0.66,
        size.height * 0.93,
      )
      ..quadraticBezierTo(
        size.width * 0.67,
        size.height * 0.98,
        size.width * 0.60,
        size.height * 0.98,
      )
      ..quadraticBezierTo(
        size.width * 0.53,
        size.height * 0.97,
        size.width * 0.50,
        size.height * 0.70,
      )
      ..close();

    canvas.drawPath(
      human,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.20)
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );

    final framePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.70)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    const inset = 10.0;
    const length = 42.0;
    final frame = Path()
      ..moveTo(inset, inset + length)
      ..lineTo(inset, inset)
      ..lineTo(inset + length, inset)
      ..moveTo(size.width - inset - length, inset)
      ..lineTo(size.width - inset, inset)
      ..lineTo(size.width - inset, inset + length)
      ..moveTo(inset, size.height - inset - length)
      ..lineTo(inset, size.height - inset)
      ..lineTo(inset + length, size.height - inset)
      ..moveTo(size.width - inset - length, size.height - inset)
      ..lineTo(size.width - inset, size.height - inset)
      ..lineTo(size.width - inset, size.height - inset - length);
    canvas.drawPath(frame, framePaint);
  }

  @override
  bool shouldRepaint(covariant HumanGuidePainter oldDelegate) => false;
}

class ReticlePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final framePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.9)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final bodyPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.42)
      ..style = PaintingStyle.fill;

    canvas.drawCircle(
      Offset(size.width / 2, size.height * 0.18),
      size.width * 0.17,
      bodyPaint,
    );

    final torso = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(size.width / 2, size.height * 0.44),
        width: size.width * 0.38,
        height: size.height * 0.30,
      ),
      const Radius.circular(80),
    );
    canvas.drawRRect(torso, bodyPaint);

    final leftArm = Path()
      ..moveTo(size.width * 0.39, size.height * 0.32)
      ..quadraticBezierTo(
        size.width * 0.24,
        size.height * 0.43,
        size.width * 0.18,
        size.height * 0.62,
      )
      ..quadraticBezierTo(
        size.width * 0.15,
        size.height * 0.70,
        size.width * 0.23,
        size.height * 0.72,
      )
      ..quadraticBezierTo(
        size.width * 0.30,
        size.height * 0.70,
        size.width * 0.34,
        size.height * 0.62,
      )
      ..quadraticBezierTo(
        size.width * 0.38,
        size.height * 0.48,
        size.width * 0.48,
        size.height * 0.36,
      )
      ..close();
    canvas.drawPath(leftArm, bodyPaint);

    final rightArm = Path()
      ..moveTo(size.width * 0.61, size.height * 0.32)
      ..quadraticBezierTo(
        size.width * 0.76,
        size.height * 0.43,
        size.width * 0.82,
        size.height * 0.62,
      )
      ..quadraticBezierTo(
        size.width * 0.85,
        size.height * 0.70,
        size.width * 0.77,
        size.height * 0.72,
      )
      ..quadraticBezierTo(
        size.width * 0.70,
        size.height * 0.70,
        size.width * 0.66,
        size.height * 0.62,
      )
      ..quadraticBezierTo(
        size.width * 0.62,
        size.height * 0.48,
        size.width * 0.52,
        size.height * 0.36,
      )
      ..close();
    canvas.drawPath(rightArm, bodyPaint);

    final leftLeg = Path()
      ..moveTo(size.width * 0.47, size.height * 0.56)
      ..quadraticBezierTo(
        size.width * 0.40,
        size.height * 0.76,
        size.width * 0.34,
        size.height * 0.94,
      )
      ..quadraticBezierTo(
        size.width * 0.32,
        size.height * 0.99,
        size.width * 0.40,
        size.height * 0.99,
      )
      ..quadraticBezierTo(
        size.width * 0.47,
        size.height * 0.98,
        size.width * 0.50,
        size.height * 0.72,
      )
      ..close();
    canvas.drawPath(leftLeg, bodyPaint);

    final rightLeg = Path()
      ..moveTo(size.width * 0.53, size.height * 0.56)
      ..quadraticBezierTo(
        size.width * 0.60,
        size.height * 0.76,
        size.width * 0.66,
        size.height * 0.94,
      )
      ..quadraticBezierTo(
        size.width * 0.68,
        size.height * 0.99,
        size.width * 0.60,
        size.height * 0.99,
      )
      ..quadraticBezierTo(
        size.width * 0.53,
        size.height * 0.98,
        size.width * 0.50,
        size.height * 0.72,
      )
      ..close();
    canvas.drawPath(rightLeg, bodyPaint);

    const inset = 10.0;
    const length = 48.0;
    canvas.drawLine(
      const Offset(inset, inset + length),
      const Offset(inset, inset),
      framePaint,
    );
    canvas.drawLine(
      const Offset(inset, inset),
      const Offset(inset + length, inset),
      framePaint,
    );
    canvas.drawLine(
      Offset(size.width - inset - length, inset),
      Offset(size.width - inset, inset),
      framePaint,
    );
    canvas.drawLine(
      Offset(size.width - inset, inset),
      Offset(size.width - inset, inset + length),
      framePaint,
    );
    canvas.drawLine(
      Offset(inset, size.height - inset - length),
      Offset(inset, size.height - inset),
      framePaint,
    );
    canvas.drawLine(
      Offset(inset, size.height - inset),
      Offset(inset + length, size.height - inset),
      framePaint,
    );
    canvas.drawLine(
      Offset(size.width - inset - length, size.height - inset),
      Offset(size.width - inset, size.height - inset),
      framePaint,
    );
    canvas.drawLine(
      Offset(size.width - inset, size.height - inset - length),
      Offset(size.width - inset, size.height - inset),
      framePaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class RecordingDashboard extends StatefulWidget {
  const RecordingDashboard({
    required this.state,
    required this.onStop,
    required this.onStopHoldChanged,
    super.key,
  });

  final RecordingSessionState state;
  final Future<void> Function() onStop;
  final ValueChanged<bool> onStopHoldChanged;

  @override
  State<RecordingDashboard> createState() => _RecordingDashboardState();
}

class _RecordingDashboardState extends State<RecordingDashboard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _countScaleController = AnimationController(
    vsync: this,
    value: 1,
    duration: const Duration(milliseconds: 110),
  );
  late final Animation<double> _countScale = Tween<double>(begin: 1.14, end: 1)
      .animate(
        CurvedAnimation(parent: _countScaleController, curve: Curves.easeOut),
      );
  @override
  void didUpdateWidget(covariant RecordingDashboard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.state.jumpState.totalJumps >
        oldWidget.state.jumpState.totalJumps) {
      _countScaleController.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _countScaleController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final jumpState = state.jumpState;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.3)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: RepaintBoundary(
                  child: ScaleTransition(
                    scale: _countScale,
                    child: RecordingMetric(
                      icon: Icons.looks_one_rounded,
                      label: '次数',
                      value: jumpState.totalJumps.toString(),
                      unit: '次',
                    ),
                  ),
                ),
              ),
              Container(
                width: 1,
                height: 52,
                color: AppColors.text.withValues(alpha: 0.1),
              ),
              Expanded(
                child: RecordingMetric(
                  icon: Icons.timer_rounded,
                  label: '时长',
                  value: formatElapsedDuration(state.elapsed),
                  unit: '',
                ),
              ),
              Container(
                width: 1,
                height: 52,
                color: AppColors.text.withValues(alpha: 0.1),
              ),
              Expanded(
                child: RecordingMetric(
                  icon: Icons.speed_rounded,
                  label: '速度',
                  value: jumpState.currentBpm.toString(),
                  unit: '次/分',
                ),
              ),
              const SizedBox(width: 12),
              _HoldToStopButton(
                enabled: state.status == RecordingStatus.recording,
                finished: state.status == RecordingStatus.finished,
                onLongPress: widget.onStop,
                onHoldChanged: widget.onStopHoldChanged,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HoldToStopButton extends StatefulWidget {
  const _HoldToStopButton({
    required this.enabled,
    required this.finished,
    required this.onLongPress,
    required this.onHoldChanged,
  });

  final bool enabled;
  final bool finished;
  final Future<void> Function() onLongPress;
  final ValueChanged<bool> onHoldChanged;

  @override
  State<_HoldToStopButton> createState() => _HoldToStopButtonState();
}

class _HoldToStopButtonState extends State<_HoldToStopButton>
    with SingleTickerProviderStateMixin {
  static const _holdDuration = Duration(milliseconds: 1200);

  late final AnimationController _progressController = AnimationController(
    vsync: this,
    duration: _holdDuration,
  )..addStatusListener(_handleProgressStatus);
  Timer? _completionTimer;
  bool _didComplete = false;
  bool _holdActive = false;

  @override
  void dispose() {
    if (_holdActive) widget.onHoldChanged(false);
    _completionTimer?.cancel();
    _progressController.dispose();
    super.dispose();
  }

  void _handleProgressStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed || _didComplete || !_holdActive) {
      return;
    }
    _completeHold();
  }

  void _completeHold() {
    if (_didComplete || !_holdActive) return;
    _didComplete = true;
    _holdActive = false;
    widget.onHoldChanged(false);
    _completionTimer?.cancel();
    _completionTimer = null;
    unawaited(widget.onLongPress());
  }

  void _startHold() {
    if (!widget.enabled || _holdActive) return;
    _didComplete = false;
    _holdActive = true;
    widget.onHoldChanged(true);
    _completionTimer?.cancel();
    _completionTimer = Timer(_holdDuration, _completeHold);
    _progressController.forward(from: 0);
  }

  void _cancelHold() {
    if (_didComplete || !_holdActive) return;
    _holdActive = false;
    widget.onHoldChanged(false);
    _completionTimer?.cancel();
    _completionTimer = null;
    _progressController.stop();
    _progressController.reset();
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: widget.enabled ? (_) => _startHold() : null,
      onPointerUp: widget.enabled ? (_) => _cancelHold() : null,
      // Camera/motion updates can cause iOS to cancel the active pointer even
      // though the user is still pressing. Ending the recording has priority,
      // so the independent hold timer continues through PointerCancel.
      onPointerCancel: widget.enabled ? (_) {} : null,
      child: Semantics(
        button: true,
        label: appLocalized(context, widget.enabled ? '长按结束' : '已结束'),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedBuilder(
              animation: _progressController,
              builder: (context, child) {
                return CustomPaint(
                  painter: _HoldProgressPainter(_progressController.value),
                  child: child,
                );
              },
              child: Container(
                width: 64,
                height: 64,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: AppColors.orange.withValues(alpha: 0.45),
                  ),
                ),
                child: Container(
                  decoration: BoxDecoration(
                    color: AppColors.orange,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Center(
                    child: Icon(
                      widget.finished
                          ? Icons.check_rounded
                          : Icons.stop_rounded,
                      color: Colors.white,
                      size: 24,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              appLocalized(context, widget.finished ? '已结束' : '长按结束'),
              style: const TextStyle(
                color: AppColors.muted,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HoldProgressPainter extends CustomPainter {
  const _HoldProgressPainter(this.progress);

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0) return;
    final rect = Offset.zero & size;
    final radius = BorderRadius.circular(14).toRRect(rect);
    final path = Path()..addRRect(radius);
    final metric = path.computeMetrics().first;
    final progressPath = metric.extractPath(0, metric.length * progress);
    canvas.drawPath(
      progressPath,
      Paint()
        ..color = AppColors.orange
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _HoldProgressPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

class RecordingSummaryPage extends StatelessWidget {
  const RecordingSummaryPage({
    required this.state,
    this.plan,
    this.completedGroups,
    this.calories,
    this.activeDuration,
    this.isPersonalRecord = false,
    super.key,
  });

  final RecordingSessionState state;
  final JumpSessionPlan? plan;
  final int? completedGroups;
  final double? calories;
  final Duration? activeDuration;
  final bool isPersonalRecord;

  void _returnHome(BuildContext context) {
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    final jumpState = state.jumpState;
    final repeatCount = plan?.repeatCount ?? 1;
    final groups = completedGroups ?? 1;
    final duration = formatElapsedDuration(activeDuration ?? state.elapsed);
    final caloriesValue =
        calories ?? _estimatedCalories(activeDuration ?? state.elapsed);
    final feedback = _feedbackFor(jumpState.currentBpm);
    final trainingTypeLabel = _trainingTypeLabel(plan);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _returnHome(context);
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          backgroundColor: AppColors.background,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          centerTitle: true,
          title: Text(
            appLocalized(context, '结算'),
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
          ),
          leading: IconButton(
            tooltip: appLocalized(context, '返回首页'),
            onPressed: () => _returnHome(context),
            icon: const Icon(Icons.chevron_left_rounded, size: 30),
          ),
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _SummaryHero(
                totalJumps: jumpState.totalJumps,
                duration: duration,
                feedback: feedback,
              ),
              if (isPersonalRecord) ...[
                const SizedBox(height: 16),
                PersonalRecordBanner(
                  title: '刷新个人记录！',
                  detail: _personalRecordDetail(
                    plan?.mode ?? JumpTrainingMode.free,
                    jumpState.totalJumps,
                    jumpState.currentBpm,
                    duration,
                  ),
                ),
              ],
              const SizedBox(height: 24),
              Text(
                appLocalized(context, '训练数据'),
                style: TextStyle(
                  color: AppColors.text,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 12),
              _SummaryStatsPanel(
                speed: jumpState.currentBpm,
                duration: duration,
                groups: groups,
                totalGroups: repeatCount,
                calories: caloriesValue.round(),
              ),
              const SizedBox(height: 20),
              _SummaryFeedback(
                icon: Icons.local_fire_department_rounded,
                title: feedback.title,
                message: feedback.message,
              ),
              const SizedBox(height: 28),
              Row(
                children: [
                  Expanded(
                    child: _ShareJumpResultButton(
                      jumps: jumpState.totalJumps,
                      isCountBased: plan?.mode == JumpTrainingMode.targetCount,
                      showDurationWithJumps:
                          plan == null ||
                          plan!.mode == JumpTrainingMode.targetPace ||
                          plan!.mode == JumpTrainingMode.free,
                      trainingTypeLabel: trainingTypeLabel,
                      durationLabel: duration,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(54),
                        shape: const StadiumBorder(),
                      ),
                      onPressed: () => _returnHome(context),
                      child: Text(appLocalized(context, '确认')),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  _SummaryFeedback _feedbackFor(int bpm) {
    if (bpm >= 140) {
      return const _SummaryFeedback(
        icon: Icons.bolt_rounded,
        title: '节奏非常棒',
        message: '速度很有冲劲，继续保持稳定的跳跃节奏。',
      );
    }
    if (bpm >= 100) {
      return const _SummaryFeedback(
        icon: Icons.local_fire_department_rounded,
        title: '状态很好',
        message: '节奏保持得不错，下一次可以挑战更长时间。',
      );
    }
    return const _SummaryFeedback(
      icon: Icons.favorite_rounded,
      title: '完成一次训练',
      message: '每一次坚持都算数，慢慢找到属于你的节奏。',
    );
  }

  int _estimatedCalories(Duration elapsed) {
    // Estimate with a moderate jump-rope MET and a 60 kg reference weight.
    final minutes = elapsed.inSeconds / 60;
    return math.max(1, (minutes * 12.3 * 3.5 * 60 / 200).round());
  }

  String _personalRecordDetail(
    JumpTrainingMode mode,
    int jumps,
    int bpm,
    String duration,
  ) {
    return switch (mode) {
      JumpTrainingMode.timed => '定时跳绳 · $jumps 次',
      JumpTrainingMode.targetCount => '定数跳绳 · $duration 完成目标',
      JumpTrainingMode.targetPace => '定速跳绳 · 平均 $bpm 次/分',
      JumpTrainingMode.free => '自由跳绳 · $jumps 次',
    };
  }

  String _trainingTypeLabel(JumpSessionPlan? plan) {
    if (plan == null) return '自由跳绳';
    if (plan.isOneMinuteChallenge) return '一分钟跳绳';
    if (plan.courseId != null) {
      return '训练计划 · 第 ${plan.courseDay ?? 1} 天';
    }
    return switch (plan.mode) {
      JumpTrainingMode.timed =>
        plan.targetDuration == null
            ? '定时跳绳'
            : _timedJumpTypeLabel(plan.targetDuration!),
      JumpTrainingMode.targetCount =>
        plan.targetJumps == null
            ? '定数跳绳'
            : '定数跳绳 · ${formatInteger(plan.targetJumps!)} 次',
      JumpTrainingMode.targetPace =>
        plan.targetBpm == null
            ? '定速跳绳'
            : '定速跳绳 · ${plan.targetBpm} 次/分'
                  '${plan.targetDuration == null ? '' : ' · ${formatElapsedDuration(plan.targetDuration!)}'}',
      JumpTrainingMode.free => '自由跳绳',
    };
  }

  String _timedJumpTypeLabel(Duration duration) {
    final seconds = duration.inSeconds;
    if (seconds > 0 && seconds % Duration.secondsPerMinute == 0) {
      return '${seconds ~/ Duration.secondsPerMinute}分钟跳绳';
    }
    return '$seconds秒跳绳';
  }
}

class _ShareJumpResultButton extends StatefulWidget {
  const _ShareJumpResultButton({
    required this.jumps,
    required this.isCountBased,
    required this.showDurationWithJumps,
    required this.trainingTypeLabel,
    required this.durationLabel,
  });

  final int jumps;
  final bool isCountBased;
  final bool showDurationWithJumps;
  final String trainingTypeLabel;
  final String durationLabel;

  @override
  State<_ShareJumpResultButton> createState() => _ShareJumpResultButtonState();
}

class _ShareJumpResultButtonState extends State<_ShareJumpResultButton> {
  final GlobalKey _shareCardKey = GlobalKey();

  Future<void> _showSharePreview() async {
    final cardWidth = math.min(MediaQuery.sizeOf(context).width - 32, 400.0);
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        child: SingleChildScrollView(
          child: SizedBox(
            width: cardWidth,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                RepaintBoundary(
                  key: _shareCardKey,
                  child: TrainingResultShareCard(
                    jumps: widget.jumps,
                    isCountBased: widget.isCountBased,
                    showDurationWithJumps: widget.showDurationWithJumps,
                    trainingTypeLabel: widget.trainingTypeLabel,
                    durationLabel: widget.durationLabel,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: () => _saveCard(dialogContext),
                      icon: const Icon(Icons.download_rounded, size: 20),
                      label: const Text('保存图片'),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.orange,
                        foregroundColor: Colors.white,
                        minimumSize: const Size.fromHeight(52),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _saveCard(BuildContext dialogContext) async {
    try {
      await WidgetsBinding.instance.endOfFrame;
      final boundary =
          _shareCardKey.currentContext?.findRenderObject()
              as RenderRepaintBoundary?;
      if (boundary == null) return;

      final image = await boundary.toImage(pixelRatio: 3);
      late final Uint8List imageBytes;
      try {
        final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
        if (byteData == null) return;
        imageBytes = byteData.buffer.asUint8List(
          byteData.offsetInBytes,
          byteData.lengthInBytes,
        );
      } finally {
        image.dispose();
      }
      final hasAlbumAccess =
          await Gal.hasAccess(toAlbum: true) ||
          await Gal.requestAccess(toAlbum: true);
      if (!hasAlbumAccess) {
        _showSaveMessage('请允许相册权限后保存成绩图片');
        return;
      }
      await Gal.putImageBytes(
        imageBytes,
        name: 'jump_rope_result_${DateTime.now().millisecondsSinceEpoch}',
      );
      if (dialogContext.mounted) Navigator.of(dialogContext).pop();
      _showSaveMessage('成绩图片已保存到相册');
    } catch (_) {
      _showSaveMessage('保存图片失败，请稍后重试');
    }
  }

  void _showSaveMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: _showSharePreview,
      icon: const Icon(Icons.ios_share_rounded),
      label: const Text('分享成绩'),
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.text,
        minimumSize: const Size.fromHeight(54),
        shape: const StadiumBorder(),
      ),
    );
  }
}

class _SummaryHero extends StatelessWidget {
  const _SummaryHero({
    required this.totalJumps,
    required this.duration,
    required this.feedback,
  });

  final int totalJumps;
  final String duration;
  final _SummaryFeedback feedback;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(22, 20, 22, 22),
      decoration: BoxDecoration(
        color: AppColors.text,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: AppColors.text.withValues(alpha: 0.16),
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
                  color: AppColors.orange.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.check_circle_rounded,
                      color: AppColors.orange,
                      size: 16,
                    ),
                    SizedBox(width: 6),
                    Text(
                      appLocalized(context, '训练完成'),
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              Icon(feedback.icon, color: AppColors.orange, size: 25),
            ],
          ),
          const SizedBox(height: 20),
          Text(
            appLocalized(context, '本次跳绳已结束'),
            style: TextStyle(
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
                '$totalJumps',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 58,
                  height: 1,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                appLocalized(context, '次跳绳'),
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
                appLocalized(context, '训练时长 $duration'),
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

class _SummaryStatsPanel extends StatelessWidget {
  const _SummaryStatsPanel({
    required this.speed,
    required this.duration,
    required this.groups,
    required this.totalGroups,
    required this.calories,
  });

  final int speed;
  final String duration;
  final int groups;
  final int totalGroups;
  final int calories;

  @override
  Widget build(BuildContext context) {
    final groupValue = totalGroups > 1 ? '$groups/$totalGroups' : '$groups';
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 18),
      decoration: BoxDecoration(
        color: AppColors.panel,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: _SummaryStat(
                  icon: Icons.speed_rounded,
                  label: '平均速度',
                  value: '$speed',
                  unit: '次/分',
                ),
              ),
              const VerticalDividerBox(),
              Expanded(
                child: _SummaryStat(
                  icon: Icons.timer_rounded,
                  label: '运动时长',
                  value: duration,
                  unit: '',
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Divider(height: 1, color: AppColors.line.withValues(alpha: 0.8)),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _SummaryStat(
                  icon: Icons.repeat_rounded,
                  label: '完成循环',
                  value: groupValue,
                  unit: '组',
                ),
              ),
              const VerticalDividerBox(),
              Expanded(
                child: _SummaryStat(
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

class _SummaryStat extends StatelessWidget {
  const _SummaryStat({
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
        Icon(icon, color: AppColors.orange, size: 21),
        const SizedBox(height: 8),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: AppColors.muted,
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
                  color: AppColors.text,
                  fontSize: 19,
                  fontWeight: FontWeight.w900,
                ),
              ),
              if (unit.isNotEmpty)
                Text(
                  ' $unit',
                  style: const TextStyle(
                    color: AppColors.muted,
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

class _SummaryFeedback extends StatelessWidget {
  const _SummaryFeedback({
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
        color: AppColors.orange.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.orange.withValues(alpha: 0.18)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: AppColors.orange.withValues(alpha: 0.16),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: AppColors.orange, size: 21),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: AppColors.text,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  message,
                  style: const TextStyle(
                    color: AppColors.muted,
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

class RecordingMetric extends StatelessWidget {
  const RecordingMetric({
    required this.icon,
    required this.label,
    required this.value,
    required this.unit,
    this.onTap,
    super.key,
  });

  final IconData icon;
  final String label;
  final String value;
  final String unit;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: AppColors.orange.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, color: AppColors.orange, size: 20),
        ),
        const SizedBox(height: 8),
        Text(
          label,
          style: const TextStyle(
            color: AppColors.muted,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                value,
                style: const TextStyle(
                  color: AppColors.text,
                  fontSize: 24,
                  height: 1.33,
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (unit.isNotEmpty)
                Text(
                  ' $unit',
                  style: const TextStyle(
                    color: AppColors.muted,
                    fontSize: 12,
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

class VerticalDividerBox extends StatelessWidget {
  const VerticalDividerBox({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 48,
      color: AppColors.text.withValues(alpha: 0.1),
    );
  }
}

class StatsPage extends StatelessWidget {
  const StatsPage({this.records = const [], super.key});

  final List<TrainingRecord> records;

  @override
  Widget build(BuildContext context) {
    return ScreenScaffold(
      title: '数据',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          WeeklySummaryCard(records: records),
          if (Platform.isIOS) ...[
            const SizedBox(height: 16),
            const AppleHealthDisclosureCard(useReviewDisclosure: false),
          ],
          const SizedBox(height: 38),
          FrequencyCard(records: records),
          const SizedBox(height: 38),
          const SectionTitle('近期记录'),
          const SizedBox(height: 12),
          if (records.isEmpty)
            AppCard(child: Text(appLocalized(context, '完成一次跳绳后，这里会显示训练记录。')))
          else
            for (final record in records.take(3))
              SessionTile(
                title: trainingModeLabel(record.mode),
                time: formatRecordDate(record.startedAt),
                calories: '${record.calories.round()} kcal',
                duration: formatRecordDuration(record.duration),
                active: records.first.id == record.id,
              ),
          if (records.length > 3) ...[
            const SizedBox(height: 16),
            OutlineFullButton(
              '查看所有记录',
              key: const Key('all-training-records-button'),
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => FrequencyDetailsPage(records: records),
                  ),
                );
              },
            ),
          ],
        ],
      ),
    );
  }
}

class WeeklySummaryCard extends StatelessWidget {
  const WeeklySummaryCard({required this.records, super.key});

  final List<TrainingRecord> records;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final weekStart = DateTime(
      now.year,
      now.month,
      now.day,
    ).subtract(const Duration(days: 6));
    final weekRecords = records
        .where((record) => !record.startedAt.isBefore(weekStart))
        .toList();
    final calories = weekRecords.fold<double>(
      0,
      (total, record) => total + record.calories,
    );
    final activeDays = weekRecords
        .map(
          (record) => DateTime(
            record.startedAt.year,
            record.startedAt.month,
            record.startedAt.day,
          ),
        )
        .toSet()
        .length;
    final totalMinutes = weekRecords.fold<int>(
      0,
      (total, record) => total + record.duration.inMinutes,
    );

    return AppCard(
      padding: const EdgeInsets.all(25),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(appLocalized(context, '本周总消耗'), style: LabelStyle()),
                    SizedBox(height: 4),
                    UnitNumber(
                      value: '${calories.round()}',
                      unit: 'kcal',
                      large: true,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          Row(
            children: [
              SizedBox(
                width: 120,
                height: 120,
                child: ProgressRing(
                  percent: activeDays / 7,
                  displayPercent: '${(activeDays / 7 * 100).round()}%',
                ),
              ),
              const SizedBox(width: 28),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SmallStat(label: '活跃天数', value: '$activeDays / 7'),
                    const SizedBox(height: 24),
                    SmallStat(
                      label: '总时长',
                      value: '${totalMinutes ~/ 60} h ${totalMinutes % 60} m',
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class FrequencyCard extends StatelessWidget {
  const FrequencyCard({required this.records, super.key});

  final List<TrainingRecord> records;

  @override
  Widget build(BuildContext context) {
    final week = _currentFrequencyWeek(records);
    final peak = week.reduce(
      (current, item) => item.jumps > current.jumps ? item : current,
    );
    final hasWeekRecords = week.any((item) => item.jumps > 0);
    return AppCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(child: SectionTitle('跳绳频率')),
              TextButton(
                key: const Key('frequency-details-toggle'),
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => FrequencyDetailsPage(records: records),
                    ),
                  );
                },
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.orange,
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  minimumSize: const Size(0, 36),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      appLocalized(context, '详情'),
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    SizedBox(width: 2),
                    Icon(Icons.chevron_right_rounded, size: 20),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          _WeeklyFrequencyChart(
            key: const Key('weekly-frequency-chart'),
            days: week,
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              color: AppColors.softPanel,
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.local_fire_department_rounded,
                  color: AppColors.orange,
                ),
                SizedBox(width: 12),
                Expanded(
                  child: Text(
                    appLocalized(
                      context,
                      !hasWeekRecords
                          ? '完成训练后会显示频率趋势'
                          : '${_weekdayLabel(peak.date.weekday)}达到最高频次',
                    ),
                  ),
                ),
                Text(
                  !hasWeekRecords ? '' : '${peak.jumps} 次',
                  style: TextStyle(
                    color: AppColors.orange,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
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

class FrequencyDetailsPage extends StatefulWidget {
  const FrequencyDetailsPage({required this.records, super.key});

  final List<TrainingRecord> records;

  @override
  State<FrequencyDetailsPage> createState() => _FrequencyDetailsPageState();
}

class _FrequencyDetailsPageState extends State<FrequencyDetailsPage> {
  late DateTime _visibleMonth;
  late DateTime _selectedDate;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _selectedDate = DateTime(now.year, now.month, now.day);
    _visibleMonth = DateTime(now.year, now.month);
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    return Scaffold(
      key: const Key('frequency-details-page'),
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          AppHeader(
            key: Key('frequency-details-header'),
            title: appLocalized(context, '跳绳频率详情'),
            showLogo: false,
            showBack: true,
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(20, 24, 20, 24 + bottomInset),
              child: AppCard(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    _FrequencyCalendar(
                      key: const Key('frequency-calendar'),
                      month: _visibleMonth,
                      selectedDate: _selectedDate,
                      records: widget.records,
                      onPreviousMonth: () => _changeMonth(-1),
                      onNextMonth: () => _changeMonth(1),
                      onDateSelected: (date) => setState(() {
                        _selectedDate = date;
                        if (date.year != _visibleMonth.year ||
                            date.month != _visibleMonth.month) {
                          _visibleMonth = DateTime(date.year, date.month);
                        }
                      }),
                    ),
                    const SizedBox(height: 20),
                    const Divider(height: 1, color: AppColors.line),
                    const SizedBox(height: 20),
                    _FrequencyDayDetails(
                      selectedDate: _selectedDate,
                      records: _recordsOn(_selectedDate, widget.records),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _changeMonth(int offset) {
    setState(() {
      _visibleMonth = DateTime(
        _visibleMonth.year,
        _visibleMonth.month + offset,
      );
      _selectedDate = DateTime(_visibleMonth.year, _visibleMonth.month, 1);
    });
  }
}

List<_FrequencyDayData> _currentFrequencyWeek(List<TrainingRecord> records) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final monday = today.subtract(Duration(days: today.weekday - 1));
  return List.generate(7, (index) {
    final date = monday.add(Duration(days: index));
    final dayRecords = _recordsOn(date, records);
    return _FrequencyDayData(
      date: date,
      jumps: dayRecords.fold<int>(0, (total, record) => total + record.jumps),
    );
  });
}

class _FrequencyDayData {
  const _FrequencyDayData({required this.date, required this.jumps});

  final DateTime date;
  final int jumps;
}

class _WeeklyFrequencyChart extends StatelessWidget {
  const _WeeklyFrequencyChart({required this.days, super.key});

  final List<_FrequencyDayData> days;

  @override
  Widget build(BuildContext context) {
    final maxJumps = days.fold<int>(
      0,
      (current, day) => math.max(current, day.jumps),
    );
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    return SizedBox(
      height: 184,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final day in days)
            Expanded(
              child: _FrequencyBar(
                day: day,
                maxJumps: maxJumps,
                isToday: DateUtils.isSameDay(day.date, today),
              ),
            ),
        ],
      ),
    );
  }
}

class _FrequencyBar extends StatelessWidget {
  const _FrequencyBar({
    required this.day,
    required this.maxJumps,
    required this.isToday,
  });

  final _FrequencyDayData day;
  final int maxJumps;
  final bool isToday;

  @override
  Widget build(BuildContext context) {
    final ratio = maxJumps == 0 ? 0.0 : day.jumps / maxJumps;
    final barHeight = day.jumps == 0 ? 4.0 : 18 + 80 * ratio;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          SizedBox(
            height: 24,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                day.jumps == 0 ? '—' : '${day.jumps}',
                style: TextStyle(
                  color: day.jumps == 0 ? AppColors.muted : AppColors.text,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          SizedBox(
            height: 100,
            child: Align(
              alignment: Alignment.bottomCenter,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 280),
                width: 18,
                height: barHeight,
                decoration: BoxDecoration(
                  color: day.jumps == 0 ? AppColors.line : AppColors.orange,
                  borderRadius: BorderRadius.circular(6),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _weekdayLabel(day.date.weekday).replaceFirst('周', ''),
            style: TextStyle(
              color: isToday ? AppColors.orange : AppColors.text,
              fontSize: 13,
              fontWeight: isToday ? FontWeight.w800 : FontWeight.w600,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            '${day.date.month}/${day.date.day}',
            style: const TextStyle(color: AppColors.muted, fontSize: 10),
          ),
        ],
      ),
    );
  }
}

class _FrequencyCalendar extends StatelessWidget {
  const _FrequencyCalendar({
    required this.month,
    required this.selectedDate,
    required this.records,
    required this.onPreviousMonth,
    required this.onNextMonth,
    required this.onDateSelected,
    super.key,
  });

  final DateTime month;
  final DateTime selectedDate;
  final List<TrainingRecord> records;
  final VoidCallback onPreviousMonth;
  final VoidCallback onNextMonth;
  final ValueChanged<DateTime> onDateSelected;

  @override
  Widget build(BuildContext context) {
    final firstDay = DateTime(month.year, month.month, 1);
    final gridStart = firstDay.subtract(Duration(days: firstDay.weekday - 1));
    const weekdays = ['一', '二', '三', '四', '五', '六', '日'];

    return Column(
      children: [
        Row(
          children: [
            IconButton(
              key: const Key('frequency-previous-month'),
              onPressed: onPreviousMonth,
              icon: const Icon(Icons.chevron_left_rounded),
            ),
            Expanded(
              child: Text(
                '${month.year} 年 ${month.month} 月',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppColors.text,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            IconButton(
              key: const Key('frequency-next-month'),
              onPressed: onNextMonth,
              icon: const Icon(Icons.chevron_right_rounded),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            for (final weekday in weekdays)
              Expanded(
                child: Text(
                  weekday,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AppColors.muted,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: 42,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 7,
            mainAxisExtent: 42,
          ),
          itemBuilder: (context, index) {
            final date = gridStart.add(Duration(days: index));
            final isCurrentMonth = date.month == month.month;
            final isSelected = DateUtils.isSameDay(date, selectedDate);
            final hasRecords = _recordsOn(date, records).isNotEmpty;
            return InkWell(
              key: Key(
                'frequency-calendar-${date.year}-${date.month}-${date.day}',
              ),
              onTap: () => onDateSelected(date),
              borderRadius: BorderRadius.circular(12),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 30,
                    height: 30,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: isSelected ? AppColors.orange : Colors.transparent,
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      '${date.day}',
                      style: TextStyle(
                        color: isSelected
                            ? Colors.white
                            : isCurrentMonth
                            ? AppColors.text
                            : AppColors.text.withValues(alpha: 0.25),
                        fontSize: 12,
                        fontWeight: isSelected
                            ? FontWeight.w800
                            : FontWeight.w500,
                      ),
                    ),
                  ),
                  Container(
                    width: 4,
                    height: 4,
                    decoration: BoxDecoration(
                      color: hasRecords
                          ? isSelected
                                ? AppColors.orange.withValues(alpha: 0.45)
                                : AppColors.orange
                          : Colors.transparent,
                      shape: BoxShape.circle,
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}

class _FrequencyDayDetails extends StatelessWidget {
  const _FrequencyDayDetails({
    required this.selectedDate,
    required this.records,
  });

  final DateTime selectedDate;
  final List<TrainingRecord> records;

  @override
  Widget build(BuildContext context) {
    final totalJumps = records.fold<int>(
      0,
      (total, record) => total + record.jumps,
    );
    return Column(
      key: const Key('frequency-day-details'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                appLocalized(
                  context,
                  '${selectedDate.month} 月 ${selectedDate.day} 日明细',
                ),
                style: const TextStyle(
                  color: AppColors.text,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            if (records.isNotEmpty)
              Text(
                appLocalized(context, '$totalJumps 次 · ${records.length} 组记录'),
                style: const TextStyle(
                  color: AppColors.orange,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        if (records.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 20),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.softPanel,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              appLocalized(context, '当天暂无训练记录'),
              style: TextStyle(color: AppColors.muted, fontSize: 13),
            ),
          )
        else
          for (var index = 0; index < records.length; index++) ...[
            _FrequencyRecordRow(record: records[index]),
            if (index != records.length - 1)
              const Divider(height: 17, color: AppColors.line),
          ],
      ],
    );
  }
}

class _FrequencyRecordRow extends StatelessWidget {
  const _FrequencyRecordRow({required this.record});

  final TrainingRecord record;

  @override
  Widget build(BuildContext context) {
    final time =
        '${record.startedAt.hour.toString().padLeft(2, '0')}:${record.startedAt.minute.toString().padLeft(2, '0')}';
    return Row(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: AppColors.orange.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(10),
          ),
          child: const Icon(
            Icons.directions_run_rounded,
            color: AppColors.orange,
            size: 19,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                appLocalized(context, trainingModeLabel(record.mode)),
                style: const TextStyle(
                  color: AppColors.text,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                appLocalized(
                  context,
                  '$time · ${formatRecordDuration(record.duration)} · ${record.bpm} 次/分',
                ),
                style: const TextStyle(color: AppColors.muted, fontSize: 11),
              ),
            ],
          ),
        ),
        Text(
          '${record.jumps} 次',
          style: const TextStyle(
            color: AppColors.orange,
            fontSize: 14,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}

List<TrainingRecord> _recordsOn(DateTime date, List<TrainingRecord> records) {
  return records
      .where((record) => DateUtils.isSameDay(record.startedAt, date))
      .toList();
}

String _weekdayLabel(int weekday) {
  const labels = ['一', '二', '三', '四', '五', '六', '日'];
  return '周${labels[weekday - 1]}';
}

class TrainingPage extends StatefulWidget {
  const TrainingPage({
    required this.weightKg,
    required this.onWeightChanged,
    required this.onStart,
    this.onCourseChanged,
    super.key,
  });

  final double weightKg;
  final ValueChanged<double> onWeightChanged;
  final ValueChanged<JumpSessionPlan> onStart;
  final VoidCallback? onCourseChanged;

  @override
  State<TrainingPage> createState() => _TrainingPageState();
}

class _TrainingPageState extends State<TrainingPage>
    with WidgetsBindingObserver {
  final _progressStore = CourseProgressStore();
  Set<int> _completedDays = {};
  Map<int, CourseDay> _customDays = {};
  List<CustomCoursePlan> _customPlans = [];
  String _selectedCourseId = ThirtyDayCourse.id;
  bool _hasAccess = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_loadCourseState());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_refreshMembership());
    }
  }

  Future<void> _loadCourseState() async {
    await MembershipEntitlementService.instance.syncCourseAccess(
      _progressStore,
    );
    var customPlans = await _progressStore.loadCustomPlans();
    var selectedCourseId = await _progressStore.loadSelectedCourseId();
    final legacyDuration = await _progressStore.loadCustomPlanDuration();
    final selectedExists =
        selectedCourseId == ThirtyDayCourse.id ||
        customPlans.any((plan) => plan.id == selectedCourseId);
    final shouldMigrateLegacy =
        legacyDuration != null &&
        customPlans.isEmpty &&
        selectedCourseId == ThirtyDayCourse.id;
    if (!selectedExists || shouldMigrateLegacy) {
      if (shouldMigrateLegacy) {
        final migratedPlan = CustomCoursePlan(
          id: 'custom_migrated_v2',
          name: '$legacyDuration 天自定义计划',
          duration: legacyDuration,
        );
        await _progressStore.saveCustomPlan(migratedPlan);
        customPlans = [...customPlans, migratedPlan];
        selectedCourseId = migratedPlan.id;
        await _progressStore.saveCustomPlanDuration(null);
      } else {
        selectedCourseId = ThirtyDayCourse.id;
      }
      await _progressStore.saveSelectedCourseId(selectedCourseId);
    }
    final completedDays = await _progressStore.loadCompletedDays(
      courseId: selectedCourseId,
    );
    final customDays = await _progressStore.loadCustomDays(
      courseId: selectedCourseId,
    );
    final hasAccess = await _progressStore.hasCourseAccess(ThirtyDayCourse.id);
    if (!mounted) return;
    setState(() {
      _completedDays = completedDays;
      _hasAccess = hasAccess;
      _customDays = customDays;
      _customPlans = customPlans;
      _selectedCourseId = selectedCourseId;
    });
    widget.onCourseChanged?.call();
  }

  Future<void> _refreshMembership({bool showConfirmation = false}) async {
    final isActive = await MembershipEntitlementService.instance
        .syncCourseAccess(_progressStore);
    if (!mounted || isActive == null) return;
    final wasActive = _hasAccess;
    setState(() => _hasAccess = isActive);
    if (showConfirmation && isActive && !wasActive) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(appLocalized(context, '课程已解锁，开始今天的训练吧'))),
      );
    }
  }

  Future<void> _openMembership() async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const MembershipPage()));
    await _refreshMembership();
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(appLocalized(context, message))));
  }

  Future<void> _openDay(CourseDay day) async {
    if (!_hasAccess && day.day > 1) {
      await _openMembership();
      return;
    }
    if (widget.weightKg <= 0) {
      final weight = await _askWeight();
      if (weight == null) return;
      if (weight > 0) widget.onWeightChanged(weight);
    }
    final plan = JumpSessionPlan(
      mode: JumpTrainingMode.targetCount,
      restDuration: Duration(seconds: day.restSeconds),
      repeatCount: day.rounds,
      courseId: _selectedCourseId,
      courseDay: day.day,
      courseBlocks: day.blocks,
    );
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CourseWorkoutPreviewPage(
          day: day,
          onStart: () => widget.onStart(plan),
        ),
      ),
    );
  }

  Future<void> _editDay(CourseDay day) async {
    if (!_hasAccess) {
      await _openMembership();
      return;
    }
    final edited = await showModalBottomSheet<CourseDay>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _CourseEditorSheet(day: day),
    );
    if (!mounted || edited == null) return;
    await _progressStore.saveCustomDay(edited, courseId: _selectedCourseId);
    if (!mounted) return;
    setState(() => _customDays = {..._customDays, edited.day: edited});
    widget.onCourseChanged?.call();
    _showMessage('已保存第 ${edited.day} 天的自定义计划');
  }

  Future<void> _choosePlan() async {
    if (!_hasAccess) {
      await _openMembership();
      return;
    }
    final result = await showModalBottomSheet<_CoursePlanPickerResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _CoursePlanPickerSheet(
        customPlans: _customPlans,
        selectedCourseId: _selectedCourseId,
      ),
    );
    if (!mounted || result == null) return;
    final deletedPlan = result.deletedPlanId == null
        ? null
        : _customPlans
              .where((plan) => plan.id == result.deletedPlanId)
              .firstOrNull;
    final deletedCurrentPlan = result.deletedPlanId == _selectedCourseId;
    if (result.deletedPlanId != null) {
      await _progressStore.deleteCustomPlan(result.deletedPlanId!);
    }
    if (result.createdPlan != null) {
      await _progressStore.saveCustomPlan(result.createdPlan!);
    }
    await _progressStore.saveSelectedCourseId(result.courseId);
    final completedDays = await _progressStore.loadCompletedDays(
      courseId: result.courseId,
    );
    final customDays = await _progressStore.loadCustomDays(
      courseId: result.courseId,
    );
    if (!mounted) return;
    setState(() {
      _selectedCourseId = result.courseId;
      _completedDays = completedDays;
      _customDays = customDays;
      if (result.deletedPlanId != null) {
        _customPlans = _customPlans
            .where((plan) => plan.id != result.deletedPlanId)
            .toList();
      }
      if (result.createdPlan != null) {
        _customPlans = [..._customPlans, result.createdPlan!];
      }
    });
    widget.onCourseChanged?.call();
    if (deletedPlan != null) {
      _showMessage(
        deletedCurrentPlan
            ? '已删除「${deletedPlan.name}」，并切换到系统计划'
            : '已删除「${deletedPlan.name}」',
      );
      return;
    }
    final selectedPlan =
        result.createdPlan ??
        _customPlans.where((plan) => plan.id == result.courseId).firstOrNull;
    _showMessage(
      result.courseId == ThirtyDayCourse.id
          ? '已切换为 30 天渐进计划'
          : '已切换为「${selectedPlan?.name ?? '自定义计划'}」',
    );
  }

  Future<double?> _askWeight() async {
    final controller = TextEditingController();
    final value = await showDialog<double>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        title: const Text('填写体重'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(appLocalized(context, '体重仅用于估算本次训练消耗的卡路里，不会影响训练计数。')),
            const SizedBox(height: 14),
            TextField(
              controller: controller,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                hintText: appLocalized(context, '例如 60'),
                suffixText: 'kg',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            key: const Key('course-skip-weight-button'),
            onPressed: () => Navigator.pop(dialogContext, 0.0),
            child: Text(appLocalized(context, '跳过')),
          ),
          FilledButton(
            onPressed: () {
              final value = double.tryParse(controller.text);
              if (value != null && value >= 25 && value <= 250) {
                Navigator.pop(dialogContext, value);
              }
            },
            child: Text(appLocalized(context, '保存并开始')),
          ),
        ],
      ),
    );
    return value;
  }

  @override
  Widget build(BuildContext context) {
    final selectedCustomPlan = _customPlans
        .where((plan) => plan.id == _selectedCourseId)
        .firstOrNull;
    final planDays =
        selectedCustomPlan?.duration ?? ThirtyDayCourse.days.length;
    final planName = selectedCustomPlan?.name ?? '30 天跳绳渐进计划';
    final activeDays = ThirtyDayCourse.days.take(planDays).toList();
    final completedDays = _completedDays.where((day) => day <= planDays).length;
    final nextDay = (completedDays.clamp(0, planDays - 1) + 1).toInt();
    final officialToday = activeDays[nextDay - 1];
    final today = _customDays[nextDay] ?? officialToday;
    return ScreenScaffold(
      title: '训练',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(appLocalized(context, '探索训练计划'), style: const BodyTitleStyle()),
          const SizedBox(height: 8),
          Text(
            appLocalized(context, '循序渐进建立跳绳能力。'),
            style: const BodyMutedStyle(),
          ),
          const SizedBox(height: 20),
          _CourseHero(
            completedDays: completedDays,
            planDays: planDays,
            planName: planName,
            hasAccess: _hasAccess,
            onOpenMembership: _openMembership,
            onChoosePlan: _choosePlan,
          ),
          const SizedBox(height: 20),
          AppCard(
            key: const Key('course-today-card'),
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Expanded(child: SectionTitle('今日训练')),
                    Text(
                      '第 ${today.day}/$planDays 天',
                      style: const LabelStyle(),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                RepaintBoundary(
                  child: Text(
                    today.title,
                    key: const Key('course-today-title'),
                    style: TextStyle(
                      color: AppColors.text,
                      fontSize: 20,
                      height: 1.4,
                      fontWeight: FontWeight.w700,
                      fontFamily: Platform.isIOS ? 'PingFang SC' : null,
                      fontFamilyFallback: const [
                        'PingFang SC',
                        'Noto Sans CJK SC',
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  appLocalized(context, today.subtitle),
                  style: const BodyMutedStyle(),
                ),
                const SizedBox(height: 14),
                Text(
                  '${today.stage}  ·  ${today.rounds} 组  ·  组间休息 ${today.restSeconds} 秒',
                  style: const LabelStyle(),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  height: 48,
                  child: Row(
                    key: const Key('course-today-actions'),
                    children: [
                      Expanded(
                        flex: 5,
                        child: OutlinedButton.icon(
                          key: const Key('course-edit-today'),
                          onPressed: () => _editDay(today),
                          icon: const Icon(Icons.edit_outlined, size: 17),
                          label: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(appLocalized(context, '编辑今日计划')),
                          ),
                          style: OutlinedButton.styleFrom(
                            shape: const StadiumBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 7,
                        child: FilledButton.icon(
                          key: const Key('course-start-today'),
                          onPressed: () => _openDay(today),
                          icon: const Icon(Icons.play_arrow_rounded),
                          label: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              appLocalized(
                                context,
                                _hasAccess || today.day == 1
                                    ? '开始今日训练'
                                    : '购买后解锁',
                              ),
                            ),
                          ),
                          style: FilledButton.styleFrom(
                            shape: const StadiumBorder(),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          SectionTitle('$planDays 天进度'),
          const SizedBox(height: 12),
          for (final day in activeDays)
            _CourseDayTile(
              day: _customDays[day.day] ?? day,
              completed: _completedDays.contains(day.day),
              locked: !_hasAccess && day.day > 1,
              onTap: () => _openDay(_customDays[day.day] ?? day),
              onEdit: () => _editDay(_customDays[day.day] ?? day),
            ),
        ],
      ),
    );
  }
}

class _CoursePlanPickerResult {
  const _CoursePlanPickerResult({
    required this.courseId,
    this.createdPlan,
    this.deletedPlanId,
  });

  final String courseId;
  final CustomCoursePlan? createdPlan;
  final String? deletedPlanId;
}

class _CoursePlanPickerSheet extends StatefulWidget {
  const _CoursePlanPickerSheet({
    required this.customPlans,
    required this.selectedCourseId,
  });

  final List<CustomCoursePlan> customPlans;
  final String selectedCourseId;

  @override
  State<_CoursePlanPickerSheet> createState() => _CoursePlanPickerSheetState();
}

class _CoursePlanPickerSheetState extends State<_CoursePlanPickerSheet> {
  late String? _selectedCourseId = widget.selectedCourseId;
  bool _isCreating = false;
  int _duration = 7;
  late final TextEditingController _nameController = TextEditingController(
    text: '我的训练计划',
  );

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _save() {
    if (_isCreating) {
      final name = _nameController.text.trim();
      if (name.isEmpty) return;
      final plan = CustomCoursePlan(
        id: 'custom_${DateTime.now().microsecondsSinceEpoch}',
        name: name,
        duration: _duration,
      );
      Navigator.of(
        context,
      ).pop(_CoursePlanPickerResult(courseId: plan.id, createdPlan: plan));
      return;
    }
    final courseId = _selectedCourseId;
    if (courseId == null) return;
    Navigator.of(context).pop(_CoursePlanPickerResult(courseId: courseId));
  }

  Future<void> _confirmDelete(CustomCoursePlan plan) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(appLocalized(context, '删除自定义计划')),
        content: Text(
          appLocalized(context, '确定删除「${plan.name}」吗？该计划的训练进度和每日设置也会被删除。'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(appLocalized(context, '取消')),
          ),
          FilledButton(
            key: const Key('confirm-delete-course-plan'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            child: Text(appLocalized(context, '删除')),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    final nextCourseId = widget.selectedCourseId == plan.id
        ? ThirtyDayCourse.id
        : widget.selectedCourseId;
    Navigator.of(context).pop(
      _CoursePlanPickerResult(courseId: nextCourseId, deletedPlanId: plan.id),
    );
  }

  @override
  Widget build(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);
    final bottomInset = math.max(
      mediaQuery.viewInsets.bottom,
      mediaQuery.viewPadding.bottom,
    );
    return Container(
      padding: EdgeInsets.fromLTRB(20, 20, 20, 16 + bottomInset),
      decoration: const BoxDecoration(
        color: AppColors.panel,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              appLocalized(context, '切换训练计划'),
              style: const BodyTitleStyle(size: 22),
            ),
            const SizedBox(height: 6),
            Text(
              appLocalized(context, '每个计划分别记录进度，切换后互不影响。'),
              style: const BodyMutedStyle(),
            ),
            const SizedBox(height: 18),
            _PlanChoiceCard(
              key: const Key('official-course-plan'),
              selected: !_isCreating && _selectedCourseId == ThirtyDayCourse.id,
              title: '30 天跳绳渐进计划',
              subtitle: '官方编排 · 循序渐进提升',
              onTap: () => setState(() {
                _isCreating = false;
                _selectedCourseId = ThirtyDayCourse.id;
              }),
            ),
            for (final plan in widget.customPlans) ...[
              const SizedBox(height: 10),
              _PlanChoiceCard(
                key: Key('saved-course-plan-${plan.id}'),
                selected: !_isCreating && _selectedCourseId == plan.id,
                title: plan.name,
                subtitle: '${plan.duration} 天 · 自定义计划',
                onTap: () => setState(() {
                  _isCreating = false;
                  _selectedCourseId = plan.id;
                }),
                onDelete: () => _confirmDelete(plan),
                deleteKey: Key('delete-course-plan-${plan.id}'),
              ),
            ],
            const SizedBox(height: 10),
            _PlanChoiceCard(
              key: const Key('custom-course-plan'),
              selected: _isCreating,
              title: '新建自定义计划',
              subtitle: '设置计划名称和训练周期',
              onTap: () => setState(() {
                _isCreating = true;
                _selectedCourseId = null;
              }),
            ),
            if (_isCreating) ...[
              const SizedBox(height: 14),
              TextField(
                key: const Key('custom-plan-name'),
                controller: _nameController,
                maxLength: 16,
                decoration: const InputDecoration(
                  labelText: '计划名称',
                  hintText: '例如：轻量燃脂计划',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              const Text('计划天数', style: BodyTitleStyle(size: 16)),
              const SizedBox(height: 10),
              Row(
                children: [
                  for (final duration
                      in CourseProgressStore.customPlanDurations) ...[
                    Expanded(
                      child: ChoiceChip(
                        key: Key('custom-plan-$duration-days'),
                        label: Text('$duration 天'),
                        selected: _duration == duration,
                        onSelected: (_) => setState(() => _duration = duration),
                        showCheckmark: false,
                        selectedColor: AppColors.orange.withValues(alpha: 0.12),
                        side: BorderSide(
                          color: _duration == duration
                              ? AppColors.orange
                              : AppColors.line,
                        ),
                        labelStyle: TextStyle(
                          color: _duration == duration
                              ? AppColors.orange
                              : AppColors.text,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (duration !=
                        CourseProgressStore.customPlanDurations.last)
                      const SizedBox(width: 8),
                  ],
                ],
              ),
            ],
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                key: const Key('save-course-plan'),
                onPressed: _save,
                style: FilledButton.styleFrom(shape: const StadiumBorder()),
                child: Text(appLocalized(context, '保存并切换')),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PlanChoiceCard extends StatelessWidget {
  const _PlanChoiceCard({
    required this.selected,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.onDelete,
    this.deleteKey,
    super.key,
  });

  final bool selected;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final VoidCallback? onDelete;
  final Key? deleteKey;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected
          ? AppColors.orange.withValues(alpha: 0.08)
          : AppColors.background,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            border: Border.all(
              color: selected ? AppColors.orange : AppColors.line,
              width: selected ? 1.5 : 1,
            ),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              Icon(
                selected
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_off_rounded,
                color: selected ? AppColors.orange : AppColors.muted,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      appLocalized(context, title),
                      style: const BodyTitleStyle(size: 16),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      appLocalized(context, subtitle),
                      style: const BodyMutedStyle(),
                    ),
                  ],
                ),
              ),
              if (onDelete != null)
                IconButton(
                  key: deleteKey,
                  onPressed: onDelete,
                  tooltip: '删除计划',
                  icon: const Icon(Icons.delete_forever_rounded, size: 25),
                  color: AppColors.danger,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CourseHero extends StatelessWidget {
  const _CourseHero({
    required this.completedDays,
    required this.planDays,
    required this.planName,
    required this.hasAccess,
    required this.onOpenMembership,
    required this.onChoosePlan,
  });

  final int completedDays;
  final int planDays;
  final String planName;
  final bool hasAccess;
  final Future<void> Function() onOpenMembership;
  final VoidCallback onChoosePlan;

  @override
  Widget build(BuildContext context) {
    final progress = completedDays / planDays;
    return AppCard(
      padding: EdgeInsets.zero,
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: hasAccess ? 0 : 224),
        child: Stack(
          children: [
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          appLocalized(context, planName),
                          style: const BodyTitleStyle(size: 22),
                        ),
                      ),
                      if (hasAccess)
                        TextButton.icon(
                          key: const Key('course-plan-switch'),
                          onPressed: onChoosePlan,
                          icon: const Icon(Icons.swap_horiz_rounded, size: 18),
                          label: Text(appLocalized(context, '切换计划')),
                          style: TextButton.styleFrom(
                            foregroundColor: AppColors.orange,
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                          ),
                        )
                      else
                        IconButton(
                          key: const Key('course-plan-switch'),
                          onPressed: onChoosePlan,
                          tooltip: appLocalized(context, '解锁计划'),
                          icon: const Icon(
                            Icons.workspace_premium_rounded,
                            color: AppColors.orange,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    appLocalized(
                      context,
                      hasAccess
                          ? '订阅有效 · 第 $completedDays/$planDays 天 · 点击右上角切换计划'
                          : '免费体验第 1 天，订阅后解锁完整训练工具',
                    ),
                    style: const BodyMutedStyle(),
                  ),
                  const SizedBox(height: 16),
                  LinearProgressIndicator(
                    value: progress,
                    minHeight: 7,
                    color: AppColors.orange,
                    backgroundColor: AppColors.softPanel,
                    borderRadius: const BorderRadius.all(Radius.circular(99)),
                  ),
                ],
              ),
            ),
            if (!hasAccess)
              Positioned.fill(
                child: Material(
                  color: Colors.white.withValues(alpha: 0.92),
                  borderRadius: BorderRadius.circular(8),
                  child: InkWell(
                    key: const Key('course-membership-gate'),
                    onTap: () => unawaited(onOpenMembership()),
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 20,
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 54,
                            height: 54,
                            decoration: BoxDecoration(
                              color: AppColors.orange.withValues(alpha: 0.12),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.lock_rounded,
                              color: AppColors.orange,
                              size: 28,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            appLocalized(context, '完整训练计划已锁定'),
                            style: BodyTitleStyle(size: 18),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            appLocalized(context, '开通会员即可解锁全部课程、自定义计划和完整训练进度'),
                            style: BodyMutedStyle(),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 12),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                appLocalized(context, '查看会员方案'),
                                style: TextStyle(
                                  color: AppColors.orange,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              SizedBox(width: 4),
                              Icon(
                                Icons.arrow_forward_rounded,
                                color: AppColors.orange,
                                size: 18,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _CourseDayTile extends StatelessWidget {
  const _CourseDayTile({
    required this.day,
    required this.completed,
    required this.locked,
    required this.onTap,
    required this.onEdit,
  });

  final CourseDay day;
  final bool completed;
  final bool locked;
  final VoidCallback onTap;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: AppColors.panel,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  width: 72,
                  height: 38,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: completed
                        ? AppColors.orange.withValues(alpha: 0.12)
                        : AppColors.softPanel,
                    borderRadius: BorderRadius.circular(19),
                  ),
                  child: Text(
                    appLocalized(context, _courseDayLabel(day.day)),
                    style: TextStyle(
                      color: completed ? AppColors.orange : AppColors.text,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        appLocalized(context, day.title),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        appLocalized(context, '${day.stage} · ${day.rounds} 组'),
                        style: const LabelStyle(),
                      ),
                    ],
                  ),
                ),
                if (completed)
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 12),
                    child: Text(
                      appLocalized(context, '已完成'),
                      style: TextStyle(
                        color: AppColors.orange,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  )
                else if (locked)
                  const Icon(Icons.lock_outline_rounded, color: AppColors.muted)
                else
                  IconButton(
                    tooltip: appLocalized(context, '编辑计划'),
                    onPressed: onEdit,
                    icon: const Icon(Icons.edit_outlined),
                    color: AppColors.muted,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

String _courseDayLabel(int day) {
  const labels = [
    '第一天',
    '第二天',
    '第三天',
    '第四天',
    '第五天',
    '第六天',
    '第七天',
    '第八天',
    '第九天',
    '第十天',
    '第十一天',
    '第十二天',
    '第十三天',
    '第十四天',
    '第十五天',
    '第十六天',
    '第十七天',
    '第十八天',
    '第十九天',
    '第二十天',
    '第二十一天',
    '第二十二天',
    '第二十三天',
    '第二十四天',
    '第二十五天',
    '第二十六天',
    '第二十七天',
    '第二十八天',
    '第二十九天',
    '第三十天',
  ];
  return day >= 1 && day <= labels.length ? labels[day - 1] : '第$day天';
}

class CourseWorkoutPreviewPage extends StatefulWidget {
  const CourseWorkoutPreviewPage({
    required this.day,
    required this.onStart,
    super.key,
  });

  final CourseDay day;
  final VoidCallback onStart;

  @override
  State<CourseWorkoutPreviewPage> createState() =>
      _CourseWorkoutPreviewPageState();
}

class _CourseWorkoutPreviewPageState extends State<CourseWorkoutPreviewPage> {
  late final List<WorkoutBlock> _previewBlocks;
  final PageController _pageController = PageController();
  VideoPlayerController? _videoController;
  int _currentIndex = 0;
  int? _loadedVideoIndex;
  int _videoLoadGeneration = 0;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _previewBlocks = widget.day.blocks
        .where((block) => trainingActionMediaByTitle.containsKey(block.title))
        .toList();
    unawaited(_loadVideo());
  }

  @override
  void dispose() {
    _videoLoadGeneration += 1;
    _pageController.dispose();
    _videoController?.dispose();
    super.dispose();
  }

  Future<void> _loadVideo() async {
    if (_previewBlocks.isEmpty) return;
    final requestedIndex = _currentIndex;
    final path =
        trainingActionMediaByTitle[_previewBlocks[requestedIndex].title]
            ?.videoAsset;
    if (path == null) return;
    final generation = ++_videoLoadGeneration;
    final oldController = _videoController;
    final controller = VideoPlayerController.asset(path);
    setState(() => _isLoading = true);
    try {
      await controller.initialize();
      await controller.setLooping(true);
      await controller.setVolume(0);
      await controller.play();
      if (!mounted ||
          generation != _videoLoadGeneration ||
          requestedIndex != _currentIndex) {
        await controller.dispose();
        return;
      }
      setState(() {
        _videoController = controller;
        _loadedVideoIndex = requestedIndex;
        _isLoading = false;
      });
      await oldController?.dispose();
    } catch (_) {
      await controller.dispose();
      if (mounted && generation == _videoLoadGeneration) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _onPageChanged(int index) {
    if (index == _currentIndex) return;
    final oldController = _videoController;
    _videoLoadGeneration += 1;
    setState(() {
      _currentIndex = index;
      _videoController = null;
      _loadedVideoIndex = null;
      _isLoading = true;
    });
    if (oldController != null) unawaited(oldController.dispose());
    unawaited(_loadVideo());
  }

  void _startWorkout() {
    Navigator.of(context).pop();
    WidgetsBinding.instance.addPostFrameCallback((_) => widget.onStart());
  }

  @override
  Widget build(BuildContext context) {
    final controller = _videoController;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title: Text(appLocalized(context, '第 ${widget.day.day} 天动作预览')),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                appLocalized(context, widget.day.stage),
                style: const BodyMutedStyle(),
              ),
              const SizedBox(height: 5),
              Text(
                appLocalized(context, widget.day.title),
                style: const BodyTitleStyle(size: 24),
              ),
              const SizedBox(height: 18),
              Expanded(
                child: AppCard(
                  padding: EdgeInsets.zero,
                  radius: 18,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: PageView.builder(
                      key: const Key('course-preview-page-view'),
                      controller: _pageController,
                      itemCount: _previewBlocks.length,
                      onPageChanged: _onPageChanged,
                      itemBuilder: (context, index) {
                        final pageBlock = _previewBlocks[index];
                        final showsVideo =
                            index == _currentIndex &&
                            _loadedVideoIndex == index &&
                            controller != null &&
                            controller.value.isInitialized;
                        return Stack(
                          fit: StackFit.expand,
                          children: [
                            if (showsVideo)
                              FittedBox(
                                fit: BoxFit.cover,
                                child: SizedBox(
                                  width: controller.value.size.width,
                                  height: controller.value.size.height,
                                  child: VideoPlayer(controller),
                                ),
                              )
                            else
                              const ColoredBox(color: AppColors.softPanel),
                            if (index == _currentIndex && _isLoading)
                              const Center(child: CircularProgressIndicator()),
                            Positioned(
                              left: 16,
                              right: 16,
                              bottom: 16,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 12,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.62),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.play_circle_outline_rounded,
                                      color: Colors.white,
                                    ),
                                    const SizedBox(width: 9),
                                    Expanded(
                                      child: Text(
                                        '${appLocalized(context, pageBlock.title)} · '
                                        '${appLocalized(context, pageBlock.targetLabel)}',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var index = 0; index < _previewBlocks.length; index++)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      width: index == _currentIndex ? 22 : 7,
                      height: 7,
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      decoration: BoxDecoration(
                        color: index == _currentIndex
                            ? AppColors.orange
                            : AppColors.line,
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                appLocalized(context, '左右滑动查看动作演示。'),
                textAlign: TextAlign.center,
                style: BodyMutedStyle(),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  key: const Key('course-preview-start-button'),
                  onPressed: _startWorkout,
                  icon: const Icon(Icons.videocam_rounded),
                  label: Text(appLocalized(context, '开始训练')),
                  style: FilledButton.styleFrom(shape: const StadiumBorder()),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CourseEditorSheet extends StatefulWidget {
  const _CourseEditorSheet({required this.day});

  final CourseDay day;

  @override
  State<_CourseEditorSheet> createState() => _CourseEditorSheetState();
}

class _CourseEditorSheetState extends State<_CourseEditorSheet> {
  late final TextEditingController _roundsController;
  late int _restSeconds;
  late List<WorkoutBlock> _blocks;

  @override
  void initState() {
    super.initState();
    _roundsController = TextEditingController(text: '${widget.day.rounds}');
    _restSeconds = normalizeWorkoutValue(
      WorkoutBlockType.rest,
      widget.day.restSeconds,
    );
    _blocks = [
      for (final block in widget.day.blocks)
        block.copyWith(value: normalizeWorkoutValue(block.type, block.value)),
    ];
  }

  @override
  void dispose() {
    _roundsController.dispose();
    super.dispose();
  }

  Future<int?> _pickFixedValue({
    required String title,
    required List<int> options,
    required int value,
    required String unit,
  }) async {
    var selectedIndex = options.indexOf(value);
    if (selectedIndex < 0) selectedIndex = 0;
    return showModalBottomSheet<int>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        final bottomInset = MediaQuery.paddingOf(sheetContext).bottom;
        return Container(
          padding: EdgeInsets.fromLTRB(20, 20, 20, 16 + bottomInset),
          decoration: const BoxDecoration(
            color: AppColors.panel,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: StatefulBuilder(
            builder: (context, setSheetState) => Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  appLocalized(context, title),
                  style: const BodyTitleStyle(size: 20),
                ),
                const SizedBox(height: 12),
                _TrainingPicker(
                  label: title,
                  values: options.map((option) => '$option$unit').toList(),
                  index: selectedIndex,
                  onSelectedItemChanged: (index) {
                    setSheetState(() => selectedIndex = index);
                  },
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.of(sheetContext).pop(),
                        child: const Text('取消'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton(
                        onPressed: () => Navigator.of(
                          sheetContext,
                        ).pop(options[selectedIndex]),
                        child: const Text('确定'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _addBlock() async {
    const choices = [
      WorkoutBlock(title: '跳绳', type: WorkoutBlockType.jumpCount, value: 100),
      WorkoutBlock(title: '开合跳', type: WorkoutBlockType.jumpCount, value: 100),
      WorkoutBlock(title: '高抬腿', type: WorkoutBlockType.jumpCount, value: 100),
      WorkoutBlock(title: '后踢腿', type: WorkoutBlockType.jumpCount, value: 100),
      WorkoutBlock(
        title: '原地跑',
        type: WorkoutBlockType.timedExercise,
        value: 30,
      ),
    ];
    final block = await showModalBottomSheet<WorkoutBlock>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        final bottomInset = MediaQuery.paddingOf(sheetContext).bottom;
        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.75,
          ),
          padding: EdgeInsets.fromLTRB(20, 20, 20, 16 + bottomInset),
          decoration: const BoxDecoration(
            color: AppColors.panel,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  appLocalized(sheetContext, '添加动作'),
                  style: const BodyTitleStyle(size: 20),
                ),
                const SizedBox(height: 6),
                Text(
                  appLocalized(sheetContext, '选择要加入今日训练的动作。'),
                  style: const BodyMutedStyle(),
                ),
                const SizedBox(height: 12),
                for (final choice in choices)
                  ListTile(
                    key: Key('course-editor-add-${choice.title}'),
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(
                      Icons.add_circle_outline_rounded,
                      color: AppColors.orange,
                    ),
                    title: Text(appLocalized(sheetContext, choice.title)),
                    trailing: Text(
                      appLocalized(sheetContext, choice.targetLabel),
                    ),
                    onTap: () => Navigator.of(sheetContext).pop(choice),
                  ),
              ],
            ),
          ),
        );
      },
    );
    if (!mounted || block == null) return;
    setState(() => _blocks = [..._blocks, block]);
  }

  void _removeBlock(int index) {
    if (_blocks.length <= 1) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('训练计划至少保留一个动作')));
      return;
    }
    setState(() => _blocks.removeAt(index));
  }

  void _save() {
    final rounds =
        int.tryParse(_roundsController.text)?.clamp(1, 10).toInt() ??
        widget.day.rounds;
    Navigator.of(context).pop(
      widget.day.copyWith(
        rounds: rounds,
        restSeconds: _restSeconds,
        blocks: List.unmodifiable(_blocks),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);
    final bottomInset = math.max(
      mediaQuery.viewInsets.bottom,
      mediaQuery.viewPadding.bottom,
    );
    return Container(
      padding: EdgeInsets.fromLTRB(20, 20, 20, 16 + bottomInset),
      decoration: const BoxDecoration(
        color: AppColors.panel,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '编辑第 ${widget.day.day} 天',
              style: const BodyTitleStyle(size: 22),
            ),
            const SizedBox(height: 6),
            const Text('这是官方模板的副本，修改不会影响原计划。', style: BodyMutedStyle()),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: _NumberField(
                    label: '循环组数',
                    controller: _roundsController,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _CourseValueField(
                    label: '组间休息',
                    value: '$_restSeconds秒',
                    onTap: () async {
                      final value = await _pickFixedValue(
                        title: '组间休息',
                        options: workoutSecondOptions,
                        value: _restSeconds,
                        unit: '秒',
                      );
                      if (value != null && mounted) {
                        setState(() => _restSeconds = value);
                      }
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                const Expanded(
                  child: Text('动作目标', style: BodyTitleStyle(size: 16)),
                ),
                TextButton.icon(
                  key: const Key('course-editor-add-action'),
                  onPressed: _addBlock,
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('添加动作'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            for (var index = 0; index < _blocks.length; index++)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    Expanded(child: Text(_blocks[index].title)),
                    SizedBox(
                      width: 120,
                      child: _CourseValueField(
                        label:
                            _blocks[index].type ==
                                WorkoutBlockType.timedExercise
                            ? '秒'
                            : '次数',
                        value:
                            '${_blocks[index].value}${_blocks[index].type == WorkoutBlockType.jumpCount ? '次' : '秒'}',
                        onTap: () async {
                          final block = _blocks[index];
                          final isCount =
                              block.type == WorkoutBlockType.jumpCount;
                          final value = await _pickFixedValue(
                            title: '${block.title}目标',
                            options: isCount
                                ? workoutCountOptions
                                : workoutSecondOptions,
                            value: block.value,
                            unit: isCount ? '次' : '秒',
                          );
                          if (value != null && mounted) {
                            setState(() {
                              _blocks[index] = block.copyWith(value: value);
                            });
                          }
                        },
                      ),
                    ),
                    IconButton(
                      key: Key('course-editor-delete-action-$index'),
                      onPressed: () => _removeBlock(index),
                      tooltip: '删除${_blocks[index].title}',
                      icon: const Icon(Icons.remove_circle_outline_rounded),
                      color: AppColors.danger,
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                key: const Key('course-editor-save'),
                onPressed: _save,
                style: FilledButton.styleFrom(shape: const StadiumBorder()),
                child: Text(appLocalized(context, '保存训练计划')),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CourseValueField extends StatelessWidget {
  const _CourseValueField({
    required this.label,
    required this.value,
    required this.onTap,
  });

  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(4),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          isDense: true,
          border: const OutlineInputBorder(),
          contentPadding: const EdgeInsets.fromLTRB(12, 14, 4, 10),
          suffixIconConstraints: const BoxConstraints(
            minWidth: 32,
            minHeight: 32,
          ),
          suffixIcon: const Icon(Icons.expand_more_rounded, size: 20),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            maxLines: 1,
            softWrap: false,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
      ),
    );
  }
}

class _NumberField extends StatelessWidget {
  const _NumberField({required this.label, required this.controller});

  final String label;
  final TextEditingController controller;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      keyboardType: TextInputType.number,
      decoration: InputDecoration(
        labelText: label,
        isDense: true,
        border: const OutlineInputBorder(),
      ),
    );
  }
}

class ProfilePage extends StatefulWidget {
  const ProfilePage({
    this.records = const [],
    this.weightKg = 0,
    this.dailyGoal = UserSettingsStore.defaultDailyJumpGoal,
    this.onWeightChanged,
    this.onDailyGoalChanged,
    super.key,
  });

  final List<TrainingRecord> records;
  final double weightKg;
  final int dailyGoal;
  final ValueChanged<double>? onWeightChanged;
  final Future<void> Function(int goal)? onDailyGoalChanged;

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> with WidgetsBindingObserver {
  final CourseProgressStore _progressStore = CourseProgressStore();
  final UserSettingsStore _settingsStore = UserSettingsStore();
  bool _isMember = false;
  UserProfileSettings _profile = const UserProfileSettings();
  Uint8List? _avatarBytes;
  late double _weightKg;
  bool _notificationsEnabled = UserSettingsStore.defaultNotificationsEnabled;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _weightKg = widget.weightKg;
    unawaited(_loadProfileState());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_refreshNotificationStateFromSystem());
      unawaited(_loadMembership());
    }
  }

  @override
  void didUpdateWidget(covariant ProfilePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.weightKg != widget.weightKg) _weightKg = widget.weightKg;
  }

  Future<void> _loadProfileState() async {
    await MembershipEntitlementService.instance.syncCourseAccess(
      _progressStore,
    );
    final isMember = await _progressStore.hasCourseAccess(ThirtyDayCourse.id);
    final profile = await _settingsStore.loadProfile();
    final notificationsEnabled = await _settingsStore
        .loadNotificationsEnabled();
    if (!mounted) return;
    setState(() {
      _isMember = isMember;
      _profile = profile;
      _avatarBytes = _decodeAvatar(profile.avatarBase64);
      _notificationsEnabled = notificationsEnabled;
    });
    unawaited(_refreshNotificationStateFromSystem());
  }

  Future<void> _refreshNotificationStateFromSystem() async {
    final savedEnabled = await _settingsStore.loadNotificationsEnabled();
    var effectiveEnabled = savedEnabled;
    if (savedEnabled) {
      final systemEnabled = await NotificationService.instance
          .systemNotificationsEnabled();
      if (systemEnabled == false) {
        effectiveEnabled = false;
        await _settingsStore.saveNotificationsEnabled(false);
        await NotificationService.instance.disableDailyReminder();
      }
    }
    if (!mounted || _notificationsEnabled == effectiveEnabled) return;
    setState(() => _notificationsEnabled = effectiveEnabled);
  }

  Future<void> _loadMembership() async {
    await MembershipEntitlementService.instance.syncCourseAccess(
      _progressStore,
    );
    final isMember = await _progressStore.hasCourseAccess(ThirtyDayCourse.id);
    if (!mounted) return;
    setState(() => _isMember = isMember);
  }

  Uint8List? _decodeAvatar(String? encoded) {
    if (encoded == null || encoded.isEmpty) return null;
    try {
      return base64Decode(encoded);
    } on FormatException {
      return null;
    }
  }

  Future<void> _openPersonalInfo() async {
    final result = await Navigator.of(context).push<UserProfileEditResult>(
      MaterialPageRoute<UserProfileEditResult>(
        builder: (_) => PersonalInfoPage(
          initialProfile: _profile,
          initialWeightKg: _weightKg,
        ),
      ),
    );
    if (!mounted || result == null) return;
    await Future.wait([
      _settingsStore.saveProfile(result.profile),
      _settingsStore.saveWeightKg(result.weightKg),
    ]);
    widget.onWeightChanged?.call(result.weightKg);
    if (!mounted) return;
    setState(() {
      _profile = result.profile;
      _weightKg = result.weightKg;
      _avatarBytes = _decodeAvatar(result.profile.avatarBase64);
    });
  }

  Future<void> _openNotificationSettings() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) =>
            NotificationSettingsPage(initialEnabled: _notificationsEnabled),
      ),
    );
    if (!mounted) return;
    final enabled = await _settingsStore.loadNotificationsEnabled();
    if (!mounted) return;
    setState(() => _notificationsEnabled = enabled);
  }

  Future<void> _openDailyGoalSettings() async {
    final goal = await showDailyGoalSettingsDialog(
      context,
      currentGoal: widget.dailyGoal,
    );
    if (!mounted || goal == null) return;
    await widget.onDailyGoalChanged?.call(goal);
  }

  Future<void> _openLanguageSettings() async {
    final current = AppLocaleController.instance.locale;
    final selected = await showCupertinoModalPopup<Locale?>(
      context: context,
      builder: (sheetContext) => CupertinoActionSheet(
        title: const Text('语言'),
        actions: [
          CupertinoActionSheetAction(
            isDefaultAction: current == null,
            onPressed: () => Navigator.of(sheetContext).pop(null),
            child: const Text('跟随系统'),
          ),
          CupertinoActionSheetAction(
            isDefaultAction: current?.countryCode == 'TW',
            onPressed: () =>
                Navigator.of(sheetContext).pop(const Locale('zh', 'TW')),
            child: const Text('繁體中文'),
          ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.of(sheetContext).pop(current),
          child: const Text('取消'),
        ),
      ),
    );
    if (selected == current) return;
    await AppLocaleController.instance.setLocale(selected);
  }

  @override
  Widget build(BuildContext context) {
    return ScreenScaffold(
      title: '个人中心',
      showHeaderActions: false,
      child: Column(
        children: [
          SizedBox(height: 8),
          UserAvatar(size: 96, imageBytes: _avatarBytes),
          SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                _profile.name,
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: AppColors.text,
                ),
              ),
              if (_isMember) ...[
                const SizedBox(width: 8),
                const ProBadge(key: Key('profile-pro-badge')),
              ],
            ],
          ),
          SizedBox(height: 4),
          Text('“${_profile.signature}”', style: BodyMutedStyle()),
          SizedBox(height: 24),
          ProfileStatsRow(records: widget.records),
          SizedBox(height: 40),
          SubscriptionCard(onMembershipChanged: _loadMembership),
          SizedBox(height: 26),
          Align(alignment: Alignment.centerLeft, child: SectionTitle('账户与设置')),
          SizedBox(height: 16),
          SettingsPanel(
            weightKg: _weightKg,
            dailyGoal: widget.dailyGoal,
            notificationsEnabled: _notificationsEnabled,
            onOpenPersonalInfo: _openPersonalInfo,
            onOpenDailyGoal: _openDailyGoalSettings,
            onOpenNotifications: _openNotificationSettings,
            onOpenLanguage: _openLanguageSettings,
          ),
          if (Platform.isIOS) ...[
            const SizedBox(height: 26),
            Align(
              alignment: Alignment.centerLeft,
              child: SectionTitle('健康数据与权限'),
            ),
            const SizedBox(height: 16),
            const AppleHealthDisclosureCard(),
          ],
        ],
      ),
    );
  }
}

class AppCard extends StatelessWidget {
  const AppCard({
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.radius = 8,
    super.key,
  });

  final Widget child;
  final EdgeInsets padding;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: AppColors.panel,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: child,
    );
  }
}

class MetricCard extends StatelessWidget {
  const MetricCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.unit,
    this.onTap,
    super.key,
  });

  final IconData icon;
  final String label;
  final String value;
  final String unit;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: onTap != null,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: AppColors.orange),
              const SizedBox(height: 16),
              Text(appLocalized(context, label), style: const LabelStyle()),
              const SizedBox(height: 4),
              UnitNumber(value: value, unit: unit),
            ],
          ),
        ),
      ),
    );
  }
}

class PlanCompactCard extends StatelessWidget {
  const PlanCompactCard({
    required this.title,
    required this.subtitle,
    required this.progress,
    this.onTap,
    super.key,
  });

  final String title;
  final String subtitle;
  final double progress;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: onTap != null,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: AppCard(
          radius: 16,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(appLocalized(context, title), style: const BodyTitleStyle()),
              const SizedBox(height: 4),
              Text(
                appLocalized(context, subtitle),
                style: const BodyMutedStyle(),
              ),
              const SizedBox(height: 16),
              LinearProgressIndicator(
                value: progress,
                color: AppColors.orange,
                backgroundColor: AppColors.softPanel,
                borderRadius: BorderRadius.circular(99),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ProgressRing extends StatelessWidget {
  const ProgressRing({required this.percent, this.displayPercent, super.key});

  final double percent;
  final String? displayPercent;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: ProgressRingPainter(percent),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              displayPercent ?? '${(percent * 100).round()}%',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                color: AppColors.text,
              ),
            ),
            Text('达成率', style: LabelStyle()),
          ],
        ),
      ),
    );
  }
}

class ProgressRingPainter extends CustomPainter {
  ProgressRingPainter(this.percent);

  final double percent;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2 - 8;
    final base = Paint()
      ..color = AppColors.softPanel
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10
      ..strokeCap = StrokeCap.round;
    final active = Paint()
      ..color = AppColors.orange
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(center, radius, base);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -1.5708,
      6.28318 * percent,
      false,
      active,
    );
  }

  @override
  bool shouldRepaint(covariant ProgressRingPainter oldDelegate) {
    return oldDelegate.percent != percent;
  }
}

class FrequencyChart extends CustomPainter {
  const FrequencyChart(this.values);

  final List<double> values;

  @override
  void paint(Canvas canvas, Size size) {
    final grid = Paint()
      ..color = AppColors.line
      ..strokeWidth = 1;
    final barPaint = Paint()
      ..color = AppColors.orange
      ..style = PaintingStyle.fill;
    final inactivePaint = Paint()
      ..color = AppColors.line
      ..style = PaintingStyle.fill;
    final textPainter = TextPainter(
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.center,
    );
    final top = 12.0;
    final chartHeight = size.height - 42;

    for (final y in [top + chartHeight * 0.25, top + chartHeight * 0.55]) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }

    final labels = ['一', '二', '三', '四', '五', '六', '日'];
    final gap = size.width / values.length;

    for (var i = 0; i < values.length; i++) {
      final barWidth = 16.0;
      final x = gap * i + gap / 2 - barWidth / 2;
      final h = chartHeight * values[i];
      final rect = RRect.fromRectAndRadius(
        Rect.fromLTWH(x, top + chartHeight - h, barWidth, h),
        const Radius.circular(4),
      );
      canvas.drawRRect(rect, i == 0 || i == 3 ? inactivePaint : barPaint);

      textPainter.text = TextSpan(
        text: labels[i],
        style: TextStyle(
          color: i == 4 ? AppColors.orange : AppColors.muted,
          fontSize: 16,
          fontWeight: FontWeight.w600,
        ),
      );
      textPainter.layout();
      textPainter.paint(
        canvas,
        Offset(gap * i + gap / 2 - textPainter.width / 2, size.height - 26),
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class SearchRow extends StatelessWidget {
  const SearchRow({super.key});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Container(
            height: 44,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: AppColors.softPanel,
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Row(
              children: [
                Icon(Icons.search_rounded, color: AppColors.muted, size: 20),
                SizedBox(width: 10),
                Text('搜索计划...', style: BodyMutedStyle()),
              ],
            ),
          ),
        ),
        const SizedBox(width: 12),
        Container(
          width: 52,
          height: 44,
          decoration: BoxDecoration(
            color: AppColors.softPanel,
            borderRadius: BorderRadius.circular(8),
          ),
          child: const Icon(Icons.tune_rounded, color: AppColors.text),
        ),
      ],
    );
  }
}

class FeaturedPlanCard extends StatelessWidget {
  const FeaturedPlanCard({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 320,
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: const LinearGradient(
          colors: [Color(0xffe8edf0), Color(0xff344044)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 18,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Stack(
        children: [
          const Positioned(
            right: 28,
            top: 36,
            child: Icon(
              Icons.directions_run_rounded,
              color: Colors.white54,
              size: 124,
            ),
          ),
          Positioned(
            right: 16,
            top: 16,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.orange,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Row(
                children: [
                  Icon(Icons.star_rounded, color: Colors.white, size: 14),
                  SizedBox(width: 4),
                  Text(
                    'PRO',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            left: 24,
            right: 24,
            bottom: 24,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('爆发力训练', style: BodyTitleStyle()),
                const SizedBox(height: 4),
                const Text('4周 • 高强度 • 力量', style: BodyMutedStyle()),
                const SizedBox(height: 12),
                const Row(
                  children: [
                    Icon(Icons.star_rounded, color: AppColors.orange, size: 20),
                    Icon(Icons.star_rounded, color: AppColors.orange, size: 20),
                    Icon(Icons.star_rounded, color: AppColors.orange, size: 20),
                    Icon(Icons.star_rounded, color: AppColors.orange, size: 20),
                    Icon(
                      Icons.star_border_rounded,
                      color: AppColors.orange,
                      size: 20,
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: FilledButton.icon(
                    onPressed: () {},
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.orange,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    icon: const Icon(Icons.lock_rounded, size: 18),
                    label: const Text('解锁计划'),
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

class CategoryChips extends StatelessWidget {
  const CategoryChips({super.key});

  @override
  Widget build(BuildContext context) {
    final chips = ['全部', '力量', '耐力', '灵活性', '恢复'];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final chip in chips)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: chip == '全部' ? AppColors.orange : AppColors.softPanel,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  chip,
                  style: TextStyle(
                    color: chip == '全部' ? Colors.white : AppColors.muted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class PopularPlanTile extends StatelessWidget {
  const PopularPlanTile({
    required this.title,
    required this.subtitle,
    required this.tag,
    this.rating,
    this.progress,
    this.accent = false,
    this.vip = false,
    super.key,
  });

  final String title;
  final String subtitle;
  final String tag;
  final String? rating;
  final double? progress;
  final bool accent;
  final bool vip;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: vip
              ? AppColors.orange.withValues(alpha: 0.25)
              : Colors.transparent,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              gradient: LinearGradient(
                colors: accent
                    ? [AppColors.orange, const Color(0xff29231f)]
                    : [AppColors.softPanel, const Color(0xffcfd7db)],
              ),
            ),
            child: Icon(
              vip
                  ? Icons.self_improvement_rounded
                  : Icons.fitness_center_rounded,
              color: accent ? Colors.white : AppColors.muted,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: const TextStyle(
                          color: AppColors.text,
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    if (rating != null)
                      Row(
                        children: [
                          const Icon(
                            Icons.star_rounded,
                            size: 14,
                            color: AppColors.orange,
                          ),
                          Text(
                            rating!,
                            style: const TextStyle(
                              color: AppColors.orange,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  appLocalized(context, subtitle),
                  style: const BodyMutedStyle(size: 13),
                ),
                const SizedBox(height: 8),
                if (progress != null)
                  LinearProgressIndicator(
                    value: progress,
                    color: AppColors.orange,
                    backgroundColor: AppColors.softPanel,
                    borderRadius: BorderRadius.circular(99),
                  )
                else
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.softPanel,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      appLocalized(context, tag),
                      style: const TextStyle(fontSize: 10),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: AppColors.orange.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              progress == null
                  ? Icons.chevron_right_rounded
                  : Icons.play_arrow_rounded,
              color: progress == null ? AppColors.orange : AppColors.muted,
            ),
          ),
        ],
      ),
    );
  }
}

class ProfileStatsRow extends StatelessWidget {
  const ProfileStatsRow({required this.records, super.key});

  final List<TrainingRecord> records;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 16),
      child: Row(
        children: [
          Expanded(
            child: ProfileStat(
              value:
                  '${records.map((record) => DateTime(record.startedAt.year, record.startedAt.month, record.startedAt.day)).toSet().length}',
              label: '训练天数',
            ),
          ),
          Expanded(
            child: ProfileStat(
              value: '${records.length}',
              label: '运动次数',
              bordered: true,
            ),
          ),
          Expanded(
            child: ProfileStat(
              value:
                  '${records.fold<double>(0, (total, record) => total + record.calories).round()}',
              label: '消耗热量',
              bordered: true,
            ),
          ),
        ],
      ),
    );
  }
}

class ProfileStat extends StatelessWidget {
  const ProfileStat({
    required this.value,
    required this.label,
    this.bordered = false,
    super.key,
  });

  final String value;
  final String label;
  final bool bordered;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        border: bordered
            ? const Border(left: BorderSide(color: AppColors.line))
            : null,
      ),
      child: Column(
        children: [
          Text(
            value,
            style: const TextStyle(
              color: AppColors.orange,
              fontSize: 28,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(appLocalized(context, label), style: const LabelStyle()),
        ],
      ),
    );
  }
}

class SubscriptionCard extends StatelessWidget {
  const SubscriptionCard({this.onMembershipChanged, super.key});

  final Future<void> Function()? onMembershipChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.softPanel,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          const Icon(Icons.star_rounded, color: AppColors.orange),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  appLocalized(context, '会员订阅'),
                  style: BodyTitleStyle(size: 14),
                ),
                SizedBox(height: 4),
                Text(
                  appLocalized(context, '解锁课程与自定义训练计划'),
                  style: LabelStyle(),
                ),
              ],
            ),
          ),
          FilledButton(
            onPressed: () async {
              await Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const MembershipPage()),
              );
              await onMembershipChanged?.call();
            },
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.orange,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            child: Text(appLocalized(context, '查看会员')),
          ),
        ],
      ),
    );
  }
}

class _BreathingMembershipButton extends StatefulWidget {
  const _BreathingMembershipButton({
    required this.onPressed,
    required this.label,
    super.key,
  });

  final VoidCallback onPressed;
  final String label;

  @override
  State<_BreathingMembershipButton> createState() =>
      _BreathingMembershipButtonState();
}

class _BreathingMembershipButtonState extends State<_BreathingMembershipButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat(reverse: true);

  late final Animation<double> _scale = Tween<double>(
    begin: 0.98,
    end: 1.08,
  ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));

  late final Animation<double> _glow = Tween<double>(
    begin: 0.28,
    end: 0.95,
  ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) => Transform.scale(
        scale: _scale.value,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(28),
            boxShadow: [
              BoxShadow(
                color: AppColors.orange.withValues(alpha: _glow.value),
                blurRadius: 12 + (_glow.value * 10),
                spreadRadius: 1 + (_glow.value * 2),
              ),
            ],
          ),
          child: child,
        ),
      ),
      child: FilledButton(
        onPressed: widget.onPressed,
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(50),
          backgroundColor: AppColors.orange,
          foregroundColor: Colors.white,
          shape: const StadiumBorder(),
          textStyle: const TextStyle(fontWeight: FontWeight.w800),
        ),
        child: Text(widget.label),
      ),
    );
  }
}

class MembershipPage extends StatefulWidget {
  const MembershipPage({super.key, this.weeklyTrialEligibilityOverride});

  @visibleForTesting
  final bool? weeklyTrialEligibilityOverride;

  @override
  State<MembershipPage> createState() => _MembershipPageState();
}

class _MembershipPageState extends State<MembershipPage> {
  static const _applicationUsername = 'jumping_rhythm_local_user';
  final _iap = InAppPurchase.instance;
  final _progressStore = CourseProgressStore();
  late final StreamSubscription<List<PurchaseDetails>> _purchaseSubscription;
  Map<String, ProductDetails> _products = {};
  String _selectedProductId = ThirtyDayCourse.weeklyProductId;
  Set<String> _activeProductIds = {};
  bool _currentEntitlementsLoaded = false;
  bool _storeAvailable = false;
  bool _weeklyTrialEligible = false;
  String? _storeQueryError;
  Set<String> _notFoundProductIds = {};
  bool _isLoading = true;
  bool _purchaseRequested = false;
  bool _isReturningAfterPurchase = false;

  @override
  void initState() {
    super.initState();
    _purchaseSubscription = _iap.purchaseStream.listen(_handlePurchases);
    unawaited(_loadProducts());
  }

  @override
  void dispose() {
    _purchaseRequested = false;
    _purchaseSubscription.cancel();
    super.dispose();
  }

  Future<void> _loadProducts() async {
    await _loadCurrentEntitlements();
    final available = await _iap.isAvailable();
    final products = <String, ProductDetails>{};
    String? queryError;
    var notFoundProductIds = <String>{};
    if (available) {
      final response = await _iap.queryProductDetails(
        ThirtyDayCourse.subscriptionProductIds,
      );
      queryError = response.error?.message;
      notFoundProductIds = response.notFoundIDs.toSet();
      debugPrint(
        '[IAP] available=$available requested=${ThirtyDayCourse.subscriptionProductIds} '
        'loaded=${response.productDetails.map((item) => item.id).toList()} '
        'notFound=$notFoundProductIds error=$queryError',
      );
      for (final product in response.productDetails) {
        products[product.id] = product;
      }
    } else {
      debugPrint('[IAP] StoreKit unavailable');
    }
    if (!mounted) return;
    final weeklyTrialEligible =
        widget.weeklyTrialEligibilityOverride ??
        await _loadWeeklyTrialEligibility(
          products[ThirtyDayCourse.weeklyProductId],
        );
    if (!mounted) return;
    setState(() {
      _products = products;
      _storeAvailable = available;
      _weeklyTrialEligible = weeklyTrialEligible;
      _storeQueryError = queryError;
      _notFoundProductIds = notFoundProductIds;
      _isLoading = false;
    });
    if (available) unawaited(_iap.restorePurchases());
  }

  Future<bool> _loadWeeklyTrialEligibility(ProductDetails? product) async {
    if (!Platform.isIOS ||
        !InAppPurchaseStoreKitPlatform.isStoreKit2Enabled ||
        product == null) {
      return false;
    }
    try {
      final eligible = await SK2Product.isIntroductoryOfferEligible(product.id);
      debugPrint('[IAP] weekly introductory offer eligible=$eligible');
      return eligible;
    } on Object catch (error) {
      debugPrint(
        '[IAP] Unable to query weekly introductory offer eligibility: $error',
      );
      return false;
    }
  }

  Future<void> _loadCurrentEntitlements() async {
    final productIds = await MembershipEntitlementService.instance
        .loadActiveProductIds();
    if (!mounted || productIds == null) return;
    setState(() {
      _activeProductIds = productIds;
      _currentEntitlementsLoaded = true;
    });
    if (_activeProductIds.isNotEmpty) {
      await _progressStore.grantCourseAccess(ThirtyDayCourse.id);
    } else {
      await _progressStore.revokeCourseAccess(ThirtyDayCourse.id);
    }
  }

  void _handlePurchases(List<PurchaseDetails> purchases) {
    for (final purchase in purchases) {
      if (!ThirtyDayCourse.productIds.contains(purchase.productID)) continue;
      if (purchase.status == PurchaseStatus.purchased ||
          purchase.status == PurchaseStatus.restored) {
        // StoreKit 2 currentEntitlements is authoritative: restore streams can
        // contain expired history, and a scheduled downgrade is not active yet.
        if (!_currentEntitlementsLoaded) {
          _activeProductIds = {..._activeProductIds, purchase.productID};
        }
        if (_purchaseRequested) {
          unawaited(_finishPurchaseAndReturn(purchase.productID));
        } else if (Platform.isIOS && _currentEntitlementsLoaded) {
          unawaited(_loadCurrentEntitlements());
        } else {
          unawaited(_progressStore.grantCourseAccess(ThirtyDayCourse.id));
        }
        if (mounted) setState(() {});
      }
      if (purchase.status == PurchaseStatus.canceled ||
          purchase.status == PurchaseStatus.error) {
        _purchaseRequested = false;
      }
      if (purchase.pendingCompletePurchase) {
        unawaited(_iap.completePurchase(purchase));
      }
    }
  }

  Future<void> _finishPurchaseAndReturn(String productId) async {
    if (!_purchaseRequested || _isReturningAfterPurchase) return;
    _purchaseRequested = false;

    if (Platform.isIOS) {
      await _loadCurrentEntitlements();
    } else {
      await _progressStore.grantCourseAccess(ThirtyDayCourse.id);
    }

    if (!mounted || _isReturningAfterPurchase) return;
    final navigator = Navigator.of(context);
    if (!navigator.canPop()) return;
    _isReturningAfterPurchase = true;
    navigator.pop(true);
  }

  Future<void> _purchase() async {
    if (_isProductActive(_selectedProductId)) return;
    final product = _products[_selectedProductId];
    if (!_storeAvailable || product == null) {
      _showMessage('暂时无法连接 App Store');
      return;
    }
    try {
      _purchaseRequested = true;
      final success = await _iap.buyNonConsumable(
        purchaseParam: await _purchaseParam(product),
      );
      if (!success) {
        _purchaseRequested = false;
        if (mounted) _showMessage('购买未完成，请稍后重试');
      }
    } on Object catch (error) {
      _purchaseRequested = false;
      debugPrint('[IAP] Unable to start purchase: $error');
      if (mounted) _showMessage('暂时无法开启购买，请稍后重试');
    }
  }

  Future<PurchaseParam> _purchaseParam(ProductDetails product) async {
    // The weekly trial is an introductory offer. StoreKit applies it
    // automatically for eligible accounts; promotional-offer signatures are
    // a different API and make this introductory purchase fail.
    return PurchaseParam(
      productDetails: product,
      applicationUserName: _applicationUsername,
    );
  }

  Future<void> _restore() async {
    await _iap.restorePurchases();
    if (mounted) _showMessage('正在恢复购买');
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(appLocalized(context, message))));
  }

  String _planName(String productId) {
    return switch (productId) {
      ThirtyDayCourse.weeklyProductId => '周会员',
      ThirtyDayCourse.monthlyProductId => '月会员',
      ThirtyDayCourse.yearlyProductId => '年会员',
      ThirtyDayCourse.foreverProductId => '永久会员',
      _ => '会员',
    };
  }

  String _purchaseButtonLabel() {
    if (_isProductActive(_selectedProductId)) return '已开通';
    if (_hasActiveRenewingSubscription &&
        _isRenewingSubscription(_selectedProductId)) {
      return '到期后切换到${_planName(_selectedProductId)}';
    }
    if (_selectedProductId == ThirtyDayCourse.weeklyProductId &&
        _weeklyTrialEligible) {
      return '开启 3 天免费试用';
    }
    return '购买${_planName(_selectedProductId)}';
  }

  bool _isProductActive(String productId) {
    return _activeProductIds.contains(productId);
  }

  bool _isRenewingSubscription(String productId) =>
      productId == ThirtyDayCourse.weeklyProductId ||
      productId == ThirtyDayCourse.monthlyProductId ||
      productId == ThirtyDayCourse.yearlyProductId;

  bool get _hasActiveRenewingSubscription =>
      _activeProductIds.any(_isRenewingSubscription);

  String _renewalNotice() {
    final price = _products[_selectedProductId]?.price;
    if (_selectedProductId == ThirtyDayCourse.foreverProductId) {
      return '永久会员为一次性购买，确认购买后将从 Apple 账户扣费，不会自动续费。';
    }
    if (_selectedProductId == ThirtyDayCourse.weeklyProductId &&
        _weeklyTrialEligible) {
      final priceNotice = price == null ? 'App Store 确认页显示的价格' : '$price / 周';
      return '周会员首期提供 3 天免费试用，试用结束后按 $priceNotice 自动续费。确认试用后将通过 Apple 账户扣费；如需取消，请至少在试用期结束前 24 小时，前往“设置 > Apple ID > 订阅”关闭自动续费。资格及最终价格以购买确认页为准。';
    }
    if (_selectedProductId == ThirtyDayCourse.weeklyProductId) {
      return '周会员为自动续费订阅，确认购买后将从 Apple 账户扣费，并在当前周期结束前 24 小时内自动续费。如需取消，请至少在当前周期结束前 24 小时，前往“设置 > Apple ID > 订阅”关闭自动续费。';
    }
    if (_selectedProductId == ThirtyDayCourse.monthlyProductId) {
      return '月会员为自动续费订阅，确认购买后将从 Apple 账户扣费，并在当前周期结束前 24 小时内自动续费。如需取消，请至少在当前周期结束前 24 小时，前往“设置 > Apple ID > 订阅”关闭自动续费。';
    }
    return '年会员为自动续费订阅，确认购买后将从 Apple 账户扣费，并在当前周期结束前 24 小时内自动续费。如需取消，请至少在当前周期结束前 24 小时，前往“设置 > Apple ID > 订阅”关闭自动续费。';
  }

  Widget _storeStatusPanel() {
    final missing = _notFoundProductIds.isEmpty
        ? ''
        : '未找到商品：${_notFoundProductIds.join('、')}';
    final detail = _storeQueryError == null || _storeQueryError!.isEmpty
        ? missing
        : '查询错误：$_storeQueryError${missing.isEmpty ? '' : '\n$missing'}';
    final message = !_storeAvailable
        ? '当前设备无法连接 App Store，请使用真机或检查 Apple 账号环境。'
        : detail.isNotEmpty
        ? detail
        : 'App Store 商品暂未返回，请确认商品已绑定到当前 App。';
    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(appLocalized(context, message), style: const BodyMutedStyle()),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _isLoading
                ? null
                : () {
                    setState(() => _isLoading = true);
                    unawaited(_loadProducts());
                  },
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: Text(appLocalized(context, '重新查询商品')),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final activeNames = _activeProductIds.map(_planName).toSet().join('、');
    const planIds = [
      ThirtyDayCourse.weeklyProductId,
      ThirtyDayCourse.monthlyProductId,
      ThirtyDayCourse.yearlyProductId,
    ];
    return Scaffold(
      extendBodyBehindAppBar: true,
      backgroundColor: const Color(0xfffff6ef),
      appBar: AppBar(
        title: Text(appLocalized(context, '会员订阅')),
        centerTitle: true,
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        foregroundColor: Colors.white,
        systemOverlayStyle: SystemUiOverlayStyle.light,
      ),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Column(
            children: [
              SizedBox(
                height: 168,
                width: double.infinity,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.asset(
                      'assets/membership/jump_rope_membership.jpg',
                      fit: BoxFit.cover,
                      alignment: Alignment.bottomCenter,
                    ),
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Color(0x33000000),
                            Color(0x08000000),
                            Color(0x44000000),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 17, 16, 20),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 480),
                    child: SizedBox(
                      width: double.infinity,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            appLocalized(context, '跳跳跳绳 Pro会员'),
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: AppColors.text,
                              fontSize: 25,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            appLocalized(context, '解锁完整训练，畅享无限使用'),
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Color(0xff8e817a),
                              fontSize: 15,
                            ),
                          ),
                          const SizedBox(height: 14),
                          Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 320),
                              child: IntrinsicWidth(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    _MembershipBenefit(
                                      icon: Icons.all_inclusive_rounded,
                                      text: appLocalized(context, '无限次跳绳计数与'),
                                    ),
                                    _MembershipBenefit(
                                      icon: Icons.sports_gymnastics_rounded,
                                      text: appLocalized(context, '体感游戏畅玩'),
                                    ),
                                    _MembershipBenefit(
                                      icon: Icons.edit_note_rounded,
                                      text: appLocalized(context, '自由编辑训练计划'),
                                    ),
                                    _MembershipBenefit(
                                      icon: Icons.insights_rounded,
                                      text: appLocalized(context, '查看完整训练数据'),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 7),
                          if (_isLoading)
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 28),
                              child: Center(child: CircularProgressIndicator()),
                            )
                          else ...[
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                for (final productId in planIds) ...[
                                  if (productId != planIds.first)
                                    const SizedBox(width: 8),
                                  Expanded(
                                    child: _MembershipPlanCard(
                                      key: Key('membership-plan-$productId'),
                                      name: _planName(productId),
                                      product: _products[productId],
                                      periodLabel: '',
                                      badgeLabel: switch (productId) {
                                        ThirtyDayCourse.weeklyProductId =>
                                          _weeklyTrialEligible
                                              ? '免费试用 3 天'
                                              : null,
                                        ThirtyDayCourse.monthlyProductId =>
                                          null,
                                        ThirtyDayCourse.yearlyProductId =>
                                          '年度推荐',
                                        _ => null,
                                      },
                                      selected: _selectedProductId == productId,
                                      active: _isProductActive(productId),
                                      trialLabel:
                                          productId ==
                                                  ThirtyDayCourse
                                                      .weeklyProductId &&
                                              _weeklyTrialEligible
                                          ? '新用户体验'
                                          : null,
                                      onTap: () => setState(
                                        () => _selectedProductId = productId,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            if (!_storeAvailable ||
                                _products.length !=
                                    ThirtyDayCourse
                                        .subscriptionProductIds
                                        .length ||
                                _notFoundProductIds.isNotEmpty ||
                                _storeQueryError != null)
                              Padding(
                                padding: const EdgeInsets.only(top: 12),
                                child: _storeStatusPanel(),
                              ),
                          ],
                          if (activeNames.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 12),
                              child: Text(
                                '当前已开通：$activeNames',
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: AppColors.orange,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          SizedBox(
                            height: 55,
                            child: const Center(
                              child: Text(
                                '优惠限参与一次，可随时取消',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: Color(0xff8e817a),
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ),
                          SizedBox(
                            width: double.infinity,
                            child: FilledButton(
                              key: const Key('membership-purchase-button'),
                              onPressed:
                                  _isLoading ||
                                      _isProductActive(_selectedProductId)
                                  ? null
                                  : _purchase,
                              style: FilledButton.styleFrom(
                                backgroundColor: AppColors.orange,
                                foregroundColor: Colors.white,
                                shape: const StadiumBorder(),
                                minimumSize: const Size.fromHeight(58),
                                textStyle: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              child: Text(
                                appLocalized(context, _purchaseButtonLabel()),
                              ),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Wrap(
                            alignment: WrapAlignment.center,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              _LegalLink(
                                title: appLocalized(context, '会员协议'),
                                assetPath: 'docs/membership_agreement.html',
                              ),
                              const Text('·', style: LabelStyle()),
                              _LegalLink(
                                title: appLocalized(context, '隐私政策'),
                                assetPath: 'docs/privacy_policy.html',
                              ),
                              const Text('·', style: LabelStyle()),
                              TextButton(
                                onPressed: _restore,
                                style: TextButton.styleFrom(
                                  minimumSize: const Size(0, 32),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 5,
                                  ),
                                ),
                                child: Text(appLocalized(context, '恢复购买')),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Text(
                            appLocalized(context, _renewalNotice()),
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Color(0xff969696),
                              fontSize: 10,
                              height: 1.45,
                            ),
                          ),
                        ],
                      ),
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
}

class _MembershipBenefit extends StatelessWidget {
  const _MembershipBenefit({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        children: [
          SizedBox(
            width: 40,
            child: Align(
              alignment: Alignment.centerLeft,
              child: Icon(icon, color: AppColors.orange, size: 27),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                color: AppColors.text,
                fontSize: 17,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MembershipPlanCard extends StatelessWidget {
  const _MembershipPlanCard({
    super.key,
    required this.name,
    required this.product,
    required this.periodLabel,
    required this.badgeLabel,
    required this.selected,
    required this.active,
    required this.onTap,
    this.trialLabel,
  });

  final String name;
  final ProductDetails? product;
  final String periodLabel;
  final String? badgeLabel;
  final bool selected;
  final bool active;
  final VoidCallback onTap;
  final String? trialLabel;

  @override
  Widget build(BuildContext context) {
    const radius = 22.0;
    return MediaQuery.withNoTextScaling(
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Material(
              color: selected ? const Color(0xfffff8f4) : Colors.white,
              borderRadius: BorderRadius.circular(radius),
              child: InkWell(
                onTap: onTap,
                borderRadius: BorderRadius.circular(radius),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  height: 140,
                  padding: const EdgeInsets.fromLTRB(9, 13, 9, 10),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(radius),
                    border: Border.all(
                      color: selected
                          ? AppColors.orange
                          : const Color(0xfff0e8e2),
                      width: selected ? 2.2 : 1,
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SizedBox(
                        height: 24,
                        child: Center(
                          child: Text(
                            appLocalized(context, name),
                            maxLines: 1,
                            textAlign: TextAlign.center,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppColors.text,
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        height: 42,
                        child: Center(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              active ? '已开通' : product?.price ?? '—',
                              key: const Key('membership-plan-price'),
                              maxLines: 1,
                              style: const TextStyle(
                                color: AppColors.text,
                                fontSize: 30,
                                height: 1,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.5,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 5),
                      SizedBox(
                        height: 28,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            if (periodLabel.isNotEmpty)
                              Text(
                                appLocalized(context, periodLabel),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: AppColors.muted,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            if (trialLabel != null)
                              Text(
                                appLocalized(context, trialLabel!),
                                key: const Key('membership-trial-label'),
                                textAlign: TextAlign.center,
                                maxLines: 1,
                                style: const TextStyle(
                                  color: AppColors.muted,
                                  fontSize: 10,
                                  height: 1.2,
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
          ),
          if (badgeLabel != null)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 5,
                  ),
                  decoration: const ShapeDecoration(
                    color: AppColors.orange,
                    shape: StadiumBorder(),
                  ),
                  child: Text(
                    appLocalized(context, badgeLabel!),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _LegalLink extends StatelessWidget {
  const _LegalLink({required this.title, required this.assetPath});

  final String title;
  final String assetPath;

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => LegalDocumentPage(title: title, assetPath: assetPath),
        ),
      ),
      style: TextButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 4),
      ),
      child: Text(
        title,
        style: const TextStyle(color: AppColors.orange, fontSize: 14),
      ),
    );
  }
}

class LegalDocumentPage extends StatefulWidget {
  const LegalDocumentPage({
    required this.title,
    required this.assetPath,
    super.key,
  });

  final String title;
  final String assetPath;

  @override
  State<LegalDocumentPage> createState() => _LegalDocumentPageState();
}

class _LegalDocumentPageState extends State<LegalDocumentPage> {
  late final WebViewController _controller;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.disabled)
      ..loadFlutterAsset(widget.assetPath);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: WebViewWidget(controller: _controller),
    );
  }
}

class UserProfileEditResult {
  const UserProfileEditResult({required this.profile, required this.weightKg});

  final UserProfileSettings profile;
  final double weightKg;
}

class PersonalInfoPage extends StatefulWidget {
  const PersonalInfoPage({
    required this.initialProfile,
    required this.initialWeightKg,
    this.avatarPicker,
    super.key,
  });

  final UserProfileSettings initialProfile;
  final double initialWeightKg;
  final Future<Uint8List?> Function()? avatarPicker;

  @override
  State<PersonalInfoPage> createState() => _PersonalInfoPageState();
}

class _PersonalInfoPageState extends State<PersonalInfoPage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _signatureController;
  late final TextEditingController _weightController;
  late final TextEditingController _heightController;
  Uint8List? _avatarBytes;
  bool _isPickingAvatar = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.initialProfile.name);
    _signatureController = TextEditingController(
      text: widget.initialProfile.signature,
    );
    _weightController = TextEditingController(
      text: widget.initialWeightKg > 0
          ? widget.initialWeightKg.toStringAsFixed(1)
          : '',
    );
    _heightController = TextEditingController(
      text: widget.initialProfile.heightCm > 0
          ? widget.initialProfile.heightCm.toStringAsFixed(0)
          : '',
    );
    final encoded = widget.initialProfile.avatarBase64;
    if (encoded != null) {
      try {
        _avatarBytes = base64Decode(encoded);
      } on FormatException {
        _avatarBytes = null;
      }
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _signatureController.dispose();
    _weightController.dispose();
    _heightController.dispose();
    super.dispose();
  }

  Future<void> _pickAvatar() async {
    if (_isPickingAvatar) return;
    setState(() => _isPickingAvatar = true);
    try {
      final bytes = widget.avatarPicker != null
          ? await widget.avatarPicker!()
          : await _pickAvatarFromGallery();
      if (!mounted || bytes == null || bytes.isEmpty) return;
      setState(() => _avatarBytes = bytes);
    } on PlatformException {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('无法访问相册，请检查照片权限')));
      }
    } finally {
      if (mounted) setState(() => _isPickingAvatar = false);
    }
  }

  Future<Uint8List?> _pickAvatarFromGallery() async {
    final file = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 512,
      maxHeight: 512,
      imageQuality: 75,
      requestFullMetadata: false,
    );
    return file?.readAsBytes();
  }

  String? _requiredText(String? value, String label, int maxLength) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return '请输入$label';
    if (text.length > maxLength) return '$label不能超过 $maxLength 个字符';
    return null;
  }

  String? _numberInRange(
    String? value, {
    required String label,
    required double min,
    required double max,
    bool optional = false,
  }) {
    final text = value?.trim() ?? '';
    if (optional && text.isEmpty) return null;
    final number = double.tryParse(text);
    if (number == null) return '请输入有效的$label';
    if (number < min || number > max) return '$label范围为 $min–$max';
    return null;
  }

  void _save() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final profile = UserProfileSettings(
      name: _nameController.text.trim(),
      signature: _signatureController.text.trim(),
      heightCm: double.tryParse(_heightController.text.trim()) ?? 0,
      avatarBase64: _avatarBytes == null ? null : base64Encode(_avatarBytes!),
    );
    Navigator.of(context).pop(
      UserProfileEditResult(
        profile: profile,
        weightKg: double.parse(_weightController.text.trim()),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('个人信息')),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Column(
                    children: [
                      Stack(
                        clipBehavior: Clip.none,
                        children: [
                          UserAvatar(size: 104, imageBytes: _avatarBytes),
                          Positioned(
                            right: -4,
                            bottom: -4,
                            child: IconButton.filled(
                              key: const Key('personal-info-avatar-picker'),
                              onPressed: _isPickingAvatar ? null : _pickAvatar,
                              icon: _isPickingAvatar
                                  ? const SizedBox.square(
                                      dimension: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Icon(Icons.photo_library_outlined),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      TextButton(
                        onPressed: _avatarBytes == null
                            ? null
                            : () => setState(() => _avatarBytes = null),
                        child: Text(_avatarBytes == null ? '选择头像' : '移除头像'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                TextFormField(
                  key: const Key('personal-info-name'),
                  controller: _nameController,
                  maxLength: 24,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: '姓名',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) => _requiredText(value, '姓名', 24),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  key: const Key('personal-info-signature'),
                  controller: _signatureController,
                  maxLength: 40,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: '签名',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) => _requiredText(value, '签名', 40),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        key: const Key('personal-info-weight'),
                        controller: _weightController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                        ],
                        decoration: const InputDecoration(
                          labelText: '体重',
                          suffixText: 'kg',
                          border: OutlineInputBorder(),
                        ),
                        validator: (value) => _numberInRange(
                          value,
                          label: '体重',
                          min: 25,
                          max: 250,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        key: const Key('personal-info-height'),
                        controller: _heightController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                        ],
                        decoration: const InputDecoration(
                          labelText: '身高',
                          hintText: '选填',
                          suffixText: 'cm',
                          border: OutlineInputBorder(),
                        ),
                        validator: (value) => _numberInRange(
                          value,
                          label: '身高',
                          min: 100,
                          max: 230,
                          optional: true,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                FilledButton(
                  key: const Key('personal-info-save'),
                  onPressed: _save,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(52),
                    shape: const StadiumBorder(),
                  ),
                  child: const Text('保存个人信息'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class NotificationSettingsPage extends StatefulWidget {
  const NotificationSettingsPage({required this.initialEnabled, super.key});

  final bool initialEnabled;

  @override
  State<NotificationSettingsPage> createState() =>
      _NotificationSettingsPageState();
}

class _NotificationSettingsPageState extends State<NotificationSettingsPage> {
  final UserSettingsStore _settingsStore = UserSettingsStore();
  late bool _enabled;
  bool _updating = false;

  @override
  void initState() {
    super.initState();
    _enabled = widget.initialEnabled;
  }

  Future<void> _setEnabled(bool enabled) async {
    if (_updating) return;
    setState(() => _updating = true);

    if (!enabled) {
      await NotificationService.instance.disableDailyReminder();
      await _settingsStore.saveNotificationsEnabled(false);
      if (!mounted) return;
      setState(() {
        _enabled = false;
        _updating = false;
      });
      return;
    }

    final permissionGranted = await NotificationService.instance
        .enableDailyReminder();
    if (permissionGranted == false) {
      await _settingsStore.saveNotificationsEnabled(false);
      if (!mounted) return;
      setState(() {
        _enabled = false;
        _updating = false;
      });
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('系统通知已关闭，请先在 iOS 设置中允许通知')));
      return;
    }

    await _settingsStore.saveNotificationsEnabled(true);
    if (!mounted) return;
    setState(() {
      _enabled = true;
      _updating = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        surfaceTintColor: Colors.transparent,
        title: const Text(
          '推送通知',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
        children: [
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border),
            ),
            child: SwitchListTile.adaptive(
              key: const Key('notification-enabled-switch'),
              value: _enabled,
              onChanged: _updating ? null : _setEnabled,
              activeTrackColor: AppColors.orange,
              title: const Text('每日训练提醒', style: BodyTitleStyle()),
              subtitle: Text(
                _enabled ? '已开启 · 每天 20:00' : '已关闭',
                style: const BodyMutedStyle(),
              ),
              secondary: const Icon(
                Icons.notifications_active_outlined,
                color: AppColors.orange,
              ),
            ),
          ),
          const SizedBox(height: 24),
          const Text('通知预览', style: BodyTitleStyle(size: 18)),
          const SizedBox(height: 12),
          Container(
            key: const Key('ios-notification-preview'),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.94),
              borderRadius: BorderRadius.circular(20),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x14000000),
                  blurRadius: 18,
                  offset: Offset(0, 6),
                ),
              ],
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.asset(
                    'assets/logo/logo.png',
                    width: 42,
                    height: 42,
                    fit: BoxFit.cover,
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '跳跳跳绳',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          Text('现在', style: BodyMutedStyle(size: 12)),
                        ],
                      ),
                      SizedBox(height: 8),
                      Text(
                        NotificationService.reminderTitle,
                        style: BodyTitleStyle(),
                      ),
                      SizedBox(height: 4),
                      Text(
                        NotificationService.reminderBody,
                        style: BodyMutedStyle(),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            '开启后将以 iOS 横幅通知提醒；若在系统设置中关闭通知，App 内状态也会同步为关闭。',
            style: BodyMutedStyle(),
          ),
        ],
      ),
    );
  }
}

class SettingsPanel extends StatelessWidget {
  const SettingsPanel({
    required this.weightKg,
    required this.dailyGoal,
    required this.notificationsEnabled,
    required this.onOpenPersonalInfo,
    required this.onOpenDailyGoal,
    required this.onOpenNotifications,
    required this.onOpenLanguage,
    super.key,
  });

  final double weightKg;
  final int dailyGoal;
  final bool notificationsEnabled;
  final VoidCallback onOpenPersonalInfo;
  final VoidCallback onOpenDailyGoal;
  final VoidCallback onOpenNotifications;
  final VoidCallback onOpenLanguage;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: Container(
        color: Colors.white,
        child: Column(
          children: [
            SettingsTile(
              icon: Icons.person_outline_rounded,
              title: '个人信息',
              badge: weightKg > 0 ? '${weightKg.toStringAsFixed(1)} kg' : '未设置',
              onTap: onOpenPersonalInfo,
            ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: Divider(height: 1, color: AppColors.line),
            ),
            SettingsTile(
              key: const Key('profile-daily-goal-settings'),
              icon: Icons.flag_outlined,
              title: '运动目标',
              badge: '${formatInteger(dailyGoal)} 次',
              onTap: onOpenDailyGoal,
            ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: Divider(height: 1, color: AppColors.line),
            ),
            SettingsTile(
              key: const Key('profile-notification-settings'),
              icon: Icons.notifications_none_rounded,
              title: '推送通知',
              badge: notificationsEnabled ? '已开启' : '已关闭',
              onTap: onOpenNotifications,
            ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: Divider(height: 1, color: AppColors.line),
            ),
            SettingsTile(
              key: const Key('profile-language-settings'),
              icon: Icons.language_rounded,
              title: '语言',
              badge: AppLocaleController.instance.displayName,
              onTap: onOpenLanguage,
            ),
          ],
        ),
      ),
    );
  }
}

class AppleHealthDisclosureCard extends StatelessWidget {
  const AppleHealthDisclosureCard({this.useReviewDisclosure = true, super.key});

  final bool useReviewDisclosure;

  @override
  Widget build(BuildContext context) {
    final title = useReviewDisclosure ? 'HealthKit 同步（Apple 健康）' : 'Apple 健康同步';
    final description = useReviewDisclosure
        ? '授权后，每次完成跳绳训练，本应用会通过 Apple HealthKit 自动写入「跳绳」运动、训练时长和估算活动能量。跳数作为自定义附加信息保存，不会显示为 Apple 健康的标准跳数指标。首次保存时会请求授权；本应用只写入，不读取健康数据。'
        : '完成跳绳训练后，应用会将训练时长、估算活动能量和跳数附加信息写入 Apple 健康。本应用不会读取健康数据。';
    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.softPanel,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.favorite_outline_rounded,
              color: AppColors.orange,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  appLocalized(context, title),
                  style: const BodyTitleStyle(),
                ),
                const SizedBox(height: 6),
                Text(
                  appLocalized(context, description),
                  style: const BodyMutedStyle(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class SettingsTile extends StatelessWidget {
  const SettingsTile({
    required this.icon,
    required this.title,
    this.badge,
    this.onTap,
    super.key,
  });

  final IconData icon;
  final String title;
  final String? badge;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: AppColors.softPanel,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: AppColors.orange, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                appLocalized(context, title),
                style: const BodyTitleStyle(),
              ),
            ),
            if (badge != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.softPanel,
                  borderRadius: BorderRadius.circular(2),
                ),
                child: Text(badge!, style: const TextStyle(fontSize: 10)),
              ),
            const SizedBox(width: 8),
            const Icon(Icons.chevron_right_rounded, color: AppColors.muted),
          ],
        ),
      ),
    );
  }
}

class SessionTile extends StatelessWidget {
  const SessionTile({
    required this.title,
    required this.time,
    required this.calories,
    required this.duration,
    this.active = false,
    super.key,
  });

  final String title;
  final String time;
  final String calories;
  final String duration;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: active
                  ? AppColors.orange.withValues(alpha: 0.1)
                  : AppColors.line,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              active ? Icons.directions_run_rounded : Icons.timer_rounded,
              color: active ? AppColors.orange : AppColors.muted,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  appLocalized(context, title),
                  style: const BodyTitleStyle(),
                ),
                Text(appLocalized(context, time), style: const LabelStyle()),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                appLocalized(context, calories),
                style: TextStyle(
                  color: active ? AppColors.orange : AppColors.text,
                  fontWeight: FontWeight.w800,
                  fontSize: 14,
                ),
              ),
              Text(appLocalized(context, duration), style: const LabelStyle()),
            ],
          ),
        ],
      ),
    );
  }
}

class SmallStat extends StatelessWidget {
  const SmallStat({required this.label, required this.value, super.key});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(appLocalized(context, label), style: const LabelStyle()),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            color: AppColors.text,
            fontSize: 24,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}

class UnitNumber extends StatelessWidget {
  const UnitNumber({
    required this.value,
    required this.unit,
    this.large = false,
    super.key,
  });

  final String value;
  final String unit;
  final bool large;

  @override
  Widget build(BuildContext context) {
    return RichText(
      text: TextSpan(
        text: value,
        style: TextStyle(
          color: large ? AppColors.orange : AppColors.text,
          fontSize: large ? 36 : 24,
          height: large ? 1.1 : 1.33,
          fontWeight: FontWeight.w800,
        ),
        children: [
          TextSpan(
            text: ' ${appLocalized(context, unit)}',
            style: TextStyle(
              color: AppColors.muted,
              fontSize: large ? 16 : 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class OutlineFullButton extends StatelessWidget {
  const OutlineFullButton(this.label, {required this.onPressed, super.key});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          side: const BorderSide(color: AppColors.border, width: 2),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
        ),
        child: Text(
          appLocalized(context, label),
          style: const TextStyle(
            color: AppColors.text,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

class ProBadge extends StatelessWidget {
  const ProBadge({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: AppColors.orange,
        borderRadius: BorderRadius.circular(2),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.workspace_premium_rounded, color: Colors.white, size: 12),
          SizedBox(width: 3),
          Text(
            'PRO',
            style: TextStyle(
              color: Colors.white,
              fontSize: 10,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {this.size = 24, super.key});

  final String text;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Text(
      appLocalized(context, text),
      style: BodyTitleStyle(size: size, height: 1.33),
    );
  }
}

class LabelStyle extends TextStyle {
  const LabelStyle()
    : super(
        color: AppColors.muted,
        fontSize: 12,
        height: 1.33,
        fontWeight: FontWeight.w600,
      );
}

class BodyTitleStyle extends TextStyle {
  const BodyTitleStyle({double size = 16, double height = 1.5})
    : super(
        color: AppColors.text,
        fontSize: size,
        height: height,
        fontWeight: FontWeight.w600,
      );
}

class BodyMutedStyle extends TextStyle {
  const BodyMutedStyle({double size = 16})
    : super(
        color: AppColors.muted,
        fontSize: size,
        height: 1.5,
        fontWeight: FontWeight.w500,
      );
}
