import Flutter
import UIKit

class SceneDelegate: FlutterSceneDelegate {
  /// Files opened with Amped that start it.
  override func scene(
    _ scene: UIScene, willConnectTo session: UISceneSession,
    options connectionOptions: UIScene.ConnectionOptions
  ) {
    super.scene(scene, willConnectTo: session, options: connectionOptions)
    AmpedDevicePlugin.open(connectionOptions.urlContexts.map(\.url))
  }

  /// Files opened with Amped while it runs.
  override func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) {
    let files = URLContexts.filter { $0.url.isFileURL }
    AmpedDevicePlugin.open(files.map(\.url))
    let others = URLContexts.subtracting(files)
    if !others.isEmpty { super.scene(scene, openURLContexts: others) }
  }
}
