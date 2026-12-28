/// Controls diagnostic output without affecting frame processing or counting.
class JumpTraceGate {
  JumpTraceGate({this.interval = const Duration(milliseconds: 300)});

  final Duration interval;
  Duration? _lastEmittedAt;
  int? _lastCount;
  String? _lastEvent;
  int suppressed = 0;

  bool shouldLog({
    required Duration timestamp,
    required int count,
    required String eventKey,
  }) {
    final previous = _lastEmittedAt;
    final periodic =
        previous == null ||
        timestamp < previous ||
        timestamp - previous >= interval;
    if (periodic || count != _lastCount || eventKey != _lastEvent) {
      _lastEmittedAt = timestamp;
      _lastCount = count;
      _lastEvent = eventKey;
      return true;
    }
    suppressed++;
    return false;
  }

  void reset() {
    _lastEmittedAt = null;
    _lastCount = null;
    _lastEvent = null;
    suppressed = 0;
  }
}
