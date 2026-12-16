import Flutter
import UIKit

class SceneDelegate: FlutterSceneDelegate {
  override func scene(_ scene: UIScene, willConnectTo session: UISceneSession,
                      options connectionOptions: UIScene.ConnectionOptions) {
    for context in connectionOptions.urlContexts {
      SignInInbox.shared.capture(context.url)
    }
    super.scene(scene, willConnectTo: session, options: connectionOptions)
  }

  override func scene(_ scene: UIScene, openURLContexts contexts: Set<UIOpenURLContext>) {
    let others = contexts.filter { !SignInInbox.shared.capture($0.url) }
    if !others.isEmpty { super.scene(scene, openURLContexts: Set(others)) }
  }
}

// Scene and platform callbacks run on the main queue. A launch can precede
// engine attachment; keep only the pending addresses until Dart drains them.
final class SignInInbox {
  static let shared = SignInInbox()
  private var pending: [(address: String, expires: TimeInterval)] = []
  private var channel: FlutterMethodChannel?
  private var ready = false

  private func prune() {
    let now = ProcessInfo.processInfo.systemUptime
    pending.removeAll { $0.expires <= now }
  }

  @discardableResult
  func capture(_ url: URL) -> Bool {
    guard url.scheme?.lowercased() == "io.github.sh1ny.kaname" else { return false }
    let text = url.absoluteString
    prune()
    guard text.utf8.count <= 256, text.utf8.allSatisfy({ $0 < 128 }), pending.count < 4,
          !pending.contains(where: { $0.address == text }) else { return true }
    pending.append((text, ProcessInfo.processInfo.systemUptime + 300))
    if ready && pending.count == 1 { channel?.invokeMethod("available", arguments: nil) }
    return true
  }

  func attach(_ messenger: FlutterBinaryMessenger) {
    ready = false
    channel = FlutterMethodChannel(name: "io.github.sh1ny.kaname/return", binaryMessenger: messenger)
    channel?.setMethodCallHandler { [weak self] call, result in
      guard call.method == "drain", let self = self else {
        result(FlutterMethodNotImplemented)
        return
      }
      self.ready = true
      self.prune()
      let batch = self.pending.map { $0.address }
      self.pending.removeAll()
      result(batch)
    }
  }
}
