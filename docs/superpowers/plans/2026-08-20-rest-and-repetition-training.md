# 跳绳休息与循环训练 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 在现有四种跳绳模式中加入组间休息和循环次数，并让录制流程按组训练、休息、自动结算。

**Architecture:** 继续以 `JumpSessionPlan` 作为开始页到录制页的配置契约；开始页通过底部 Cupertino 选择器编辑休息与循环，录制页用明确的训练阶段和组计时器驱动流程。现有 `RecordingSession` 只负责相机、姿态和计数开关，组间逻辑留在页面层，避免改动核心计数算法。

**Tech Stack:** Flutter/Dart, Material widgets, `CupertinoPicker`, `ValueNotifier`, `Timer`, Flutter widget tests.

---

### Task 1: Extend the session plan contract

**Files:**
- Modify: `/Users/ydy/Documents/project/jumping_rhythm/lib/main.dart:299-320`
- Test: `/Users/ydy/Documents/project/jumping_rhythm/test/widget_test.dart`

- [ ] **Step 1: Write failing plan tests**

Add tests for `restDuration`, `repeatCount`, default values, and a per-group completion helper. The test must verify that a timed plan with two groups is incomplete after one group and complete only after the second group.

- [ ] **Step 2: Run the focused tests and confirm the expected API failure**

Run `flutter test test/widget_test.dart` and confirm compilation fails because the new plan fields/helper do not exist.

- [ ] **Step 3: Add plan fields and validation helpers**

Add `restDuration` and `repeatCount` to `JumpSessionPlan`, default them to zero and one, clamp invalid values in the constructor, and expose a helper that evaluates one group without changing the existing public `isComplete` behavior for one-group plans.

- [ ] **Step 4: Run the focused tests**

Run `flutter test test/widget_test.dart` and confirm all plan tests pass.

### Task 2: Add the start-page rest/repetition editor

**Files:**
- Modify: `/Users/ydy/Documents/project/jumping_rhythm/lib/main.dart` in `_CompetitiveStartPanelState`
- Test: `/Users/ydy/Documents/project/jumping_rhythm/test/widget_test.dart`

- [ ] **Step 1: Write failing widget tests**

Test that the start page shows the `休息 / 循环` entry for timed/count/pace, opens a bottom sheet, and submits selected values into the `JumpSessionPlan`. Test that cancel leaves the plan at zero seconds and one group.

- [ ] **Step 2: Run the focused tests and confirm failure**

Run `flutter test test/widget_test.dart` and confirm the new finder cannot find the entry.

- [ ] **Step 3: Implement the editor**

Add a compact `TextButton` below the target hint. Open a `showModalBottomSheet` containing two `CupertinoPicker`s with fixed options `[0, 10, 20, 30, 45, 60]` and `[1, 2, 3, 4, 5, 10]`. Keep temporary picker indexes local to the sheet; only update panel state after tapping `确定`. Include stable keys for the entry, sheet, rest picker, repeat picker, cancel, and confirm controls.

- [ ] **Step 4: Include the values in `_plan` and run focused tests**

Store the selected values in the panel state, include them in every non-free plan, and confirm the new widget tests pass without changing existing mode-layout tests.

### Task 3: Add group-based recording orchestration

**Files:**
- Modify: `/Users/ydy/Documents/project/jumping_rhythm/lib/main.dart` in `_RecordingPageState`
- Test: `/Users/ydy/Documents/project/jumping_rhythm/test/widget_test.dart`

- [ ] **Step 1: Write failing state-transition tests**

Use the existing fake recording session to verify that a multi-group timed plan disables counting during rest, advances the group after the rest duration, re-enables counting, and opens the summary only once after the final group.

- [ ] **Step 2: Run the focused tests and confirm failure**

Run `flutter test test/widget_test.dart` and confirm the current page ends after the first target and has no rest transition.

- [ ] **Step 3: Implement explicit recording phase state**

Add a private phase enum, current group index, current group starting jump count, current group starting elapsed time, and a rest timer. Reset these values when the body-detection countdown ends. Evaluate completion against the current group target. On a completed non-final group, call `setCountingEnabled(false)`, start the rest timer, and then set the new group baseline before re-enabling counting. On the final group, reuse `_stopAndOpenSummary` with a guard so navigation can happen once.

- [ ] **Step 4: Cancel timers and preserve camera state**

Cancel the rest timer in `dispose`, exit confirmation, and final completion. Do not initialize or switch the camera during group transitions.

- [ ] **Step 5: Run focused transition tests**

Run `flutter test test/widget_test.dart` and confirm the transition tests pass.

### Task 4: Add group/rest status to the recording UI and summary

**Files:**
- Modify: `/Users/ydy/Documents/project/jumping_rhythm/lib/main.dart` in the recording overlay and `RecordingSummaryPage`
- Test: `/Users/ydy/Documents/project/jumping_rhythm/test/widget_test.dart`

- [ ] **Step 1: Write failing UI tests**

Verify that a multi-group plan renders `第 1 / 3 组` during training and `休息中` with remaining seconds during rest. Verify the summary can render the completed group count without breaking the existing metrics.

- [ ] **Step 2: Implement the compact overlays**

Add a small status badge near the existing recording badge and a centered rest overlay. Reuse existing colors, typography, and preview layout. Do not add a new panel that changes the camera framing.

- [ ] **Step 3: Extend summary data**

Add optional plan/group fields to `RecordingSessionState` or pass a compact summary model to `RecordingSummaryPage`; keep the old constructor usable by existing tests. Render total groups and completed groups, while preserving total count, duration, and speed metrics.

- [ ] **Step 4: Run widget tests**

Run `flutter test test/widget_test.dart` and confirm all existing and new UI tests pass.

### Task 5: Format, analyze, and run the complete suite

**Files:**
- Modify: `/Users/ydy/Documents/project/jumping_rhythm/lib/main.dart` and `/Users/ydy/Documents/project/jumping_rhythm/test/widget_test.dart` only if formatting or final fixes are needed.

- [ ] **Step 1: Format**

Run `dart format lib/main.dart test/widget_test.dart`.

- [ ] **Step 2: Run all tests**

Run `flutter test` and confirm the full suite passes.

- [ ] **Step 3: Run static analysis**

Run `flutter analyze` and confirm there are no errors or warnings introduced by this feature.

- [ ] **Step 4: Review the diff**

Run `git diff -- lib/main.dart test/widget_test.dart docs/superpowers` if Git metadata becomes available; otherwise inspect the changed files directly and confirm no Android-specific behavior or unrelated UI changes were added.
