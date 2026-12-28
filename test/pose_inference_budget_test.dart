import 'package:flutter_test/flutter_test.dart';
import 'package:jumping_rhythm/pose_inference_budget.dart';

void main() {
  void feed(PoseInferenceBudget budget, int from, int to, int latency) {
    for (var t = from; t <= to; t += 100) {
      budget.observe(
        Duration(milliseconds: t),
        Duration(milliseconds: latency),
      );
    }
  }

  test('camera gaps and isolated overload retain accurate model', () {
    final budget = PoseInferenceBudget();
    feed(budget, 0, 1000, 95);
    feed(budget, 1100, 4000, 35);
    feed(budget, 4100, 5000, 95);
    feed(budget, 7000, 8000, 95);
    expect(budget.useBase, false);
  });

  test(
    'sustained overload switches once and detector failure locks fallback',
    () {
      final budget = PoseInferenceBudget();
      feed(budget, 0, 1900, 95);
      expect(budget.useBase, false);
      feed(budget, 2000, 2000, 95);
      expect(budget.useBase, true);
      feed(budget, 2100, 6000, 35);
      expect(budget.useBase, true);
      budget.rejectBase();
      feed(budget, 6100, 10000, 95);
      expect(budget.useBase, false);
    },
  );
}
