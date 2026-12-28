import Flutter
import CoreMotion
import CryptoKit
import HealthKit
import StoreKit
import UIKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    UNUserNotificationCenter.current().delegate =
      self as? UNUserNotificationCenterDelegate
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    configureNativeChannels(with: engineBridge.applicationRegistrar.messenger())

    let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "DuoOrientationHinge")
    DuoHingeStatusStream.shared.register(
      with: engineBridge.applicationRegistrar.messenger()
    )
    DuoHingeStatusStream.shared.attach(to: registrar?.viewController?.view)
  }

  private func configureNativeChannels(with messenger: FlutterBinaryMessenger) {
    let motionChannel = FlutterMethodChannel(
      name: "jumping_rhythm/motion",
      binaryMessenger: messenger
    )
    let membershipChannel = FlutterMethodChannel(
      name: "jumping_rhythm/membership",
      binaryMessenger: messenger
    )
    let healthChannel = FlutterMethodChannel(
      name: "jumping_rhythm/health",
      binaryMessenger: messenger
    )
    let healthStore = HKHealthStore()
    healthChannel.setMethodCallHandler { call, result in
      guard call.method == "saveJumpRopeWorkout" else {
        result(FlutterMethodNotImplemented)
        return
      }
      guard HKHealthStore.isHealthDataAvailable() else {
        result(
          FlutterError(
            code: "UNAVAILABLE",
            message: "Apple Health is unavailable on this device.",
            details: nil
          )
        )
        return
      }
      guard
        let arguments = call.arguments as? [String: Any],
        let recordID = arguments["recordId"] as? String,
        let startMilliseconds = arguments["startDateMilliseconds"] as? NSNumber,
        let endMilliseconds = arguments["endDateMilliseconds"] as? NSNumber,
        let activeDurationSeconds = arguments["activeDurationSeconds"] as? NSNumber,
        let calories = arguments["calories"] as? NSNumber,
        let jumps = arguments["jumps"] as? NSNumber
      else {
        result(
          FlutterError(
            code: "INVALID_ARGUMENTS",
            message: "The jump-rope workout data is incomplete.",
            details: nil
          )
        )
        return
      }

      let startDate = Date(timeIntervalSince1970: startMilliseconds.doubleValue / 1000)
      let endDate = Date(timeIntervalSince1970: endMilliseconds.doubleValue / 1000)
      let calorieValue = calories.doubleValue
      guard endDate > startDate, activeDurationSeconds.doubleValue > 0 else {
        result(
          FlutterError(
            code: "INVALID_WORKOUT",
            message: "The jump-rope workout must have a positive duration.",
            details: nil
          )
        )
        return
      }

      guard let activeEnergyType = HKObjectType.quantityType(forIdentifier: .activeEnergyBurned) else {
        result(
          FlutterError(
            code: "UNAVAILABLE",
            message: "Apple Health does not support active energy on this device.",
            details: nil
          )
        )
        return
      }

      let workoutType = HKObjectType.workoutType()
      var shareTypes: Set<HKSampleType> = [workoutType]
      if calorieValue > 0 {
        shareTypes.insert(activeEnergyType)
      }

      healthStore.requestAuthorization(toShare: shareTypes, read: nil) { _, error in
        if let error {
          DispatchQueue.main.async {
            result(
              FlutterError(
                code: "AUTHORIZATION_FAILED",
                message: error.localizedDescription,
                details: nil
              )
            )
          }
          return
        }

        let workoutAuthorized = healthStore.authorizationStatus(for: workoutType) == .sharingAuthorized
        let energyAuthorized = calorieValue <= 0 || healthStore.authorizationStatus(for: activeEnergyType) == .sharingAuthorized
        guard workoutAuthorized && energyAuthorized else {
          DispatchQueue.main.async {
            result(
              FlutterError(
                code: "PERMISSION_DENIED",
                message: "Allow workout and active energy access in Apple Health to sync this session.",
                details: nil
              )
            )
          }
          return
        }

        let metadata: [String: Any] = [
          HKMetadataKeyWorkoutBrandName: "跳跳跳绳",
          "com.tiaosheng.jumping.trainingRecordID": recordID,
          "com.tiaosheng.jumping.jumpCount": jumps.intValue,
        ]
        let energyQuantity = HKQuantity(unit: .kilocalorie(), doubleValue: calorieValue)
        let workout = HKWorkout(
          activityType: .jumpRope,
          start: startDate,
          end: endDate,
          duration: activeDurationSeconds.doubleValue,
          totalEnergyBurned: calorieValue > 0 ? energyQuantity : nil,
          totalDistance: nil,
          metadata: metadata
        )

        healthStore.save(workout) { success, error in
          if let error {
            DispatchQueue.main.async {
              result(
                FlutterError(
                  code: "WORKOUT_SAVE_FAILED",
                  message: error.localizedDescription,
                  details: nil
                )
              )
            }
            return
          }
          guard success else {
            DispatchQueue.main.async {
              result(
                FlutterError(
                  code: "WORKOUT_SAVE_FAILED",
                  message: "Apple Health could not save the workout.",
                  details: nil
                )
              )
            }
            return
          }

          guard calorieValue > 0 else {
            DispatchQueue.main.async { result(nil) }
            return
          }

          let energySample = HKQuantitySample(
            type: activeEnergyType,
            quantity: energyQuantity,
            start: startDate,
            end: endDate
          )
          healthStore.add([energySample], to: workout) { energySaved, energyError in
            DispatchQueue.main.async {
              if let energyError {
                result(
                  FlutterError(
                    code: "ENERGY_SAVE_FAILED",
                    message: energyError.localizedDescription,
                    details: nil
                  )
                )
              } else if energySaved {
                result(nil)
              } else {
                result(
                  FlutterError(
                    code: "ENERGY_SAVE_FAILED",
                    message: "Apple Health could not save the active energy sample.",
                    details: nil
                  )
                )
              }
            }
          }
        }
      }
    }
    membershipChannel.setMethodCallHandler { call, result in
      guard call.method == "activeProductIds" else {
        result(FlutterMethodNotImplemented)
        return
      }
      guard #available(iOS 15.0, *) else {
        result(
          FlutterError(
            code: "UNAVAILABLE",
            message: "Current StoreKit entitlements require iOS 15 or later.",
            details: nil
          )
        )
        return
      }
      Task {
        var productIds: [String] = []
        for await entitlement in Transaction.currentEntitlements {
          guard case .verified(let transaction) = entitlement,
            transaction.revocationDate == nil else { continue }
          if let expirationDate = transaction.expirationDate,
            expirationDate <= Date() { continue }
          productIds.append(transaction.productID)
        }
        await MainActor.run { result(productIds) }
      }
    }
    PromotionalOfferSigner.register(with: messenger)
    let motionManager = CMMotionManager()
    // Allow about 9.1 degrees of normal handheld attitude drift before
    // invalidating a jump candidate. Only sustained, strong motion is shown
    // as a warning.
    let attitudeShiftThreshold = 0.158
    let attitudeWindowInterval = 0.35
    let motionGuardRecoveryInterval = 0.45
    let rotationWarningThreshold = 1.80
    let accelerationWarningThreshold = 0.50
    let requiredWarningSamples = 8
    let warningRecoveryInterval = 0.35
    var attitudeSamples: [(date: Date, pitch: Double, roll: Double)] = []
    var motionGuardUntil: Date?
    var lastWarningAt: Date?
    var lastMotionLogAt: Date?
    var consecutiveWarningSamples = 0
    var lastAttitudeShift = 0.0
    var lastRotationMagnitude = 0.0
    var lastAccelerationMagnitude = 0.0
    var lastGuardReason = "none"

    func angleDistance(_ lhs: Double, _ rhs: Double) -> Double {
      let fullTurn = Double.pi * 2
      let distance = abs(lhs - rhs).truncatingRemainder(dividingBy: fullTurn)
      return distance > Double.pi ? fullTurn - distance : distance
    }

    motionChannel.setMethodCallHandler { call, result in
      switch call.method {
      case "start":
        guard motionManager.isDeviceMotionAvailable else {
          result(false)
          return
        }
        motionManager.deviceMotionUpdateInterval = 0.02
        motionManager.startDeviceMotionUpdates(to: OperationQueue.main) { motion, _ in
          guard let motion else { return }
          let now = Date()
          let rotation = motion.rotationRate
          let acceleration = motion.userAcceleration
          let rotationMagnitude = sqrt(
            rotation.x * rotation.x + rotation.y * rotation.y + rotation.z * rotation.z
          )
          let accelerationMagnitude = sqrt(
            acceleration.x * acceleration.x +
              acceleration.y * acceleration.y +
              acceleration.z * acceleration.z
          )
          attitudeSamples.append(
            (date: now, pitch: motion.attitude.pitch, roll: motion.attitude.roll)
          )
          attitudeSamples.removeAll {
            now.timeIntervalSince($0.date) > attitudeWindowInterval
          }
          var attitudeShift = 0.0
          if let reference = attitudeSamples.first {
            attitudeShift = max(
              angleDistance(motion.attitude.pitch, reference.pitch),
              angleDistance(motion.attitude.roll, reference.roll)
            )
            if attitudeShift >= attitudeShiftThreshold {
              motionGuardUntil = now.addingTimeInterval(motionGuardRecoveryInterval)
              lastGuardReason = "attitude"
            }
          }

          // Require strong motion for about 160 ms before bothering the user.
          if rotationMagnitude >= rotationWarningThreshold ||
            accelerationMagnitude >= accelerationWarningThreshold
          {
            consecutiveWarningSamples = min(
              consecutiveWarningSamples + 1,
              requiredWarningSamples
            )
            if consecutiveWarningSamples >= requiredWarningSamples {
              lastWarningAt = now
              motionGuardUntil = now.addingTimeInterval(motionGuardRecoveryInterval)
              lastGuardReason = "sustained_motion"
            }
          } else {
            consecutiveWarningSamples = 0
          }
          lastAttitudeShift = attitudeShift
          lastRotationMagnitude = rotationMagnitude
          lastAccelerationMagnitude = accelerationMagnitude
#if DEBUG
          if lastMotionLogAt == nil || now.timeIntervalSince(lastMotionLogAt!) >= 0.5 {
            lastMotionLogAt = now
            print(
              "[MotionDiag] rotation=(x:\(String(format: "%.3f", rotation.x))," +
                "y:\(String(format: "%.3f", rotation.y))," +
                "z:\(String(format: "%.3f", rotation.z))) " +
                "magnitude=\(String(format: "%.3f", rotationMagnitude)) " +
                "acceleration=(x:\(String(format: "%.3f", acceleration.x))," +
                "y:\(String(format: "%.3f", acceleration.y))," +
                "z:\(String(format: "%.3f", acceleration.z))) " +
                "magnitude=\(String(format: "%.3f", accelerationMagnitude)) " +
                "attitude=(pitch:\(String(format: "%.3f", motion.attitude.pitch))," +
                "roll:\(String(format: "%.3f", motion.attitude.roll))," +
                "yaw:\(String(format: "%.3f", motion.attitude.yaw))) " +
                "attitudeShift=\(String(format: "%.3f", attitudeShift)) " +
                "thresholds=(rotation:\(String(format: "%.2f", rotationWarningThreshold))," +
                "acceleration:\(String(format: "%.2f", accelerationWarningThreshold))," +
                "attitude:\(String(format: "%.3f", attitudeShiftThreshold))) " +
                "warningSamples=\(consecutiveWarningSamples) " +
                "guarded=\(motionGuardUntil.map { now <= $0 } ?? false) " +
                "warning=\(lastWarningAt.map { now.timeIntervalSince($0) <= warningRecoveryInterval } ?? false)"
            )
          }
#endif
        }
        result(true)
      case "stop":
        motionManager.stopDeviceMotionUpdates()
        attitudeSamples.removeAll()
        motionGuardUntil = nil
        lastWarningAt = nil
        lastMotionLogAt = nil
        consecutiveWarningSamples = 0
        lastAttitudeShift = 0
        lastRotationMagnitude = 0
        lastAccelerationMagnitude = 0
        lastGuardReason = "none"
        result(nil)
      case "getMotionState":
        let now = Date()
        result([
          "thermalState": ProcessInfo.processInfo.thermalState.rawValue,
          "guarded": motionGuardUntil.map { now <= $0 } ?? false,
          "attitudeShift": lastAttitudeShift,
          "rotationMagnitude": lastRotationMagnitude,
          "accelerationMagnitude": lastAccelerationMagnitude,
          "warningSamples": consecutiveWarningSamples,
          "guardReason": lastGuardReason,
          "warning": lastWarningAt.map {
            now.timeIntervalSince($0) <= warningRecoveryInterval
          } ?? false,
        ])
      case "isShaking":
        // Compatibility for older Flutter clients: this is the visible
        // warning, not the silent counting guard.
        let isShaking = lastWarningAt.map {
          Date().timeIntervalSince($0) <= warningRecoveryInterval
        } ?? false
        result(isShaking)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }
}

private final class DuoHingeStatusStream: NSObject, FlutterStreamHandler {
  static let shared = DuoHingeStatusStream()

  private var eventSink: FlutterEventSink?
  private var currentStatus = "unavailable"
  private weak var attachedView: UIView?
  private var hingeInteraction: UIInteraction?

  func register(with messenger: FlutterBinaryMessenger) {
    let channel = FlutterEventChannel(
      name: "jumping_rhythm/duo_hinge_status",
      binaryMessenger: messenger
    )
    channel.setStreamHandler(self)
  }

  func attach(to view: UIView?) {
    guard let view else {
      publish("unavailable")
      return
    }
    guard #available(iOS 27.1, *) else {
      publish("unavailable")
      return
    }
    if attachedView === view, hingeInteraction != nil { return }

    if let hingeInteraction {
      attachedView?.removeInteraction(hingeInteraction)
    }
    attachedView = view
    let interaction = UIHingeInteraction { [weak self] _, update in
      guard let hinge = update.hinge else {
        self?.publish("unavailable")
        return
      }
      switch hinge.status {
      case .fullyOpen:
        self?.publish("fullyOpen")
      case .partiallyOpen:
        self?.publish("partiallyOpen")
      case .closed:
        self?.publish("closed")
      case .unknown:
        self?.publish("unavailable")
      @unknown default:
        self?.publish("unavailable")
      }
    }
    hingeInteraction = interaction
    view.addInteraction(interaction)
  }

  func onListen(
    withArguments arguments: Any?,
    eventSink events: @escaping FlutterEventSink
  ) -> FlutterError? {
    eventSink = events
    if attachedView?.window == nil {
      if !attachToActiveFlutterView() {
        retryAttachToActiveFlutterView()
      }
    }
    events(currentStatus)
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    eventSink = nil
    return nil
  }

  private func publish(_ status: String) {
#if DEBUG
    NSLog("[DuoHinge] status=%@", status)
#endif
    currentStatus = status
    eventSink?(status)
  }

  private func attachToActiveFlutterView() -> Bool {
    guard #available(iOS 27.1, *) else {
      publish("unavailable")
      return true
    }

    let windows = UIApplication.shared.connectedScenes
      .compactMap { $0 as? UIWindowScene }
      .flatMap(\.windows)
    let keyWindow = windows.first(where: \.isKeyWindow)
    let viewController = keyWindow?.rootViewController
      ?? windows.compactMap(\.rootViewController).first(where: { $0 is FlutterViewController })

    guard let view = viewController?.viewIfLoaded else {
#if DEBUG
      NSLog("[DuoHinge] no active Flutter view found while starting stream")
#endif
      return false
    }

#if DEBUG
    NSLog(
      "[DuoHinge] attaching active view=%@ safeArea=%@ bounds=%@",
      String(describing: type(of: view)),
      NSStringFromUIEdgeInsets(view.safeAreaInsets),
      NSStringFromCGRect(view.bounds)
    )
#endif
    attach(to: view)
    return true
  }

  private func retryAttachToActiveFlutterView() {
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { [weak self] in
      guard let self, self.eventSink != nil, self.attachedView?.window == nil else {
        return
      }
      if !self.attachToActiveFlutterView() {
        self.retryAttachToActiveFlutterView()
      }
    }
  }
}

private enum PromotionalOfferSignerError: LocalizedError {
  case missingPrivateKey

  var errorDescription: String? {
    switch self {
    case .missingPrivateKey:
      return "Missing subscription private key resource."
    }
  }
}

private final class PromotionalOfferSigner {
  private static let channelName = "jumping_rhythm/promotional_offer_signer"
  private static let keyIdentifier = "2WAQX5J8WM"
  private static let keyResourceName = "SubscriptionKey_2WAQX5J8WM"

  static func register(with messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(
      name: channelName,
      binaryMessenger: messenger
    )
    channel.setMethodCallHandler { call, result in
      guard call.method == "generateSignature" else {
        result(FlutterMethodNotImplemented)
        return
      }
      generateSignature(arguments: call.arguments, result: result)
    }
  }

  private static func generateSignature(arguments: Any?, result: FlutterResult) {
    guard
      let args = arguments as? [String: Any],
      let productIdentifier = args["productId"] as? String,
      let offerIdentifier = args["offerId"] as? String,
      let applicationUsername = args["applicationUsername"] as? String,
      !productIdentifier.isEmpty,
      !offerIdentifier.isEmpty,
      !applicationUsername.isEmpty
    else {
      result(FlutterError(
        code: "BAD_ARGS",
        message: "Missing promotional offer signature arguments.",
        details: nil
      ))
      return
    }

    guard let bundleIdentifier = Bundle.main.bundleIdentifier,
          !bundleIdentifier.isEmpty else {
      result(FlutterError(
        code: "MISSING_BUNDLE_ID",
        message: "Missing app bundle identifier.",
        details: nil
      ))
      return
    }

    do {
      let nonce = UUID()
      let timestamp = Int(Date().timeIntervalSince1970 * 1000)
      let separator = "\u{2063}"
      let payload = [
        bundleIdentifier,
        keyIdentifier,
        productIdentifier,
        offerIdentifier,
        applicationUsername,
        nonce.uuidString.lowercased(),
        String(timestamp),
      ].joined(separator: separator)
      let privateKey = try loadPrivateKey()
      let signature = try privateKey.signature(
        for: Data(payload.utf8)
      ).derRepresentation.base64EncodedString()

      result([
        "keyId": keyIdentifier,
        "nonce": nonce.uuidString.lowercased(),
        "timestamp": timestamp,
        "signature": signature,
      ])
    } catch {
      result(FlutterError(
        code: "SIGNATURE_FAILED",
        message: error.localizedDescription,
        details: nil
      ))
    }
  }

  private static func loadPrivateKey() throws -> P256.Signing.PrivateKey {
    guard let url = Bundle.main.url(
      forResource: keyResourceName,
      withExtension: "p8"
    ) else {
      throw PromotionalOfferSignerError.missingPrivateKey
    }
    let pem = try String(contentsOf: url, encoding: .utf8)
    return try P256.Signing.PrivateKey(pemRepresentation: pem)
  }
}
