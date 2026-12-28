import 'package:flutter_test/flutter_test.dart';
import 'package:jumping_rhythm/jump_event_arbiter.dart';

JumpEvent event(JumpEventKind kind, int start, int end) => JumpEvent(
  kind: kind,
  start: Duration(milliseconds: start),
  end: Duration(milliseconds: end),
);

void main() {
  test('body and both feet landing together count once from device trace', () {
    final a = JumpEventArbiter();
    expect(a.submit(event(JumpEventKind.body, 61857, 62022)).accepted, isTrue);
    expect(
      a.submit(event(JumpEventKind.left, 61922, 62056)).reason,
      'merged_with_body',
    );
    expect(
      a.submit(event(JumpEventKind.right, 61094, 62056)).reason,
      'simultaneous_feet',
    );
    expect(a.submit(event(JumpEventKind.right, 62100, 62300)).accepted, isTrue);
  });
  test('allows the next foot cycle to begin on a matched landing frame', () {
    final a = JumpEventArbiter();
    expect(a.submit(event(JumpEventKind.body, 18217, 18351)).accepted, isTrue);
    expect(
      a.submit(event(JumpEventKind.left, 18247, 18450)).reason,
      'merged_with_body',
    );
    expect(
      a.submit(event(JumpEventKind.left, 18247, 18450)).reason,
      'duplicate_same_source',
    );
    expect(a.submit(event(JumpEventKind.left, 18450, 18751)).accepted, isTrue);
  });
  test('same-foot cycles sharing an endpoint are distinct', () {
    final a = JumpEventArbiter();
    expect(a.submit(event(JumpEventKind.left, 0, 100)).accepted, isTrue);
    expect(a.submit(event(JumpEventKind.left, 0, 100)).accepted, isFalse);
    expect(a.submit(event(JumpEventKind.left, 100, 200)).accepted, isTrue);
  });
  test('counts distinct left and right events 200ms apart', () {
    final a = JumpEventArbiter();
    expect(a.submit(event(JumpEventKind.left, 0, 100)).accepted, isTrue);
    expect(a.submit(event(JumpEventKind.right, 150, 300)).accepted, isTrue);
  });
  test('merges both feet and body for one simultaneous hop', () {
    final a = JumpEventArbiter();
    expect(a.submit(event(JumpEventKind.left, 0, 100)).accepted, isTrue);
    expect(
      a.submit(event(JumpEventKind.right, 0, 120)).reason,
      'simultaneous_feet',
    );
    expect(
      a.submit(event(JumpEventKind.body, 0, 140)).reason,
      'merged_with_foot',
    );
  });
  test('body first matches only one foot, next independent foot counts', () {
    final a = JumpEventArbiter();
    expect(a.submit(event(JumpEventKind.body, 0, 100)).accepted, isTrue);
    expect(
      a.submit(event(JumpEventKind.left, 0, 130)).reason,
      'merged_with_body',
    );
    expect(a.submit(event(JumpEventKind.right, 170, 310)).accepted, isTrue);
  });
  test('counts a distinct opposite foot without a fixed minimum interval', () {
    final a = JumpEventArbiter();
    expect(a.submit(event(JumpEventKind.body, 0, 100)).accepted, isTrue);
    expect(
      a.submit(event(JumpEventKind.left, 0, 190)).reason,
      'merged_with_body',
    );
    expect(a.submit(event(JumpEventKind.right, 200, 260)).accepted, isTrue);
  });
  test(
    'merges a delayed same-foot detector with an older overlapping cycle',
    () {
      final a = JumpEventArbiter();
      expect(a.submit(event(JumpEventKind.left, 0, 100)).accepted, isTrue);
      expect(a.submit(event(JumpEventKind.right, 150, 300)).accepted, isTrue);
      expect(
        a.submit(event(JumpEventKind.left, 20, 500)).reason,
        'duplicate_same_source',
      );
    },
  );
  test(
    'rejects overlapping same foot but accepts a separate opposite foot',
    () {
      final a = JumpEventArbiter();
      expect(a.submit(event(JumpEventKind.left, 0, 100)).accepted, isTrue);
      expect(a.submit(event(JumpEventKind.left, 0, 130)).accepted, isFalse);
      expect(a.submit(event(JumpEventKind.right, 150, 240)).accepted, isTrue);
    },
  );
  test('counts separate body cycles from the device log', () {
    final a = JumpEventArbiter();
    expect(a.submit(event(JumpEventKind.body, 5698, 5794)).accepted, isTrue);
    expect(a.submit(event(JumpEventKind.body, 5929, 6027)).accepted, isTrue);
    expect(a.submit(event(JumpEventKind.body, 6162, 6267)).accepted, isTrue);
    expect(a.submit(event(JumpEventKind.body, 6397, 6498)).accepted, isTrue);
  });
  test('counts distinct foot after body without an assigned foot', () {
    final a = JumpEventArbiter();
    expect(a.submit(event(JumpEventKind.body, 3599, 3663)).accepted, isTrue);
    expect(a.submit(event(JumpEventKind.right, 3631, 3863)).accepted, isTrue);
  });
  test('does not count matched foot again from a slower detector', () {
    final a = JumpEventArbiter();
    expect(a.submit(event(JumpEventKind.body, 0, 100)).accepted, isTrue);
    expect(
      a.submit(event(JumpEventKind.left, 0, 130)).reason,
      'merged_with_body',
    );
    expect(
      a.submit(event(JumpEventKind.left, 10, 240)).reason,
      'duplicate_same_source',
    );
  });
}
