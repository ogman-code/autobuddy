import Flutter

enum ScanChannel {
  static func register(with messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "autobuddy/scan", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      guard call.method == "recognize", let path = call.arguments as? String else {
        return result(FlutterMethodNotImplemented)
      }
      DispatchQueue.global(qos: .userInitiated).async {
        let answer: Any
        do {
          answer = try TextRecognizer.recognize(url: URL(fileURLWithPath: path))
        } catch {
          answer = FlutterError(code: "scan", message: error.localizedDescription, details: nil)
        }
        DispatchQueue.main.async { result(answer) }
      }
    }
  }
}
