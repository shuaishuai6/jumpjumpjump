import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'umeng_analytics_service.dart';

/// Shows the full privacy policy before enabling optional analytics.
class PrivacyConsentGate extends StatefulWidget {
  const PrivacyConsentGate({required this.child, super.key});

  static const consentPreferenceKey = 'privacy_policy_consent_version';
  static const consentVersion = '2026-10-03';

  final Widget child;

  @override
  State<PrivacyConsentGate> createState() => _PrivacyConsentGateState();
}

class _PrivacyConsentGateState extends State<PrivacyConsentGate> {
  bool _checkingConsent = true;
  bool _showPrompt = false;

  @override
  void initState() {
    super.initState();
    unawaited(_loadConsent());
  }

  Future<void> _loadConsent() async {
    var hasConsent = false;
    try {
      final preferences = await SharedPreferences.getInstance();
      hasConsent =
          preferences.getString(PrivacyConsentGate.consentPreferenceKey) ==
          PrivacyConsentGate.consentVersion;
    } catch (_) {
      // If local preferences are unavailable, keep analytics disabled until
      // the user explicitly confirms this session.
    }

    if (!mounted) return;
    setState(() {
      _checkingConsent = false;
      _showPrompt = !hasConsent;
    });

    if (hasConsent) {
      unawaited(UmengAnalyticsService.initializeAndTrackTest());
    }
  }

  Future<void> _acceptConsent() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setString(
        PrivacyConsentGate.consentPreferenceKey,
        PrivacyConsentGate.consentVersion,
      );
    } catch (_) {
      // The current session can still honor the user's choice. If persistence
      // failed, the prompt will be shown again on the next launch.
    }

    if (!mounted) return;
    setState(() {
      _showPrompt = false;
    });
    unawaited(UmengAnalyticsService.initializeAndTrackTest());
  }

  @override
  Widget build(BuildContext context) {
    if (_checkingConsent || !_showPrompt) return widget.child;

    return Directionality(
      textDirection: TextDirection.ltr,
      child: Stack(
        children: [
          widget.child,
          const Positioned.fill(
            child: ModalBarrier(color: Color(0x99000000), dismissible: false),
          ),
          Positioned.fill(
            child: SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: _PrivacyConsentCard(
                    onAccept: _acceptConsent,
                    onDecline: () => setState(() => _showPrompt = false),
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

class _PrivacyConsentCard extends StatelessWidget {
  const _PrivacyConsentCard({required this.onAccept, required this.onDecline});

  final VoidCallback onAccept;
  final VoidCallback onDecline;

  @override
  Widget build(BuildContext context) {
    var maxHeight = MediaQuery.sizeOf(context).height * 0.84;
    if (maxHeight < 440) maxHeight = 440;
    if (maxHeight > 720) maxHeight = 720;

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: 480,
        minHeight: 440,
        maxHeight: maxHeight,
      ),
      child: Material(
        color: const Color(0xfffcfaf8),
        borderRadius: BorderRadius.circular(28),
        elevation: 14,
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 22, 22, 14),
          child: Column(
            children: [
              Row(
                children: [
                  Image.asset(
                    'assets/logo/logo.png',
                    width: 42,
                    height: 42,
                    fit: BoxFit.cover,
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text(
                      '隐私政策',
                      style: TextStyle(
                        color: Color(0xff191c1e),
                        fontSize: 23,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              const Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  '请阅读以下协议，了解我们如何处理应用数据。',
                  style: TextStyle(
                    color: Color(0xff6f625b),
                    fontSize: 13,
                    height: 1.4,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              const Divider(height: 1, color: Color(0xffeadfd8)),
              const SizedBox(height: 4),
              const Expanded(
                child: Scrollbar(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(2, 8, 10, 14),
                    child: _PrivacyPolicyBody(),
                  ),
                ),
              ),
              const Divider(height: 1, color: Color(0xffeadfd8)),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  key: const Key('privacy-consent-accept-button'),
                  onPressed: onAccept,
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xffff6b00),
                    foregroundColor: Colors.white,
                    minimumSize: const Size.fromHeight(52),
                    shape: const StadiumBorder(),
                    textStyle: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  child: const Text('同意并继续'),
                ),
              ),
              SizedBox(
                width: double.infinity,
                child: TextButton(
                  key: const Key('privacy-consent-decline-button'),
                  onPressed: onDecline,
                  style: TextButton.styleFrom(
                    foregroundColor: const Color(0xff8a7770),
                    minimumSize: const Size.fromHeight(40),
                  ),
                  child: const Text('暂不同意'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PrivacyPolicyBody extends StatelessWidget {
  const _PrivacyPolicyBody();

  static const _headingStyle = TextStyle(
    color: Color(0xff191c1e),
    fontSize: 15,
    height: 1.45,
    fontWeight: FontWeight.w800,
  );
  static const _bodyStyle = TextStyle(
    color: Color(0xff4f4540),
    fontSize: 13,
    height: 1.7,
  );

  Widget _section(String title, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: _headingStyle),
          const SizedBox(height: 4),
          Text(text, style: _bodyStyle),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          '跳跳跳绳隐私政策',
          style: TextStyle(
            color: Color(0xffff6b00),
            fontSize: 16,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 3),
        const Text(
          '生效日期：2026年10月3日',
          style: TextStyle(color: Color(0xff8a7770), fontSize: 12),
        ),
        const SizedBox(height: 12),
        const Text(
          '跳跳跳绳重视你的隐私。本政策说明当前版本如何处理应用数据以及第三方统计 SDK 的数据处理。',
          style: _bodyStyle,
        ),
        const SizedBox(height: 16),
        _section(
          '一、信息收集',
          '本应用无需注册或登录。除本政策“第三方服务与统计 SDK”中说明的统计信息外，我们不收集、上传、共享或出售你的个人信息。',
        ),
        _section('二、本地数据', '体重、训练记录、课程进度和自定义计划保存在设备本地，不会上传至服务器。'),
        _section('三、摄像头与动作识别', '摄像头仅用于设备端录制和动作识别。相关视频和识别数据不会上传至云端。'),
        _section(
          '四、Apple 购买服务',
          '会员购买和订阅由 Apple 处理。我们不会获取你的银行卡信息、支付密码或 Apple 账户密码。',
        ),
        _section('五、未成年人使用', '本应用面向年满16周岁的用户使用。'),
        _section(
          '六、第三方服务与统计 SDK',
          '为了解应用启动、活跃、留存和功能使用情况，改进产品体验，本应用接入友盟同欣（北京）科技有限公司提供的友盟移动统计 SDK（U-App，Flutter 封装版本 1.3.1；iOS 统计组件版本以构建锁定版本为准）。该 SDK 用于应用统计分析，不用于广告投放或推送。\n\nSDK 初始化并运行后，可能处理与统计分析相关的设备和应用信息，例如设备标识符、设备型号、系统版本、应用版本、网络连接信息以及应用启动、活跃和自定义事件等使用信息。相关信息用于生成统计报表、分析应用使用情况和保障统计服务稳定运行。\n\n友盟作为第三方服务提供方会按照其隐私政策和 SDK 合规指引处理相关信息。除为提供统计服务所必需的范围外，我们不会将训练记录、体重、视频或自定义计划主动提交给友盟；本应用也未接入友盟推送、广告或崩溃监控产品。',
        ),
        _section(
          '七、数据安全与删除',
          '卸载应用、清除应用数据或更换设备可能导致本地记录无法恢复，请根据系统能力自行管理设备备份。若你对隐私政策有疑问，可发送邮件至 lushunji2018@163.com。',
        ),
      ],
    );
  }
}
