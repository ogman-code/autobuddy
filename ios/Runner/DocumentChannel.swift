import Flutter
import QuickLook
import UIKit
import VisionKit

/// Scannen, Ansehen und Zusammenfügen für die Fahrzeugakte.
final class DocumentChannel: NSObject {
  /// UIKit hält Delegates nur schwach, deshalb lebt die Instanz dauerhaft.
  private static let shared = DocumentChannel()

  private var scanResult: FlutterResult?
  private var previewResult: FlutterResult?
  private var previewItem: PreviewItem?

  static func register(with messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "autobuddy/documents", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      let arguments = call.arguments as? [String: Any] ?? [:]
      switch call.method {
      case "scan":
        shared.scan(result)
      case "preview":
        guard let path = arguments["path"] as? String else { fallthrough }
        shared.preview(path: path, title: arguments["title"] as? String, result)
      case "append":
        guard let base = arguments["base"] as? String,
          let paths = arguments["paths"] as? [String]
        else { fallthrough }
        shared.inBackground(result) { try DocumentTools.append(paths, to: base) }
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  private func inBackground(_ result: @escaping FlutterResult, _ work: @escaping () throws -> Any) {
    DispatchQueue.global(qos: .userInitiated).async {
      let answer: Any
      do { answer = try work() } catch { answer = Self.error(error.localizedDescription) }
      DispatchQueue.main.async { result(answer) }
    }
  }

  private static func error(_ message: String) -> FlutterError {
    FlutterError(code: "documents", message: message, details: nil)
  }

  private var presenter: UIViewController? {
    let window = UIApplication.shared.connectedScenes
      .compactMap { $0 as? UIWindowScene }
      .flatMap(\.windows)
      .first(where: \.isKeyWindow)
    var top = window?.rootViewController
    while let next = top?.presentedViewController, !next.isBeingDismissed { top = next }
    return top
  }

  private func scan(_ result: @escaping FlutterResult) {
    guard VNDocumentCameraViewController.isSupported, scanResult == nil, let presenter else {
      return result(Self.error("Scanner nicht verfügbar"))
    }
    scanResult = result
    let camera = VNDocumentCameraViewController()
    camera.delegate = self
    presenter.present(camera, animated: true)
  }

  private func finishScan(_ answer: Any?) {
    scanResult?(answer)
    scanResult = nil
  }

  private func preview(path: String, title: String?, _ result: @escaping FlutterResult) {
    guard previewResult == nil, FileManager.default.fileExists(atPath: path), let presenter else {
      return result(Self.error("Vorschau nicht verfügbar"))
    }
    previewResult = result
    previewItem = PreviewItem(url: URL(fileURLWithPath: path), title: title)
    let controller = QLPreviewController()
    controller.dataSource = self
    controller.delegate = self
    presenter.present(controller, animated: true)
  }
}

extension DocumentChannel: VNDocumentCameraViewControllerDelegate {
  func documentCameraViewController(
    _ controller: VNDocumentCameraViewController, didFinishWith scan: VNDocumentCameraScan
  ) {
    controller.dismiss(animated: true)
    let result = scanResult
    scanResult = nil
    guard let result else { return }
    guard scan.pageCount > 0 else { return result(nil) }
    inBackground(result) {
      let url = FileManager.default.temporaryDirectory
        .appendingPathComponent("scan-\(UUID().uuidString).pdf")
      try DocumentTools.writePDF(pageCount: scan.pageCount, to: url, page: scan.imageOfPage)
      return url.path
    }
  }

  func documentCameraViewControllerDidCancel(_ controller: VNDocumentCameraViewController) {
    controller.dismiss(animated: true)
    finishScan(nil)
  }

  func documentCameraViewController(
    _ controller: VNDocumentCameraViewController, didFailWithError error: Error
  ) {
    controller.dismiss(animated: true)
    finishScan(Self.error(error.localizedDescription))
  }
}

extension DocumentChannel: QLPreviewControllerDataSource, QLPreviewControllerDelegate {
  func numberOfPreviewItems(in controller: QLPreviewController) -> Int { previewItem == nil ? 0 : 1 }

  func previewController(_ controller: QLPreviewController, previewItemAt index: Int)
    -> QLPreviewItem
  { previewItem! }

  /// Nur ansehen: Markierungen würden sonst die abgelegte Datei verändern.
  func previewController(_ controller: QLPreviewController, editingModeFor item: QLPreviewItem)
    -> QLPreviewItemEditingMode
  { .disabled }

  func previewControllerDidDismiss(_ controller: QLPreviewController) {
    previewItem = nil
    previewResult?(nil)
    previewResult = nil
  }
}

private final class PreviewItem: NSObject, QLPreviewItem {
  let previewItemURL: URL?
  let previewItemTitle: String?

  init(url: URL, title: String?) {
    previewItemURL = url
    previewItemTitle = title
  }
}
