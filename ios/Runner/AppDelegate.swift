import AVFAudio
import Flutter
import UIKit
import workmanager_apple

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // A music player: it plays with the ring switch off, and goes on
    // playing in the background (with the `audio` background mode).
    try? AVAudioSession.sharedInstance().setCategory(.playback)
    // Refreshing the remote sources when the app isn't running (see
    // BackgroundRefresh in Dart). Registered before launch ends, as iOS
    // requires; the earliest time is the shortest the app asks for, and the
    // system decides the real one.
    WorkmanagerPlugin.registerPeriodicTask(
      withIdentifier: "com.ampedplayer.amped.refresh",
      earliestBeginInSeconds: NSNumber(value: 15 * 60)
    )
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "AmpedDevicePlugin") {
      AmpedDevicePlugin.register(with: registrar)
    }
  }
}
