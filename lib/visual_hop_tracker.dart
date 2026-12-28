import 'dart:math' as math;
import 'dart:typed_data';

import 'jump_counter.dart';

/// Bounded snapshots at camera ingress, including frames skipped by inference.
/// Never retain camera buffers or read pixels newer than the pose being checked.
class VisualHopTracker {
  static const _w = 80, _h = 240;
  final _images = List.generate(24, (_) => Uint8List(_w * _h));
  final _times = List.filled(24, -1);
  int _next = 0;
  int _last = -1;

  void reset() {
    _times.fillRange(0, _times.length, -1);
    _last = -1;
  }

  void capture(
    Duration timestamp,
    Uint8List bgra,
    int width,
    int height,
    int stride,
  ) {
    final ms = timestamp.inMilliseconds;
    if (ms <= _last || ms - _last > 150) reset();
    if (_last >= 0 && ms - _last < 24) return;
    if (width < _w ||
        height < _h ||
        stride < width * 4 ||
        bgra.length < stride * height) {
      reset();
      return;
    }
    final image = _images[_next];
    var index = 0;
    for (var y = 0; y < _h; y++) {
      final row = (y * height ~/ _h) * stride;
      for (var x = 0; x < _w; x++) {
        final i = row + (x * width ~/ _w) * 4;
        image[index++] = (bgra[i] + 2 * bgra[i + 1] + bgra[i + 2]) >> 2;
      }
    }
    _last = _times[_next] = ms;
    _next = (_next + 1) % _images.length;
  }

  bool confirms(JumpPoseSample pose, Duration start) {
    final end = pose.timestamp.inMilliseconds;
    final begin = start.inMilliseconds;
    final first = _times.indexOf(begin);
    final last = _times.indexOf(end);
    if (first < 0 || last < 0 || end - begin < 165 || end - begin > 430) {
      return false;
    }
    if (pose.hipY == null ||
        pose.leftFootY == null ||
        pose.rightFootY == null) {
      return false;
    }
    final x = (pose.bodyCenterX * _w).round();
    final hip = (pose.hipY! * _h).round();
    final feet = ((pose.leftFootY! + pose.rightFootY!) * _h / 2).round();
    final span = (pose.bodySpan * _h).round();
    final radius = (pose.bodyWidth * _w * .48).round().clamp(3, 10);
    final limit = (span * .10).round().clamp(4, 14);
    final torso = hip - span ~/ 3;
    if (x - radius < 22 ||
        x + radius >= _w - 22 ||
        torso < limit ||
        feet + span ~/ 10 + limit >= _h ||
        feet <= hip) {
      return false;
    }
    final a = _images[first], b = _images[last];
    for (var i = 0; i < _times.length; i++) {
      final t = _times[i];
      if (t - begin < 65 || end - t < 55 || end - t > 245) continue;
      final peak = _images[i];
      bool matches(Uint8List ground) {
        if (!_stable(ground, peak, torso, feet)) return false;
        final body = _lift(
          ground,
          peak,
          x - radius,
          x + radius,
          torso,
          hip,
          limit,
        );
        if (body < math.max(2, span ~/ 40)) return false;
        final top = feet - span ~/ 24, bottom = feet + span ~/ 10;
        final left = _lift(
          ground,
          peak,
          x - radius,
          x,
          top,
          bottom,
          limit,
          foot: true,
        );
        final right = _lift(
          ground,
          peak,
          x,
          x + radius,
          top,
          bottom,
          limit,
          foot: true,
        );
        return left > 0 &&
            right > 0 &&
            (left - right).abs() <= 2 &&
            math.max(left, right) <= body + 2;
      }

      if (matches(a) && matches(b)) return true;
    }
    return false;
  }

  // Both margins need vertical texture. Reject global camera translation
  // and blank backgrounds where a stationary reference cannot be verified.
  bool _stable(Uint8List a, Uint8List b, int top, int bottom) {
    for (final edge in [15, _w - 22]) {
      var error = 0, texture = 0, n = 0;
      for (var y = top; y < bottom; y += 3) {
        for (var x = edge; x < edge + 7; x += 2) {
          final i = y * _w + x;
          error += (a[i] - b[i]).abs();
          texture += (a[i] - a[i + 2 * _w]).abs();
          n++;
        }
      }
      if (texture < n || error > 6 * n || error > texture * .65) return false;
    }
    return true;
  }

  // Match a vertical translation against the unshifted patch and downward
  // alternatives. Weak or ambiguous matches do not support a jump.
  int _lift(
    Uint8List a,
    Uint8List b,
    int x0,
    int x1,
    int y0,
    int y1,
    int limit, {
    bool foot = false,
  }) {
    var best = 1 << 30, zero = 0, shift = 0;
    for (var d = -limit; d <= limit; d++) {
      var cost = 0;
      for (var y = y0; y < y1; y++) {
        for (var x = x0; x < x1; x++) {
          final i = y * _w + x;
          cost += (a[i] - b[i - d * _w]).abs();
        }
      }
      if (d == 0) zero = cost;
      if (cost < best) {
        best = cost;
        shift = d;
      }
    }
    return zero >= (x1 - x0) * (y1 - y0) * 3 && best < zero * (foot ? .92 : .75)
        ? shift
        : 0;
  }
}
