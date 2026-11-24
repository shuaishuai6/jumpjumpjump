# Training Mode Selection And Auto-Complete Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Make the home training mode selector visibly selected, allow target adjustment, pass the selected plan into iOS recording, and automatically open the settlement page when timed or count-based targets are reached.

**Architecture:** Add a small immutable `JumpSessionPlan` model in `lib/main.dart`. `HomePage` owns the selected mode and target values through `_CompetitiveStartPanel`, emits the plan through `ValueChanged<JumpSessionPlan>`, and `RecordingPage` receives it. The recording page checks completion only after the existing full-body countdown enables counting, with a single completion guard shared by automatic completion and long-press completion.

**Tech Stack:** Flutter, Dart, `ValueNotifier`, existing camera/pose recording session, Flutter widget tests.

---

### Task 1: Add plan types and make home actions carry a plan

**Files:**
- Modify: `lib/main.dart`
- Test: `test/widget_test.dart`

- [x] **Step 1: Write failing home interaction tests**

Add widget coverage that taps `定数`, verifies its selected visual treatment and `100 次` target display, changes the target with `+`, and verifies that starting opens a `RecordingPage` carrying a count plan.

- [x] **Step 2: Run the focused widget tests and verify they fail**

Run: `flutter test test/widget_test.dart`

Expected: failures because the mode tab has no state, the adjust buttons are disabled, and `RecordingPage` has no plan.

- [x] **Step 3: Implement the plan model and stateful home panel**

Add `JumpTrainingMode` and `JumpSessionPlan`, change home callbacks to `ValueChanged<JumpSessionPlan>`, use a stateful `_CompetitiveStartPanel`, and make selected tabs use pale orange fill, orange label/icon, a visible border, and a 4px bottom indicator.

- [x] **Step 4: Run the widget tests and verify they pass**

Run: `flutter test test/widget_test.dart`

Expected: focused home tests pass with existing tests.

### Task 2: Add target completion behavior to recording

**Files:**
- Modify: `lib/main.dart`
- Test: `test/widget_test.dart`

- [x] **Step 1: Write failing timed and count completion tests**

Construct `RecordingPage` with a fake session and a timed plan, then update the fake state after counting is enabled to the target duration and assert that the session stops and `结算` appears. Add the equivalent assertion for a target-count plan. Add a free-mode assertion that elapsed time alone does not stop recording.

- [x] **Step 2: Run the focused tests and verify the expected failures**

Run: `flutter test test/widget_test.dart`

Expected: failures because the recording page does not accept a plan or monitor completion.

- [x] **Step 3: Implement guarded completion**

Pass plans from `_JumpingRhythmAppState` into `RecordingPage`. Add `_isCompletingSession`, check plan completion only when `countingEnabled` has become true, call the existing stop-and-summary path, and ignore repeated completion requests while stopping or navigating.

- [x] **Step 4: Run all tests and static analysis**

Run:
```bash
dart format lib/main.dart test/widget_test.dart
flutter test
flutter analyze
```

Expected: all tests pass and analysis reports no issues.
