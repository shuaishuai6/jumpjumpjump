import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:jumping_rhythm/jump_counter.dart';
import 'package:jumping_rhythm/unified_jump_counter.dart';
import 'package:jumping_rhythm/visual_stillness_gate.dart';

const _width = 96, _height = 144;
Uint8List _frame({
  double left = 0,
  double right = 0,
  double body = 0,
  int bg = 0,
}) {
  final bytes = Uint8List(_width * _height * 4);
  int texture(int x, int y) => (x * 17 + y * 13 + x * y * 7) & 255;
  for (var y = 0; y < _height; y++) {
    for (var x = 0; x < _width; x++) {
      final isBody = x >= 38 && x < 58 && y - bg >= 30 && y - bg < 108;
      var value = (x * 31 + (y - bg) * 11 + x * (y - bg) * 3) & 255;
      if (isBody) {
        var sy = y - bg - body;
        if (y - bg >= 74) sy -= x < 48 ? left : right;
        final y0 = sy.floor(), fraction = sy - y0;
        value =
            (texture(x, y0) * (1 - fraction) + texture(x, y0 + 1) * fraction)
                .round();
      }
      final i = (y * _width + x) * 4;
      bytes[i] = bytes[i + 1] = bytes[i + 2] = value;
      bytes[i + 3] = 255;
    }
  }
  return bytes;
}

JumpPoseSample _sample(
  int i, {
  double left = 0,
  double right = 0,
  double body = 0,
  int bg = 0,
}) => JumpPoseSample(
  timestamp: Duration(milliseconds: i * 33),
  centerY: .4 + (body + bg) / _height,
  confidence: .95,
  visibleLandmarkCount: 12,
  bodySpan: .45,
  bodyCenterX: .5,
  bodyWidth: .21,
  hipY: .42 + (body + bg) / _height,
  leftFootY: .73 + (body + bg - left) / _height,
  rightFootY: .73 + (body + bg - right) / _height,
);

bool _update(
  VisualStillnessGate gate,
  int i, {
  double left = 0,
  double right = 0,
  double body = 0,
  int bg = 0,
}) => gate.update(
  bgra: _frame(left: left, right: right, body: body, bg: bg),
  width: _width,
  height: _height,
  bytesPerRow: _width * 4,
  sample: _sample(i, left: left, right: right, body: body, bg: bg),
);

void main() {
  test(
    'recognizes an unmoving image despite landmark noise and camera translation',
    () {
      final gate = VisualStillnessGate();
      var blocked = 0;
      for (var i = 0; i < 160; i++) {
        final bg = (2 * math.sin(i / 15)).round();
        // The image is stationary relative to the background; only the pose
        // landmarks wobble, as they do in the supplied frozen-frame recording.
        final sample = _sample(
          i,
          bg: bg,
          left: (i.isEven ? 1 : -1).toDouble(),
          right: (i.isEven ? -.7 : .7),
        );
        if (gate.update(
          bgra: _frame(bg: bg),
          width: _width,
          height: _height,
          bytesPerRow: _width * 4,
          sample: sample,
        )) {
          blocked++;
        }
      }
      expect(blocked, greaterThan(70));
    },
  );

  test('unreliable image input and frame gaps pass through', () {
    final gate = VisualStillnessGate();
    for (var i = 0; i < 50; i++) {
      _update(gate, i);
    }
    expect(_update(gate, 50), isTrue);
    expect(
      gate.update(
        bgra: Uint8List(1),
        width: _width,
        height: _height,
        bytesPerRow: _width * 4,
        sample: _sample(51),
      ),
      isFalse,
    );
    expect(_update(gate, 100), isFalse);
  });

  for (final period in [2.5, 3.5, 5.0, 8.0]) {
    test(
      'preserves alternating counting after standing still, period $period',
      () {
        final gate = VisualStillnessGate();
        final original = UnifiedJumpCounter();
        final filtered = UnifiedJumpCounter();
        for (var i = 0; i < 400; i++) {
          final v = i < 60 ? 0.0 : math.sin((i - 60) / period);
          final left = 1.5 * math.max(0, v), right = 1.5 * math.max(0, -v);
          final body = i < 60 ? 0.0 : .8 * math.sin((i - 60) * 2 / period);
          final sample = _sample(i, left: left, right: right, body: body);
          final blocked = _update(
            gate,
            i,
            left: left,
            right: right,
            body: body,
          );
          original.update(sample);
          filtered.updateWithVisualStillness(sample, visuallyStill: blocked);
        }
        expect(original.state.totalJumps, greaterThan(0));
        expect(filtered.state.totalJumps, original.state.totalJumps);
      },
    );
  }

  for (final period in [2.5, 3.5, 5.0, 8.0]) {
    test(
      'preserves alternating counting with handheld movement, period $period',
      () {
        final gate = VisualStillnessGate();
        final original = UnifiedJumpCounter();
        final filtered = UnifiedJumpCounter();
        for (var i = 0; i < 500; i++) {
          final bg = (2 * math.sin(i / 21)).round();
          final v = i < 60 ? 0.0 : math.sin((i - 60) / period);
          final left = 2.0 * math.max(0, v), right = 2.0 * math.max(0, -v);
          final body = i < 60 ? 0.0 : .8 * math.sin((i - 60) * 2 / period);
          final sample = _sample(
            i,
            left: left,
            right: right,
            body: body,
            bg: bg,
          );
          final blocked = _update(
            gate,
            i,
            left: left,
            right: right,
            body: body,
            bg: bg,
          );
          original.update(sample);
          filtered.updateWithVisualStillness(sample, visuallyStill: blocked);
        }
        expect(filtered.state.totalJumps, original.state.totalJumps);
      },
    );
  }

  test('preserves synchronized jumps after standing still', () {
    final gate = VisualStillnessGate();
    final original = UnifiedJumpCounter();
    final filtered = UnifiedJumpCounter();
    for (var i = 0; i < 400; i++) {
      final body = i < 60 ? 0.0 : 1.5 * math.sin((i - 60) / 3.5);
      final sample = _sample(i, body: body);
      final blocked = _update(gate, i, body: body);
      original.update(sample);
      filtered.updateWithVisualStillness(sample, visuallyStill: blocked);
    }
    expect(original.state.totalJumps, greaterThan(0));
    expect(filtered.state.totalJumps, original.state.totalJumps);
  });
}
