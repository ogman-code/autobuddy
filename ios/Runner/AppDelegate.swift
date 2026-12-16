import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // Früh, damit nach einem Start im Hintergrund kein Ortsereignis verfällt.
    TripDetector.shared.launch()
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    DetectorChannel.register(with: engineBridge.applicationRegistrar.messenger())
    DocumentChannel.register(with: engineBridge.applicationRegistrar.messenger())
    ScanChannel.register(with: engineBridge.applicationRegistrar.messenger())
    SurfaceChannel.register(with: engineBridge.applicationRegistrar.messenger())
  }
}
