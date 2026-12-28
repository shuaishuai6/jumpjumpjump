/// Estimates displayed pace from recent accepted jump timestamps.
/// It never changes which events are accepted by the counter.
class JumpPaceEstimator {
  JumpPaceEstimator({this.maxGap = const Duration(milliseconds: 1800)});

  final Duration maxGap;
  final List<Duration> _intervals = [];
  Duration? _lastTimestamp;

  int record(Duration timestamp) {
    final previous = _lastTimestamp;
    _lastTimestamp = timestamp;
    if (previous == null) return 0;
    final interval = timestamp - previous;
    if (interval <= Duration.zero || interval > maxGap) {
      _intervals.clear();
      return 0;
    }
    _intervals.add(interval);
    if (_intervals.length > 7) _intervals.removeAt(0);
    if (_intervals.length < 3) return 0;
    final sorted = _intervals.map((value) => value.inMicroseconds).toList()
      ..sort();
    final middle = sorted.length ~/ 2;
    final median = sorted.length.isOdd
        ? sorted[middle].toDouble()
        : (sorted[middle - 1] + sorted[middle]) / 2;
    return (60000000 / median).round();
  }

  void reset() {
    _lastTimestamp = null;
    _intervals.clear();
  }
}
