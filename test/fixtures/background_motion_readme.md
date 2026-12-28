# Background motion replay fixtures

These are diagnostic fixtures, not manually labelled jump ground truth. The
video inputs are screen recordings of the app, not the original camera
buffers, and include the preview and drawn pose overlay. The pose rows were
previously extracted from the corresponding diagnostic logs.

* `handheld_shake_20261220.csv`: pose samples extracted from the log supplied
  with `0a4f3b099c6bd769ba9b495afcfa4322.mp4`.
* `handheld_shake_background_20261220.csv`: background estimates from that
  screen recording, sampled at 30 fps after cropping its preview. The approximate
  29,800 ms timestamp offset maximized short-term correlation with hip motion;
  it is not a hardware capture-clock synchronization.
* `bilateral_background_20261220.csv`: screen recording
  `0faee6f077967841f76c20e830d5235b.mp4`, at 30 fps. Compared with the
  existing `bilateral_recording_20261220.csv` pose fixture using an approximate
  24,000 ms offset.
* `alternating_background_20261220.csv`: screen recording
  `43511e53936f5746e5b6b5d5095c442a.mp4`, at 30 fps. Compared with the
  existing `jump_recording_20261220.csv` pose fixture using an approximate
  1,000 ms offset.

Background rows are `frame_index,estimated_normalized_y,match_available`.
The pose and background series are separately sampled, and the rendered
preview can have a different crop, scale, and delay from the original camera
frame. Passing these tests does not establish on-device performance or rule
out false detections on other backgrounds or movement patterns.

`frozen_airborne_20261221.csv` contains timestamp, left foot, right foot, hip,
body span, body center X, and body width from the `BackgroundShadowFrames`
log supplied with `89feec463c4356584aeef8b57b5f725a.mp4`. The accompanying
screen recording began after the app recording; an offset around 16,400 ms
is only an estimate. The pose samples in this fixture retain the exact logged
values but do not include camera pixels.

`tool/replay_visual_stillness.dart` can replay the three screen recordings and
their pose fixtures using ffmpeg. It crops a 592x1280 screen recording to its
preview; therefore it is a diagnostic approximation, not a replacement for
an iOS camera-frame replay or manual counting.

`bilateral_latest_prefix_20261221.csv` is the generation-1 prefix of the
log supplied with `1e34cc3e5bda74927326993d7926188a.mp4`: timestamp, left
foot, right foot, hip, span, center X, width, visual-block signal, and displayed
count. The provided log ends at 1.489 seconds after recording began, before
the screen recording's first displayed frame. Its replay checks that prefix
only; it cannot validate the reported missed jumps around 30 seconds.
