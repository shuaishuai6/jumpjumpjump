import 'dart:typed_data';

import 'background_motion_classifier.dart';
import 'background_motion_tracker.dart';
import 'jump_counter.dart';
import 'unified_jump_counter.dart';

/// Shared scene measurement with an optional diagnostic counter.
class BackgroundMotionShadow {
  BackgroundMotionShadow({
    BackgroundMotionTracker? tracker,
    BackgroundMotionClassifier? classifier,
    UnifiedJumpCounter? counter,
  }) : tracker = tracker ?? BackgroundMotionTracker(),
       classifier = classifier ?? BackgroundMotionClassifier(),
       counter = counter ?? UnifiedJumpCounter();

  final BackgroundMotionTracker tracker;
  final BackgroundMotionClassifier classifier;
  final UnifiedJumpCounter counter;

  void reset() {
    tracker.reset();
    classifier.reset();
    counter.reset();
  }

  void resetTracking() {
    tracker.reset();
    classifier.reset();
    counter.discardBackgroundMotion();
  }

  void setCountingEnabled(bool enabled) => counter.setCountingEnabled(enabled);

  void setExternalCameraMotion({
    required bool guarded,
    required bool shouldWarn,
  }) =>
      counter.setExternalCameraMotion(guarded: guarded, shouldWarn: shouldWarn);

  void invalidatePose() => counter.invalidatePose();

  BackgroundShadowFrame observe({
    bool runShadow = true,
    required JumpPoseSample sample,
    required Uint8List bgra,
    required int width,
    required int height,
    required int bytesPerRow,
  }) {
    final offset = tracker.update(
      bgra: bgra,
      width: width,
      height: height,
      bytesPerRow: bytesPerRow,
      timestamp: sample.timestamp,
      bodyCenterX: sample.bodyCenterX,
      bodyWidth: sample.bodyWidth,
    );
    if (tracker.trackingDiscontinuity) classifier.reset();
    final matched = tracker.diagnostic.startsWith('matched');
    final blocked = classifier.update(
      timestamp: sample.timestamp,
      backgroundY: offset,
      backgroundMatched: matched,
      hipY: sample.hipY ?? sample.centerY,
      leftFootY: sample.leftFootY,
      rightFootY: sample.rightFootY,
    );
    if (runShadow) {
      if (blocked) {
        counter.discardBackgroundMotion();
      } else {
        counter.update(sample);
      }
    }
    return BackgroundShadowFrame(
      backgroundOffset: offset,
      backgroundMatched: matched,
      trackingDiscontinuity: tracker.trackingDiscontinuity,
      wouldBlock: blocked,
      trackerDiagnostic: tracker.diagnostic,
      classifierDiagnostic: classifier.diagnostic,
    );
  }
}

class BackgroundShadowFrame {
  const BackgroundShadowFrame({
    required this.backgroundOffset,
    required this.backgroundMatched,
    required this.trackingDiscontinuity,
    required this.wouldBlock,
    required this.trackerDiagnostic,
    required this.classifierDiagnostic,
  });

  final double backgroundOffset;
  final bool backgroundMatched;
  final bool trackingDiscontinuity;
  final bool wouldBlock;
  final String trackerDiagnostic;
  final String classifierDiagnostic;
}
