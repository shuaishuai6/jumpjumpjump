/// A short, bounded bridge between a verified foot rhythm and body cycles.
bool hasAlternatingRhythmEvidence({
  required Duration now,
  required Duration? lastFoot,
  required Duration? lastCount,
  required int transitions,
  required int referenceCounts,
  required double? lowerBodyOffset,
  required bool guarded,
}) {
  if (guarded || transitions < 1 || lastFoot == null || now < lastFoot) {
    return false;
  }
  if (now - lastFoot <= const Duration(milliseconds: 650)) return true;
  return now - lastFoot <= const Duration(seconds: 2) &&
      lastCount != null &&
      now >= lastCount &&
      now - lastCount <= const Duration(milliseconds: 350) &&
      referenceCounts >= 2 &&
      lowerBodyOffset != null &&
      lowerBodyOffset.abs() < 0.20;
}
