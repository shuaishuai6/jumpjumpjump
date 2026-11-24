# Ground Contact Jump Detection Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Count jumps from a calibrated two-foot airborne-and-landing cycle while preserving normal and single-rope-jump detection.

**Architecture:** The iOS pose sampler will expose a normalized foot-contact height derived from ankle, heel, and foot-index landmarks. `JumpCounter` will calibrate per-session ground baselines during the initial stable frames, then count only after both feet are clearly above baseline and later return near baseline. Existing body visibility and confidence gates remain unchanged.

**Tech Stack:** Flutter/Dart, `camera`, `google_mlkit_pose_detection` iOS pose landmarks, Flutter unit and widget tests.

---

### Task 1: Add failing counter tests

**Files:**
- Modify: `test/jump_counter_test.dart`

- [ ] Add tests for calibrated standing, complete two-foot airborne cycles, single-rope-jump vertical motion with both feet airborne, and walking where one foot remains at the baseline.
- [ ] Run `flutter test test/jump_counter_test.dart` and verify the new ground-cycle expectations fail against the current center-Y detector.

### Task 2: Implement the ground-contact state machine

**Files:**
- Modify: `lib/jump_counter.dart`

- [ ] Add a `JumpPoseSample` foot-contact height and validity fields.
- [ ] Calibrate a robust baseline from the first stable valid samples.
- [ ] Track `grounded`, `airborne`, and `landing` states with hysteresis and minimum airborne duration.
- [ ] Accept one count only on a valid landing, while retaining the existing streak, BPM, pause, confidence, and body-span behavior.
- [ ] Run the focused counter tests until green.

### Task 3: Feed iOS foot landmarks

**Files:**
- Modify: `lib/main.dart`

- [ ] Include left/right ankle, heel, and foot-index landmarks in the pose sample.
- [ ] Compute each foot's lowest reliable point and normalize the pair against body span.
- [ ] Pass the normalized contact height into `JumpPoseSample`.
- [ ] Keep the implementation iOS-only and do not change Android behavior.

### Task 4: Verify the complete iOS app

**Files:**
- Test: `test/jump_counter_test.dart`
- Test: `test/widget_test.dart`

- [ ] Run `dart format`.
- [ ] Run `flutter test`.
- [ ] Run `flutter analyze`.
- [ ] Run `flutter build ios --simulator --debug --no-codesign`.

