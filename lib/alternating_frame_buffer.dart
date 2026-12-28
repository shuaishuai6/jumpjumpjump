import 'dart:typed_data';

/// Keep distinct lower-leg images during one slow inference. Only the regular
/// pose pipeline can turn them into events, including all camera motion checks.
class AlternatingFrameBuffer<T> {
  final _frames = <({Duration at, T frame})>[];
  final _patch = Uint8List(12 * 24);
  final _current = Uint8List(12 * 24);
  Duration? _start;
  Duration? _reference;

  void reset() {
    _frames.clear();
    _start = _reference = null;
  }

  void observe(
    T frame,
    Duration at,
    Uint8List pixels,
    int width,
    int height,
    int stride,
    double center,
    double feet,
    double span,
  ) {
    final start = _start;
    if (start != null &&
        (at <= start || at - start > const Duration(milliseconds: 550))) {
      reset();
    }
    if (_frames.length >= 3 ||
        (_reference != null &&
            at - _reference! < const Duration(milliseconds: 100))) {
      return;
    }
    final left = center - span * .22, top = feet - span * .22;
    if (!left.isFinite ||
        !top.isFinite ||
        left < 0 ||
        center + span * .22 >= 1 ||
        top < 0 ||
        feet + span * .10 >= 1 ||
        span <= 0 ||
        width <= 0 ||
        height <= 0 ||
        stride < width * 4 ||
        pixels.length < stride * height) {
      return;
    }
    var diff = 0;
    for (var i = 0; i < _patch.length; i++) {
      final x = ((left + span * .44 * (i % 12) / 12) * width).floor();
      final y = ((top + span * .32 * (i ~/ 12) / 24) * height).floor();
      final green = pixels[y * stride + x * 4 + 1];
      diff += (green - _patch[i]).abs();
      _current[i] = green;
    }
    if (_reference != null) {
      if (diff < _patch.length * 5) return;
      _frames.add((at: at, frame: frame));
    }
    _patch.setAll(0, _current);
    _start ??= at;
    _reference = at;
  }

  List<T> take(Duration latest) {
    final start = _start;
    final result = <T>[];
    if (start != null &&
        latest - start >= const Duration(milliseconds: 180) &&
        latest - start <= const Duration(milliseconds: 550)) {
      for (final item in _frames) {
        if (latest - item.at >= const Duration(milliseconds: 55)) {
          result.add(item.frame);
        }
      }
    }
    reset();
    return result;
  }
}
