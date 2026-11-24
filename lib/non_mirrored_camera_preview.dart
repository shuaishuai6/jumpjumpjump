import 'package:camera/camera.dart';
import 'package:flutter/material.dart';

/// Shows the camera preview with the requested physical left/right direction.
///
/// The current iOS front-camera texture is still delivered in the mirrored
/// direction on some devices, so flip only the front-camera preview on the X
/// axis. The rear camera keeps the platform's original rendering unchanged.
Widget buildNonMirroredCameraPreview(CameraController controller) {
  final preview = CameraPreview(controller);
  if (controller.description.lensDirection != CameraLensDirection.front) {
    return preview;
  }

  return Transform(
    alignment: Alignment.center,
    transform: Matrix4.diagonal3Values(-1, 1, 1),
    child: preview,
  );
}
