#if targetEnvironment(simulator)
import CoreGraphics
import CoreImage
import Flutter
import ImageIO
import Vision

@objc
public class GoogleMlKitPoseDetectionPlugin: NSObject, FlutterPlugin {
  private static let landmarkMappings: [(VNHumanBodyPoseObservation.JointName, Int)] = [
    (.nose, 0),
    (.leftEye, 2),
    (.rightEye, 5),
    (.leftEar, 7),
    (.rightEar, 8),
    (.leftShoulder, 11),
    (.rightShoulder, 12),
    (.leftElbow, 13),
    (.rightElbow, 14),
    (.leftWrist, 15),
    (.rightWrist, 16),
    (.leftHip, 23),
    (.rightHip, 24),
    (.leftKnee, 25),
    (.rightKnee, 26),
    (.leftAnkle, 27),
    (.rightAnkle, 28),
  ]

  public static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(
      name: "google_mlkit_pose_detector",
      binaryMessenger: registrar.messenger()
    )
    registrar.addMethodCallDelegate(GoogleMlKitPoseDetectionPlugin(), channel: channel)
  }

  public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "vision#startPoseDetector":
      guard let arguments = call.arguments as? [String: Any],
            let imageData = arguments["imageData"] as? [String: Any],
            let input = makeImage(from: imageData) else {
        result([])
        return
      }

      do {
        let request = VNDetectHumanBodyPoseRequest()
        let handler = VNImageRequestHandler(
          ciImage: input.image,
          orientation: input.orientation,
          options: [:]
        )
        try handler.perform([request])
        let observations = request.results ?? []
        let imageWidth = input.image.extent.width
        let imageHeight = input.image.extent.height
        let poses: [[[String: Any]]] = try observations.map { observation in
          let recognizedPoints = try observation.recognizedPoints(.all)
          return Self.landmarkMappings.compactMap { joint, type in
            guard let point = recognizedPoints[joint], point.confidence > 0 else {
              return nil
            }
            return [
              "type": type,
              "x": Double(point.location.x) * imageWidth,
              "y": (1.0 - Double(point.location.y)) * imageHeight,
              "z": 0.0,
              "likelihood": Double(point.confidence),
            ]
          }
        }
        result(poses)
      } catch {
        result(FlutterError(
          code: "vision_pose_detection_failed",
          message: error.localizedDescription,
          details: nil
        ))
      }

    case "vision#closePoseDetector":
      result(nil)

    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func makeImage(from imageData: [String: Any]) -> (image: CIImage, orientation: CGImagePropertyOrientation)? {
    let type = imageData["type"] as? String ?? ""
    let metadata = imageData["metadata"] as? [String: Any]
    let width = (metadata?["width"] as? NSNumber)?.intValue ?? 0
    let height = (metadata?["height"] as? NSNumber)?.intValue ?? 0
    let bytesPerRow = (metadata?["bytes_per_row"] as? NSNumber)?.intValue ?? width * 4
    let rotation = (metadata?["rotation"] as? NSNumber)?.intValue ?? 0

    let orientation: CGImagePropertyOrientation
    switch rotation {
    case 90: orientation = .right
    case 180: orientation = .down
    case 270: orientation = .left
    default: orientation = .up
    }

    if type == "file", let path = imageData["path"] as? String,
       let image = CIImage(contentsOf: URL(fileURLWithPath: path)) {
      return (image, orientation)
    }

    guard width > 0, height > 0, bytesPerRow >= width * 4 else {
      return nil
    }
    let typedData = (type == "bitmap" ? imageData["bitmapData"] : imageData["bytes"]) as? FlutterStandardTypedData
    guard let typedData = typedData,
          typedData.data.count >= bytesPerRow * height else {
      return nil
    }
    let image = CIImage(
      bitmapData: typedData.data,
      bytesPerRow: bytesPerRow,
      size: CGSize(width: width, height: height),
      format: .BGRA8,
      colorSpace: CGColorSpaceCreateDeviceRGB()
    )
    return (image, orientation)
  }
}
#else
import Foundation
import Flutter
import MLKitVision
import MLKitPoseDetection
import MLKitPoseDetectionCommon
import MLKitPoseDetectionAccurate
import google_mlkit_commons

@objc
public class GoogleMlKitPoseDetectionPlugin: NSObject, FlutterPlugin {
  private var instances: [String: PoseDetector] = [:]

  private static let landmarkTypeToNumber: [PoseLandmarkType: Int] = [
    .nose: 0,
    .leftEyeInner: 1,
    .leftEye: 2,
    .leftEyeOuter: 3,
    .rightEyeInner: 4,
    .rightEye: 5,
    .rightEyeOuter: 6,
    .leftEar: 7,
    .rightEar: 8,
    .mouthLeft: 9,
    .mouthRight: 10,
    .leftShoulder: 11,
    .rightShoulder: 12,
    .leftElbow: 13,
    .rightElbow: 14,
    .leftWrist: 15,
    .rightWrist: 16,
    .leftPinkyFinger: 17,
    .rightPinkyFinger: 18,
    .leftIndexFinger: 19,
    .rightIndexFinger: 20,
    .leftThumb: 21,
    .rightThumb: 22,
    .leftHip: 23,
    .rightHip: 24,
    .leftKnee: 25,
    .rightKnee: 26,
    .leftAnkle: 27,
    .rightAnkle: 28,
    .leftHeel: 29,
    .rightHeel: 30,
    .leftToe: 31,
    .rightToe: 32
  ]

  public static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(
      name: "google_mlkit_pose_detector",
      binaryMessenger: registrar.messenger()
    )
    let instance = GoogleMlKitPoseDetectionPlugin()
    registrar.addMethodCallDelegate(instance, channel: channel)
  }

  public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "vision#startPoseDetector":
      handleDetection(call: call, result: result)
    case "vision#closePoseDetector":
      if let args = call.arguments as? [String: Any], let uid = args["id"] as? String {
        instances.removeValue(forKey: uid)
      }
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func initialize(call: FlutterMethodCall) -> PoseDetector? {
    guard let args = call.arguments as? [String: Any],
          let optionsDict = args["options"] as? [String: Any] else { return nil }
    let mode = optionsDict["mode"] as? String ?? "stream"
    let detectorMode: PoseDetectorMode = mode == "single" ? .singleImage : .stream
    let model = optionsDict["model"] as? String ?? "base"

    if model == "base" {
      let options = PoseDetectorOptions()
      options.detectorMode = detectorMode
      return PoseDetector.poseDetector(options: options)
    } else {
      let options = AccuratePoseDetectorOptions()
      options.detectorMode = detectorMode
      return PoseDetector.poseDetector(options: options)
    }
  }

  private func handleDetection(call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard let args = call.arguments as? [String: Any],
          let imageData = args["imageData"] as? [String: Any],
          let uid = args["id"] as? String else {
      result(FlutterError(code: "invalid_args", message: "Missing arguments", details: nil))
      return
    }
    #if DEBUG
    let entry = DispatchTime.now().uptimeNanoseconds
    #endif
    guard let image = VisionImage.visionImage(from: imageData) else {
      result(FlutterError(code: "invalid_image", message: "Invalid or missing image data", details: nil))
      return
    }

    let detector: PoseDetector
    if let existing = instances[uid] {
      detector = existing
    } else {
      guard let newDetector = initialize(call: call) else {
        result(FlutterError(code: "invalid_args", message: "Invalid options", details: nil))
        return
      }
      detector = newDetector
      instances[uid] = detector
    }

    #if DEBUG
    let submitted = DispatchTime.now().uptimeNanoseconds
    #endif
    detector.process(image) { poses, error in
      #if DEBUG
      let callback = DispatchTime.now().uptimeNanoseconds
      if callback - entry >= 180_000_000 {
        let prepareMs = (submitted - entry) / 1_000_000
        let callbackMs = (callback - submitted) / 1_000_000
        print("[PoseNativeSlow] prepareMs=\(prepareMs) callbackMs=\(callbackMs)")
      }
      #endif
      if let error = error as NSError? {
        result(FlutterError(code: "Error \(error.code)", message: error.domain, details: error.localizedDescription))
        return
      }
      guard let poses = poses, !poses.isEmpty else {
        result([])
        return
      }
      let array = poses.map { pose -> [[String: Any]] in
        pose.landmarks.map { landmark in
          [
            "type": Self.landmarkTypeToNumber[landmark.type] ?? -1,
            "x": landmark.position.x,
            "y": landmark.position.y,
            "z": landmark.position.z,
            "likelihood": landmark.inFrameLikelihood
          ] as [String: Any]
        }
      }
      result(array)
    }
  }
}

#endif
