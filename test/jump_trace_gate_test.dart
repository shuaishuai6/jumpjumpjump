import 'package:flutter_test/flutter_test.dart';
import 'package:jumping_rhythm/jump_trace_gate.dart';

void main() {
  test('samples ordinary frames and always records count or guard changes', () {
    final gate = JumpTraceGate();
    bool emit(int ms, int count, String state) => gate.shouldLog(
      timestamp: Duration(milliseconds: ms),
      count: count,
      eventKey: state,
    );
    expect(emit(0, 0, 'ready'), isTrue);
    expect(emit(33, 0, 'ready'), isFalse);
    expect(emit(100, 1, 'ready'), isTrue);
    expect(emit(130, 1, 'guarded'), isTrue);
    expect(emit(160, 1, 'guarded'), isFalse);
    expect(emit(430, 1, 'guarded'), isTrue);
    expect(gate.suppressed, 2);
  });

  test('reset and restarted frame clock cannot suppress the first frame', () {
    final gate = JumpTraceGate();
    expect(
      gate.shouldLog(
        timestamp: const Duration(seconds: 5),
        count: 3,
        eventKey: 'a',
      ),
      isTrue,
    );
    expect(
      gate.shouldLog(timestamp: Duration.zero, count: 3, eventKey: 'a'),
      isTrue,
    );
    gate.reset();
    expect(
      gate.shouldLog(timestamp: Duration.zero, count: 3, eventKey: 'a'),
      isTrue,
    );
    expect(gate.suppressed, 0);
  });

  test('limits stable 30 fps diagnostics to about ten per three seconds', () {
    final gate = JumpTraceGate();
    var emitted = 0;
    for (var i = 0; i < 90; i++) {
      if (gate.shouldLog(
        timestamp: Duration(milliseconds: i * 33),
        count: 0,
        eventKey: 'same',
      )) {
        emitted++;
      }
    }
    expect(emitted, lessThanOrEqualTo(10));
  });
}
