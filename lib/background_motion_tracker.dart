import 'dart:math' as math;
import 'dart:typed_data';

/// Estimates translation from pixels outside the detected person. The result is
/// deliberately independent of the two jump detectors and of the phone IMU.
class BackgroundMotionTracker {
  static const int _w = 96;
  static const int _h = 144;
  Uint8List? _anchor;
  Duration? _anchorTime;
  Duration? _lastFrameTime;
  double _anchorOffsetY = 0;
  double _outputOffsetY = 0;
  double _offsetY = 0;
  String diagnostic = 'warming_up';
  bool trackingDiscontinuity = false;

  void reset() {
    _anchor = null;
    _anchorTime = null;
    _lastFrameTime = null;
    _anchorOffsetY = 0;
    _outputOffsetY = 0;
    _offsetY = 0;
    diagnostic = 'warming_up';
    trackingDiscontinuity = false;
  }

  double update({
    required Uint8List bgra,
    required int width,
    required int height,
    required int bytesPerRow,
    required Duration timestamp,
    required double bodyCenterX,
    required double bodyWidth,
  }) {
    trackingDiscontinuity = false;
    final lastFrameTime = _lastFrameTime;
    _lastFrameTime = timestamp;
    if (lastFrameTime != null &&
        (timestamp <= lastFrameTime ||
            timestamp - lastFrameTime > const Duration(milliseconds: 350))) {
      _anchor = null;
      _anchorTime = null;
      trackingDiscontinuity = true;
    }
    if (width <= 0 ||
        height <= 0 ||
        bytesPerRow < width * 4 ||
        bgra.length < bytesPerRow * height) {
      diagnostic = 'unsupported_frame offset=${_offsetY.toStringAsFixed(4)}';
      return _outputOffsetY;
    }
    final current = Uint8List(_w * _h);
    for (var y = 0; y < _h; y++) {
      final row = (y * height ~/ _h) * bytesPerRow;
      for (var x = 0; x < _w; x++) {
        final p = row + (x * width ~/ _w) * 4;
        current[y * _w + x] = (bgra[p] + 2 * bgra[p + 1] + bgra[p + 2]) ~/ 4;
      }
    }
    final anchor = _anchor;
    final anchorTime = _anchorTime;
    if (anchor == null || anchorTime == null || timestamp <= anchorTime) {
      _anchor = current;
      _anchorTime = timestamp;
      _anchorOffsetY = _offsetY;
      diagnostic = 'anchor offset=${_offsetY.toStringAsFixed(4)}';
      return _outputOffsetY;
    }
    // Exclude the entire vertical strip containing the person, including room
    // for moving arms. Require background on both sides to reduce contamination.
    final margin = math.max(0.12, bodyWidth * 0.65);
    final leftEnd = ((bodyCenterX - margin) * _w).floor().clamp(0, _w);
    final rightStart = ((bodyCenterX + margin) * _w).ceil().clamp(0, _w);
    if (leftEnd < 14 || rightStart > _w - 14) {
      diagnostic =
          'background_insufficient offset=${_offsetY.toStringAsFixed(4)}';
      return _outputOffsetY;
    }
    final matches = <(int, int, double)>[
      for (final region in [(10, leftEnd - 9), (rightStart + 9, _w - 10)])
        for (final yrange in [(12, _h ~/ 2), (_h ~/ 2, _h - 12)])
          ?_match(anchor, current, region.$1, region.$2, yrange.$1, yrange.$2),
    ];
    (int, int, double)? best;
    var support = 0;
    for (final candidate in matches) {
      final votes = matches
          .where(
            (other) =>
                (candidate.$1 - other.$1).abs() <= 1 &&
                (candidate.$2 - other.$2).abs() <= 1,
          )
          .length;
      if (votes > support) {
        best = candidate;
        support = votes;
      }
    }
    if (best == null || support < 2) {
      // Never integrate a guess. Re-anchor after lost tracking so the module
      // can recover; callers can see this discontinuity in diagnostics.
      if (timestamp - anchorTime > const Duration(milliseconds: 400)) {
        _anchor = current;
        _anchorTime = timestamp;
        _anchorOffsetY = _offsetY;
        trackingDiscontinuity = true;
        diagnostic =
            'reanchor matches=${matches.length} offset=${_offsetY.toStringAsFixed(4)}';
      } else {
        diagnostic =
            'background_unreliable matches=${matches.length} offset=${_offsetY.toStringAsFixed(4)}';
      }
      return _outputOffsetY;
    }
    final agreeing = matches
        .where(
          (other) =>
              (best!.$1 - other.$1).abs() <= 1 &&
              (best.$2 - other.$2).abs() <= 1,
        )
        .toList();
    final dx =
        agreeing.map((m) => m.$1).reduce((a, b) => a + b) / agreeing.length;
    final dy =
        agreeing.map((m) => m.$2).reduce((a, b) => a + b) / agreeing.length;
    _offsetY = _anchorOffsetY + dy / _h;
    if (dy.abs() >= 4 || dx.abs() >= 3) {
      _anchor = current;
      _anchorTime = timestamp;
      _anchorOffsetY = _offsetY;
    }
    diagnostic =
        'matched dx=${dx.toStringAsFixed(1)} dy=${dy.toStringAsFixed(1)} '
        'offset=${_offsetY.toStringAsFixed(4)} support=$support';
    _outputOffsetY += (_offsetY - _outputOffsetY) * 0.35;
    return _outputOffsetY;
  }

  // Returns current-frame displacement in pixels. Compare multiple independent
  // regions; low-texture or poorly matching backgrounds are not trusted.
  (int, int, double)? _match(
    Uint8List previous,
    Uint8List current,
    int x0,
    int x1,
    int y0,
    int y1,
  ) {
    if (x1 - x0 < 4) return null;
    var texture = 0;
    var samples = 0;
    for (var y = y0; y < y1; y += 4) {
      for (var x = x0; x < x1; x += 3) {
        texture += (previous[y * _w + x] - previous[y * _w + x + 1]).abs();
        samples++;
      }
    }
    if (samples < 16 || texture / samples < 3) return null;
    var best = double.infinity;
    var second = double.infinity;
    var bestX = 0;
    var bestY = 0;
    for (var dy = -9; dy <= 9; dy++) {
      for (var dx = -8; dx <= 8; dx++) {
        var cost = 0;
        for (var y = y0; y < y1; y += 4) {
          for (var x = x0; x < x1; x += 3) {
            cost += (previous[y * _w + x] - current[(y + dy) * _w + x + dx])
                .abs();
          }
        }
        final mean = cost / samples;
        if (mean < best) {
          second = best;
          best = mean;
          bestX = dx;
          bestY = dy;
        } else if (mean < second) {
          second = mean;
        }
      }
    }
    if (best > 22 ||
        second - best < 0.6 ||
        bestX.abs() == 8 ||
        bestY.abs() == 9) {
      return null;
    }
    return (bestX, bestY, best);
  }
}
