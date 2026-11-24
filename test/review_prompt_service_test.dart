import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:jumping_rhythm/review_prompt_service.dart';

class _FakeReviewClient implements ReviewClient {
  _FakeReviewClient({this.available = true});

  bool available;
  int requests = 0;

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<void> requestReview() async => requests += 1;
}

void main() {
  test(
    'requests once after the first valid count and waits eight hours',
    () async {
      SharedPreferences.setMockInitialValues({});
      final client = _FakeReviewClient();
      var now = DateTime(2026, 8, 25, 8);
      final service = ReviewPromptService(
        client: client,
        now: () => now,
        supportsSystemReview: () => true,
      );

      expect(await service.markCountedAndMaybeRequest(0), isFalse);
      expect(client.requests, 0);

      expect(await service.markCountedAndMaybeRequest(1), isTrue);
      expect(client.requests, 1);

      now = now.add(const Duration(hours: 7, minutes: 59));
      expect(await service.maybeRequestIfDue(), isFalse);
      expect(client.requests, 1);

      now = now.add(const Duration(minutes: 1));
      // Passing the interval alone never triggers a prompt.
      expect(await service.maybeRequestIfDue(), isFalse);
      expect(client.requests, 1);

      // The next completed recording is the only eligible trigger.
      expect(await service.markCountedAndMaybeRequest(1), isTrue);
      expect(client.requests, 2);
    },
  );

  test(
    'does not start the cooldown when system review is unavailable',
    () async {
      SharedPreferences.setMockInitialValues({});
      final client = _FakeReviewClient(available: false);
      final service = ReviewPromptService(
        client: client,
        supportsSystemReview: () => true,
      );

      expect(await service.markCountedAndMaybeRequest(10), isFalse);
      client.available = true;
      expect(await service.maybeRequestIfDue(), isTrue);
      expect(client.requests, 1);
    },
  );
}
