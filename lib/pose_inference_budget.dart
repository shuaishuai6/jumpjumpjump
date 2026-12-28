// One transition per recording avoids oscillating between landmark models.
class PoseInferenceBudget {
  Duration? _start;
  Duration? _last;
  int _frames = 0;
  int _micros = 0;
  int _slowWindows = 0;
  bool _failed = false;
  bool useBase = false;
  int meanMs = 0;
  double fps = 0;

  void rejectBase() {
    useBase = false;
    _failed = true;
  }

  void observe(Duration timestamp, Duration latency) {
    final last = _last;
    _last = timestamp;
    if (last == null ||
        timestamp <= last ||
        timestamp - last > const Duration(seconds: 1)) {
      _start = timestamp;
      _frames = _micros = _slowWindows = 0;
      return;
    }
    _frames++;
    _micros += latency.inMicroseconds;
    final elapsed = timestamp - _start!;
    if (elapsed < const Duration(seconds: 1)) return;
    fps = _frames * Duration.microsecondsPerSecond / elapsed.inMicroseconds;
    meanMs = _micros ~/ (_frames * 1000);
    // At three jumps per second, 15 samples/s gives five poses per jump.
    // Low camera FPS alone is not evidence of detector overload.
    _slowWindows = fps < 15 && meanMs >= 65 ? _slowWindows + 1 : 0;
    if (!_failed && _slowWindows >= 2) useBase = true;
    _start = timestamp;
    _frames = _micros = 0;
  }
}
