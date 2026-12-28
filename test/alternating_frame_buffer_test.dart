import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:jumping_rhythm/alternating_frame_buffer.dart';
import 'package:jumping_rhythm/jump_counter.dart';
import 'package:jumping_rhythm/unified_jump_counter.dart';

void main() {
  final buffer = AlternatingFrameBuffer<int>();
  Duration ms(int t) => Duration(milliseconds: t);
  void feed(int t, int side) {
    final pixels = Uint8List(80 * 240 * 4);
    for (var y = 140; y < 175; y++) {
      for (var x = 34 + side * 6; x < 40 + side * 6; x++) {
        pixels[(y * 80 + x) * 4 + 1] = 150;
      }
    }
    buffer.observe(t, ms(t), pixels, 80, 240, 320, .5, .67, .4);
  }

  test('only distinct real frames before the latest are retained', () {
    feed(33, 0);
    feed(135, 1);
    feed(245, 0);
    feed(355, 1);
    expect(buffer.take(ms(451)), [135, 245, 355]);
    feed(33, 0);
    feed(135, 1);
    feed(245, 1);
    expect(buffer.take(ms(291)), [135]);
    expect(buffer.take(ms(451)), isEmpty);
    feed(33, 0);
    feed(135, 0);
    expect(buffer.take(ms(291)), isEmpty);
    feed(33, 0);
    feed(135, 1);
    buffer.reset();
    expect(buffer.take(ms(291)), isEmpty);
  });

  test('stopping after alternating steps cannot reuse the old floor', () {
    final c = UnifiedJumpCounter();
    final events = <int>[];
    for (final line in File(
      'test/fixtures/alternating_stop_20261225.csv',
    ).readAsLinesSync()) {
      final p = line.split(',').map(double.parse).toList();
      if (p[6] == 1) {
        c.discardBackgroundMotion();
        continue;
      }
      final n = c.state.totalJumps;
      c.updateWithVisualStillness(
        JumpPoseSample(
          timestamp: Duration(microseconds: p[0].toInt()),
          hipY: p[1],
          centerY: p[1],
          leftFootY: p[2],
          rightFootY: p[3],
          bodySpan: p[4],
          bodyCenterX: p[5],
          confidence: .95,
          visibleLandmarkCount: 12,
        ),
        visuallyStill: p[7] == 1,
      );
      if (c.state.totalJumps != n) events.add(p[0].toInt());
    }
    expect(events, isNotEmpty);
    expect(events.last, 74026382);
  });
}
