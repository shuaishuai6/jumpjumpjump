import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:jumping_rhythm/jump_counter.dart';
import 'package:jumping_rhythm/unified_jump_counter.dart';
import 'package:jumping_rhythm/visual_stillness_gate.dart';

/// Approximate regression replay of an app screen recording and pose log.
/// Screen pixels include the UI and overlays and are not raw camera frames.
/// Usage: dart tool/replay_visual_stillness.dart VIDEO POSES OFFSET MODE
/// MODE is `frozen` or `normal`.
Future<void> main(List<String> args) async {
  if (args.length != 4 || !['frozen', 'normal'].contains(args[3])) {
    stderr.writeln(
      'Usage: replay_visual_stillness.dart <video.mp4> <pose.csv> <offset-ms> <frozen|normal>',
    );
    exitCode = 64;
    return;
  }
  final offset = int.parse(args[2]);
  final result = await Process.run(
    'ffmpeg',
    [
      '-v',
      'error',
      '-i',
      args[0],
      '-vf',
      'crop=592:920:0:160,scale=96:144,fps=30',
      '-pix_fmt',
      'bgra',
      '-f',
      'rawvideo',
      'pipe:1',
    ],
    stdoutEncoding: null,
    stderrEncoding: utf8,
  );
  if (result.exitCode != 0) {
    stderr.write(result.stderr);
    exitCode = result.exitCode;
    return;
  }
  final images = result.stdout as Uint8List;
  const frameBytes = 96 * 144 * 4;
  final gate = VisualStillnessGate();
  final baseline = UnifiedJumpCounter();
  final previous = UnifiedJumpCounter();
  final candidate = UnifiedJumpCounter();
  var lastFrame = -1, used = 0, blocked = 0, suppressed = 0;
  for (final line in File(args[1]).readAsLinesSync()) {
    if (line.isEmpty) continue;
    final p = line.split(',').map(double.parse).toList();
    final timestamp = p[0].toInt();
    final index = ((timestamp - offset) * 30 / 1000).round();
    if (index < 0 ||
        index >= images.length ~/ frameBytes ||
        index <= lastFrame) {
      continue;
    }
    lastFrame = index;
    final frozen = args[3] == 'frozen';
    final sample = JumpPoseSample(
      timestamp: Duration(milliseconds: timestamp),
      centerY: p[3],
      confidence: .95,
      visibleLandmarkCount: 12,
      leftFootY: p[1],
      rightFootY: p[2],
      hipY: p[3],
      bodySpan: frozen ? p[4] : p[6],
      bodyCenterX: frozen ? p[5] : p[7],
      bodyWidth: frozen ? p[6] : .16,
    );
    final isStill = gate.update(
      bgra: Uint8List.sublistView(
        images,
        index * frameBytes,
        (index + 1) * frameBytes,
      ),
      width: 96,
      height: 144,
      bytesPerRow: 96 * 4,
      sample: sample,
    );
    used++;
    baseline.update(sample);
    if (isStill) {
      blocked++;
      previous.observeVisualStillness(sample);
    } else {
      previous.update(sample);
    }
    candidate.updateWithVisualStillness(sample, visuallyStill: isStill);
    if (candidate.visualStillnessDecision == 'suppressing') suppressed++;
  }
  stdout.writeln(
    'offset=$offset frames=$used still=$blocked suppressed=$suppressed '
    'raw=${baseline.state.totalJumps} previous=${previous.state.totalJumps} '
    'candidate=${candidate.state.totalJumps}',
  );
  stdout.writeln(
    'Approximate screen/log alignment; counts are not manual ground truth.',
  );
}
