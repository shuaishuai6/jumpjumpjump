import 'dart:io';

import 'package:in_app_review/in_app_review.dart';
import 'package:shared_preferences/shared_preferences.dart';

abstract class ReviewClient {
  Future<bool> isAvailable();

  Future<void> requestReview();
}

class SystemReviewClient implements ReviewClient {
  SystemReviewClient({InAppReview? review})
    : _review = review ?? InAppReview.instance;

  final InAppReview _review;

  @override
  Future<bool> isAvailable() => _review.isAvailable();

  @override
  Future<void> requestReview() => _review.requestReview();
}

class ReviewPromptService {
  ReviewPromptService({
    ReviewClient? client,
    DateTime Function()? now,
    bool Function()? supportsSystemReview,
  }) : _client = client ?? SystemReviewClient(),
       _now = now ?? DateTime.now,
       _supportsSystemReview = supportsSystemReview ?? (() => Platform.isIOS);

  static final ReviewPromptService instance = ReviewPromptService();

  static const Duration requestInterval = Duration(hours: 8);
  static const _hasCountedKey = 'review_prompt_has_counted';
  static const _lastRequestedAtKey = 'review_prompt_last_requested_at';

  final ReviewClient _client;
  final DateTime Function() _now;
  final bool Function() _supportsSystemReview;
  bool _requestInProgress = false;
  bool _recordingEndedSinceLastCheck = false;

  Future<bool> markCountedAndMaybeRequest(int jumpCount) async {
    if (jumpCount <= 0) return false;
    final preferences = await SharedPreferences.getInstance();
    await preferences.setBool(_hasCountedKey, true);
    _recordingEndedSinceLastCheck = true;
    return maybeRequestIfDue();
  }

  /// Returns true when a request was handed to iOS. StoreKit intentionally
  /// does not report whether the system displayed the prompt or a rating was
  /// submitted, so the local timestamp only controls how often we ask.
  Future<bool> maybeRequestIfDue() async {
    if (_requestInProgress ||
        !_supportsSystemReview() ||
        !_recordingEndedSinceLastCheck) {
      return false;
    }

    final preferences = await SharedPreferences.getInstance();
    if (!(preferences.getBool(_hasCountedKey) ?? false)) return false;

    final now = _now();
    final lastRequestedMilliseconds = preferences.getInt(_lastRequestedAtKey);
    if (lastRequestedMilliseconds != null) {
      final lastRequested = DateTime.fromMillisecondsSinceEpoch(
        lastRequestedMilliseconds,
      );
      final elapsed = now.difference(lastRequested);
      if (elapsed.isNegative || elapsed < requestInterval) return false;
    }

    _requestInProgress = true;
    try {
      if (!await _client.isAvailable()) return false;
      await _client.requestReview();
      await preferences.setInt(_lastRequestedAtKey, now.millisecondsSinceEpoch);
      _recordingEndedSinceLastCheck = false;
      return true;
    } on Object {
      return false;
    } finally {
      _requestInProgress = false;
    }
  }
}
