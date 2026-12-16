import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    SignInInbox.shared.attach(engineBridge.applicationRegistrar.messenger())
    let channel = FlutterMethodChannel(
      name: "io.github.sh1ny.kaname/installation",
      binaryMessenger: engineBridge.applicationRegistrar.messenger())
    channel.setMethodCallHandler { call, result in
      guard call.method == "excludedDirectory" else {
        result(FlutterMethodNotImplemented)
        return
      }
      do {
        let files = FileManager.default
        let support = try files.url(for: .applicationSupportDirectory, in: .userDomainMask,
                                    appropriateFor: nil, create: true)
        var directory = support.appendingPathComponent("kaname-connected", isDirectory: true)
        try files.createDirectory(at: directory, withIntermediateDirectories: true)
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try directory.setResourceValues(values)
        let verified = try directory.resourceValues(forKeys: [.isExcludedFromBackupKey])
        guard verified.isExcludedFromBackup == true else {
          result(FlutterError(code: "unavailable", message: nil, details: nil))
          return
        }
        result(directory.path)
      } catch {
        result(FlutterError(code: "unavailable", message: nil, details: nil))
      }
    }
  }
}
