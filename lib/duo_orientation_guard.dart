import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

const _duoHingeChannel = EventChannel('jumping_rhythm/duo_hinge_status');

final ValueNotifier<bool> duoVerticalNavigationActive = ValueNotifier(false);
final ValueNotifier<bool> duoClosedPostureActive = ValueNotifier(false);
final ValueNotifier<int> duoNavigationIndex = ValueNotifier(0);

/// Tracks Duo posture so the side navigation is used in closed and landscape
/// expanded states while keeping the app content visible.
class DuoOrientationGuard extends StatefulWidget {
  const DuoOrientationGuard({
    required this.child,
    this.hingeStatusStream,
    super.key,
  });

  final Widget child;
  final Stream<Object?>? hingeStatusStream;

  @override
  State<DuoOrientationGuard> createState() => _DuoOrientationGuardState();
}

class _DuoOrientationGuardState extends State<DuoOrientationGuard> {
  StreamSubscription<Object?>? _hingeSubscription;
  String? _hingeStatus;

  @override
  void initState() {
    super.initState();
    _listenToHinge();
  }

  @override
  void didUpdateWidget(covariant DuoOrientationGuard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.hingeStatusStream != widget.hingeStatusStream) {
      _hingeSubscription?.cancel();
      _listenToHinge();
    }
  }

  void _listenToHinge() {
    final stream =
        widget.hingeStatusStream ?? _duoHingeChannel.receiveBroadcastStream();
    _hingeSubscription = stream.listen(
      (status) {
        final nextStatus = status is String ? status : null;
        if (!mounted || nextStatus == _hingeStatus) return;
        debugPrint('[DuoHinge] Flutter received status=$nextStatus');
        duoClosedPostureActive.value = nextStatus == 'closed';
        setState(() => _hingeStatus = nextStatus);
      },
      onError: (Object _) {
        duoClosedPostureActive.value = false;
        if (!mounted || _hingeStatus == null) return;
        setState(() => _hingeStatus = null);
      },
    );
  }

  @override
  void dispose() {
    _hingeSubscription?.cancel();
    if (duoVerticalNavigationActive.value) {
      duoVerticalNavigationActive.value = false;
    }
    if (duoClosedPostureActive.value) {
      duoClosedPostureActive.value = false;
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isLandscapeWindow =
            constraints.maxWidth.isFinite &&
            constraints.maxHeight.isFinite &&
            constraints.maxWidth > constraints.maxHeight;
        final useVerticalNavigation =
            _hingeStatus == 'closed' ||
            (_hingeStatus == 'fullyOpen' && isLandscapeWindow);
        if (duoVerticalNavigationActive.value != useVerticalNavigation) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted ||
                duoVerticalNavigationActive.value == useVerticalNavigation) {
              return;
            }
            duoVerticalNavigationActive.value = useVerticalNavigation;
          });
        }
        return widget.child;
      },
    );
  }
}
