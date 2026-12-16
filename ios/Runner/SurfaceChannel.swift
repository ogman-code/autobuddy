import ActivityKit
import Flutter
import WidgetKit

/// Reicht Daten aus Dart an Widget und Live-Aktivität weiter.
enum SurfaceChannel {
  static func register(with messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "autobuddy/surfaces", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      switch call.method {
      case "widget":
        let store = UserDefaults(suiteName: SharedStore.group)
        if let json = call.arguments as? String {
          store?.set(json, forKey: SharedStore.key)
        } else {
          store?.removeObject(forKey: SharedStore.key)
        }
        WidgetCenter.shared.reloadAllTimelines()
        result(nil)
      case "trip":
        if #available(iOS 16.2, *) {
          let args = call.arguments as? [String: Any]
          // Nacheinander, sonst könnte ein Ende vor dem letzten Update ankommen.
          let previous = TripActivity.queue
          TripActivity.queue = Task { @MainActor in
            await previous?.value
            await TripActivity.apply(args)
          }
        }
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }
}

@available(iOS 16.2, *)
@MainActor
enum TripActivity {
  static var queue: Task<Void, Never>?

  /// `nil` beendet alle Aktivitäten, auch übrig gebliebene nach einem Abbruch.
  static func apply(_ args: [String: Any]?) async {
    guard let args,
      let vehicle = args["vehicle"] as? String,
      let started = args["startedAt"] as? Double,
      let distance = args["distance"] as? String,
      let status = args["status"] as? String,
      let moving = args["moving"] as? Bool
    else {
      for activity in Activity<TripActivityAttributes>.activities {
        await activity.end(nil, dismissalPolicy: .immediate)
      }
      return
    }
    let state = TripActivityAttributes.ContentState(
      distance: distance, status: status, moving: moving)
    // Bleiben Updates aus, weil das System die App beendet hat, gilt die
    // Anzeige nach 20 Minuten als veraltet.
    let content = ActivityContent(state: state, staleDate: Date().addingTimeInterval(20 * 60))
    if let running = Activity<TripActivityAttributes>.activities.first {
      await running.update(content)
    } else if ActivityAuthorizationInfo().areActivitiesEnabled {
      _ = try? Activity.request(
        attributes: TripActivityAttributes(
          vehicle: vehicle, startedAt: Date(timeIntervalSince1970: started / 1000)),
        content: content)
    }
  }
}
