import 'package:flutter_test/flutter_test.dart';
import 'package:jumping_rhythm/alternating_rhythm_guard.dart';

void main() {
  test('bridges the observed gap after alternating and body counts', () {
    bool evidence({
      int now = 10878,
      int transitions = 16,
      int references = 3,
      double? offset = 0.0982,
      bool guarded = false,
      int lastCount = 10809,
    }) => hasAlternatingRhythmEvidence(
      now: Duration(milliseconds: now),
      lastFoot: const Duration(milliseconds: 10107),
      lastCount: Duration(milliseconds: lastCount),
      transitions: transitions,
      referenceCounts: references,
      lowerBodyOffset: offset,
      guarded: guarded,
    );
    expect(evidence(), isTrue);
    expect(evidence(transitions: 0), isFalse);
    expect(evidence(references: 1), isFalse);
    expect(evidence(offset: 0.4), isFalse);
    expect(evidence(guarded: true), isFalse);
    expect(evidence(lastCount: 10341), isFalse);
    expect(evidence(now: 12108, lastCount: 12070), isFalse);
  });
}
