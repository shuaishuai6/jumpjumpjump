import 'dart:math' as math;
import 'dart:typed_data';

import 'jump_counter.dart';

/// Conservative image-space evidence for a person that is actually stationary.
/// Ambiguous, low-texture, or moving images are always passed through.
class VisualStillnessGate {
  static const int _w = 96, _h = 144;
  Uint8List? _anchor;
  Uint8List? _anchorMask;
  Duration? _lastTime;
  Duration? _stillSince;
  List<_Region>? _regions;
  Duration? _lastEvidence;
  int _evidence = 0;
  String diagnostic = 'warming_up';

  void reset() {
    _anchor = null;
    _anchorMask = null;
    _lastTime = null;
    _stillSince = null;
    _regions = null;
    _lastEvidence = null;
    _evidence = 0;
    diagnostic = 'warming_up';
  }

  bool update({
    required Uint8List bgra,
    required int width,
    required int height,
    required int bytesPerRow,
    required JumpPoseSample sample,
  }) {
    final time = sample.timestamp;
    final prev = _lastTime;
    _lastTime = time;
    if (width <= 0 ||
        height <= 0 ||
        bytesPerRow < width * 4 ||
        bgra.length < bytesPerRow * height ||
        sample.hipY == null ||
        sample.leftFootY == null ||
        sample.rightFootY == null ||
        sample.confidence < 0.45 ||
        !sample.handsVisible ||
        sample.feetVisible == false ||
        sample.torsoVisible == false ||
        sample.lowerBodyVisible == false) {
      reset();
      diagnostic = 'unavailable';
      return false;
    }
    if (prev != null &&
        (time <= prev || time - prev > const Duration(milliseconds: 250))) {
      reset();
      _lastTime = time;
    }
    final pixels = Uint8List(_w * _h);
    final mask = Uint8List(_w * _h);
    for (var y = 0; y < _h; y++) {
      final row = (y * height ~/ _h) * bytesPerRow;
      for (var x = 0; x < _w; x++) {
        final i = row + (x * width ~/ _w) * 4;
        final b = bgra[i], g = bgra[i + 1], r = bgra[i + 2];
        pixels[y * _w + x] = (r + 2 * g + b) ~/ 4;
        // Avoid tracking bright green annotations on recorded screens.
        mask[y * _w + x] = (g > 140 && g > r * 1.35 && g > b * 1.35) ? 0 : 1;
      }
    }
    if (_anchor == null || _regions == null) {
      _setAnchor(pixels, mask, sample);
      diagnostic = 'anchor';
      return false;
    }
    final matches = _regions!
        .map((r) => _match(_anchor!, _anchorMask!, pixels, mask, r))
        .toList();
    final a = matches[0],
        b = matches[1],
        upper = matches[2],
        lower = matches[3];
    final valid =
        a != null &&
        b != null &&
        upper != null &&
        lower != null &&
        (a.dx - b.dx).abs() <= 1 &&
        (a.dy - b.dy).abs() <= 1;
    var agrees = false;
    var motion = false;
    if (valid) {
      final dx = (a.dx + b.dx) / 2, dy = (a.dy + b.dy) / 2;
      final dist = math.max(
        math.max((upper.dx - dx).abs(), (upper.dy - dy).abs()),
        math.max((lower.dx - dx).abs(), (lower.dy - dy).abs()),
      );
      agrees = dist <= 0.6 && upper.cost < 3.0 && lower.cost < 3.0;
      motion = dist > 0.6;
    }
    if (motion ||
        (_lastEvidence != null &&
            time - _lastEvidence! > const Duration(milliseconds: 200))) {
      _stillSince = null;
      _evidence = 0;
    }
    if (agrees) {
      _stillSince ??= time;
      _lastEvidence = time;
      _evidence++;
    }
    final duration = _stillSince == null ? Duration.zero : time - _stillSince!;
    final blocked =
        agrees &&
        !motion &&
        _stillSince != null &&
        _lastEvidence != null &&
        time - _lastEvidence! <= const Duration(milliseconds: 100) &&
        duration >= const Duration(milliseconds: 800) &&
        _evidence >= 8;
    diagnostic =
        'still=$blocked ms=${duration.inMilliseconds} evidence=$_evidence agrees=$agrees motion=$motion bg=$a/$b person=$upper/$lower';
    _setAnchor(pixels, mask, sample);
    return blocked;
  }

  void _setAnchor(Uint8List pixels, Uint8List mask, JumpPoseSample sample) {
    _anchor = pixels;
    _anchorMask = mask;
    final x = sample.bodyCenterX * _w;
    final half = math.max(5.0, sample.bodyWidth * _w * .48);
    final hip = sample.hipY! * _h;
    final foot = (sample.leftFootY! + sample.rightFootY!) * .5 * _h;
    final span = sample.bodySpan * _h;
    _regions = [
      _Region(7, (x - half - 5).floor(), 12, _h - 12),
      _Region((x + half + 5).ceil(), _w - 7, 12, _h - 12),
      _Region(
        (x - half).floor(),
        (x + half).ceil(),
        (hip - span * .33).floor(),
        (hip - span * .08).floor(),
      ),
      _Region(
        (x - half).floor(),
        (x + half).ceil(),
        (hip + span * .10).floor(),
        (foot - span * .08).floor(),
      ),
    ];
  }

  _Match? _match(
    Uint8List anchor,
    Uint8List anchorMask,
    Uint8List current,
    Uint8List mask,
    _Region r,
  ) {
    final x0 = r.x0.clamp(6, _w - 7), x1 = r.x1.clamp(6, _w - 7);
    final y0 = r.y0.clamp(6, _h - 7), y1 = r.y1.clamp(6, _h - 7);
    if (x1 - x0 < 4 || y1 - y0 < 6) return null;
    var texture = 0, count = 0;
    for (var y = y0; y < y1; y += 3) {
      for (var x = x0; x < x1; x += 2) {
        final i = y * _w + x;
        if (anchorMask[i] == 0) continue;
        texture += (anchor[i] - anchor[i + 1]).abs();
        count++;
      }
    }
    if (count < 20 || texture / count < 2.0) return null;
    var best = double.infinity, second = double.infinity;
    var bx = 0, by = 0;
    for (var dy = -5; dy <= 5; dy++) {
      for (var dx = -5; dx <= 5; dx++) {
        var cost = 0, n = 0;
        for (var y = y0; y < y1; y += 3) {
          for (var x = x0; x < x1; x += 2) {
            final i = y * _w + x, j = (y + dy) * _w + x + dx;
            if (anchorMask[i] == 0 || mask[j] == 0) continue;
            cost += (anchor[i] - current[j]).abs();
            n++;
          }
        }
        if (n < count * .75) continue;
        final score = cost / n;
        if (score < best) {
          second = best;
          best = score;
          bx = dx;
          by = dy;
        } else if (score < second) {
          second = score;
        }
      }
    }
    if (!best.isFinite ||
        best > 12 ||
        second - best < 0.7 ||
        bx.abs() == 5 ||
        by.abs() == 5) {
      return null;
    }
    return _Match(bx, by, best);
  }
}

class _Region {
  const _Region(this.x0, this.x1, this.y0, this.y1);
  final int x0, x1, y0, y1;
}

class _Match {
  const _Match(this.dx, this.dy, this.cost);
  final int dx, dy;
  final double cost;
  @override
  String toString() => '$dx/$dy/${cost.toStringAsFixed(2)}';
}
