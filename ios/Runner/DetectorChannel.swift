import Flutter

enum DetectorChannel {
  static func register(with messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "autobuddy/detector", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      let detector = TripDetector.shared
      switch call.method {
      case "configure": detector.configure(call.arguments as? [String: Any] ?? [:])
      case "suspend": detector.suspend(call.arguments as? Bool ?? false)
      case "request": detector.requestPermission()
      case "status": return result(detector.status)
      case "take": return result(detector.finishedTrips())
      case "discard": detector.discard(call.arguments as? [String] ?? [])
      case "clear": detector.clear()
      default: return result(FlutterMethodNotImplemented)
      }
      result(nil)
    }
  }
}
