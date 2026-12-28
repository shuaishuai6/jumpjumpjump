/// A motion detector's proposed repetition; all times are capture times.
enum JumpEventKind { left, right, both, body }

class JumpEvent {
  const JumpEvent({required this.kind, required this.start, required this.end});
  final JumpEventKind kind;
  final Duration start;
  final Duration end;
  bool get isFoot => kind == JumpEventKind.left || kind == JumpEventKind.right;
}

class JumpEventResult {
  const JumpEventResult(this.accepted, this.reason);
  final bool accepted;
  final String reason;
}

class _AcceptedJump {
  _AcceptedJump(this.event);
  final JumpEvent event;
  bool matchedBody = false;
  bool matchedFoot = false;
  JumpEventKind? matchedFootKind;
  Duration? matchedFootEnd;
}

/// Serializes candidate decisions and matches different detector outputs.
/// Timing values are conservative starting points, not measured guarantees.
class JumpEventArbiter {
  JumpEventArbiter({
    this.crossDetectorTolerance = const Duration(milliseconds: 110),
  });

  final Duration crossDetectorTolerance;
  final List<_AcceptedJump> _recent = [];
  String lastDecision = 'none';
  String lastContext = '-';

  void reset() {
    _recent.clear();
    lastDecision = 'reset';
    lastContext = '-';
  }

  JumpEventResult submit(JumpEvent event) {
    lastContext = '-';
    if (event.start > event.end ||
        (_recent.isNotEmpty && event.end < _recent.last.event.end)) {
      lastDecision = 'invalid_time';
      return JumpEventResult(false, lastDecision);
    }
    _recent.removeWhere(
      (item) => event.end - item.event.end > const Duration(seconds: 2),
    );
    for (final item in _recent.reversed) {
      final previous = item.event;
      final distance = event.end - previous.end;
      final intersects =
          event.start <= previous.end && previous.start <= event.end;
      final sameInstant = distance <= crossDetectorTolerance;
      // A body event can already have absorbed one foot. A second foot
      // landing on that same frame is still part of the same repetition.
      if (event.isFoot &&
          !previous.isFoot &&
          item.matchedFootKind != null &&
          item.matchedFootKind != event.kind &&
          item.matchedFootEnd == event.end &&
          intersects &&
          sameInstant) {
        lastContext =
            '${previous.kind.name}:${previous.start.inMilliseconds}-${previous.end.inMilliseconds},matched:${item.matchedFootKind!.name}:${item.matchedFootEnd!.inMilliseconds}';
        lastDecision = 'simultaneous_feet';
        return JumpEventResult(false, lastDecision);
      }
      if (event.isFoot &&
          item.matchedFootKind == event.kind &&
          (event.start < item.matchedFootEnd! ||
              event.end <= item.matchedFootEnd!)) {
        lastContext =
            '${event.kind.name}:matched-${item.matchedFootEnd!.inMilliseconds}';
        lastDecision = 'duplicate_same_source';
        return JumpEventResult(false, lastDecision);
      }
      // A slow detector may report the same physical foot cycle much later.
      // A new cycle may start on the frame where the previous cycle ended.
      if (event.kind == previous.kind &&
          intersects &&
          (event.start < previous.end || event.end <= previous.end)) {
        lastContext =
            '${previous.kind.name}:${previous.start.inMilliseconds}-${previous.end.inMilliseconds}';
        lastDecision = 'duplicate_same_source';
        return JumpEventResult(false, lastDecision);
      }
      if (event.isFoot &&
          previous.isFoot &&
          event.kind != previous.kind &&
          intersects &&
          sameInstant) {
        lastContext =
            '${previous.kind.name}:${previous.start.inMilliseconds}-${previous.end.inMilliseconds}';
        lastDecision = 'simultaneous_feet';
        return JumpEventResult(false, lastDecision);
      }
      if (event.isFoot != previous.isFoot && intersects && sameInstant) {
        if (event.isFoot && !item.matchedFoot) {
          lastContext =
              '${previous.kind.name}:${previous.start.inMilliseconds}-${previous.end.inMilliseconds}';
          item.matchedFoot = true;
          item.matchedFootKind = event.kind;
          item.matchedFootEnd = event.end;
          lastDecision = 'merged_with_body';
          return JumpEventResult(false, lastDecision);
        }
        if (!event.isFoot && !item.matchedBody) {
          lastContext =
              '${previous.kind.name}:${previous.start.inMilliseconds}-${previous.end.inMilliseconds}';
          item.matchedBody = true;
          lastDecision = 'merged_with_foot';
          return JumpEventResult(false, lastDecision);
        }
      }
      if (!event.isFoot && !previous.isFoot && intersects && sameInstant) {
        lastContext =
            '${previous.kind.name}:${previous.start.inMilliseconds}-${previous.end.inMilliseconds}';
        lastDecision = 'merged_body_detectors';
        return JumpEventResult(false, lastDecision);
      }
      // Keep looking for an older overlapping candidate of the same foot.
    }
    _recent.add(_AcceptedJump(event));
    lastDecision = 'accepted';
    return JumpEventResult(true, lastDecision);
  }
}
