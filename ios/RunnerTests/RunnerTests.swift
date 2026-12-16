import Foundation
import PDFKit
import Testing
import UIKit

@testable import Runner

struct TripDetectorCoreTests {
  let start = Date(timeIntervalSince1970: 1_800_000_000)

  /// Fährt geradeaus nach Norden, ein Punkt je Sekunde.
  func drive(
    _ core: inout TripDetectorCore, from second: Int, seconds: Int, speed: Double,
    latitude: inout Double, accuracy: Double = 5
  ) -> [TripDetectorCore.Action] {
    var actions: [TripDetectorCore.Action] = []
    for i in 0..<seconds {
      latitude += speed / 111_195
      actions += core.add(
        Fix(
          latitude: latitude, longitude: 11, accuracy: accuracy, speed: speed,
          at: start.addingTimeInterval(Double(second + i))))
    }
    return actions
  }

  func finished(_ actions: [TripDetectorCore.Action]) -> Double? {
    for case .finish(let d) in actions { return d }
    return nil
  }

  @Test func ignoresEverythingUntilWoken() {
    var core = TripDetectorCore()
    var lat = 48.0
    #expect(drive(&core, from: 0, seconds: 60, speed: 20, latitude: &lat).isEmpty)
  }

  @Test func recordsDriveAndEndsAfterStandstill() {
    var core = TripDetectorCore()
    var lat = 48.0
    core.wake(at: start)
    var actions = drive(&core, from: 0, seconds: 600, speed: 15, latitude: &lat)
    #expect(actions.first == .begin)
    #expect(core.phase == .driving)
    actions = drive(&core, from: 600, seconds: 290, speed: 0, latitude: &lat)
    #expect(finished(actions) == nil)
    actions = drive(&core, from: 890, seconds: 30, speed: 0, latitude: &lat)
    let distance = finished(actions) ?? 0
    #expect(abs(distance - 9000) < 100)
    #expect(actions.last == .sleep)
    #expect(core.phase == .idle)
  }

  @Test func keepsTripAcrossTrafficLight() {
    var core = TripDetectorCore()
    var lat = 48.0
    core.wake(at: start)
    _ = drive(&core, from: 0, seconds: 120, speed: 14, latitude: &lat)
    _ = drive(&core, from: 120, seconds: 120, speed: 0, latitude: &lat)
    let actions = drive(&core, from: 240, seconds: 120, speed: 14, latitude: &lat)
    #expect(finished(actions) == nil)
    #expect(core.phase == .driving)
  }

  @Test func walkingGoesBackToSleep() {
    var core = TripDetectorCore()
    var lat = 48.0
    core.wake(at: start)
    let actions = drive(&core, from: 0, seconds: 200, speed: 1.5, latitude: &lat)
    #expect(actions == [.sleep])
  }

  @Test func slowRideIsDiscarded() {
    var core = TripDetectorCore()
    var lat = 48.0
    core.wake(at: start)
    _ = drive(&core, from: 0, seconds: 600, speed: 6, latitude: &lat)
    #expect(finished(core.stop()) == 0)
  }

  @Test func endsWithoutSignalInGarage() {
    var core = TripDetectorCore()
    var lat = 48.0
    core.wake(at: start)
    _ = drive(&core, from: 0, seconds: 300, speed: 15, latitude: &lat)
    #expect(core.tick(start.addingTimeInterval(500)).isEmpty)
    #expect(finished(core.tick(start.addingTimeInterval(601))) != nil)
  }

  @Test func inaccurateFixesDoNotStartTrip() {
    var core = TripDetectorCore()
    var lat = 48.0
    core.wake(at: start)
    let actions = drive(&core, from: 0, seconds: 60, speed: 20, latitude: &lat, accuracy: 200)
    #expect(actions.isEmpty)
  }
}

struct DocumentToolsTests {
  let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)

  init() throws {
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
  }

  func image(_ width: CGFloat, _ height: CGFloat) -> UIImage {
    let format = UIGraphicsImageRendererFormat()
    format.scale = 1
    return UIGraphicsImageRenderer(size: CGSize(width: width, height: height), format: format)
      .image { context in
        UIColor.white.setFill()
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        ("Rechnung 4711" as NSString).draw(
          at: CGPoint(x: 100, y: 100), withAttributes: [.font: UIFont.systemFont(ofSize: 90)])
      }
  }

  func pdf(_ name: String, pages: Int, options: [PDFDocumentWriteOption: Any] = [:]) throws -> URL {
    let url = folder.appendingPathComponent(name)
    try DocumentTools.writePDF(pageCount: pages, to: url) { _ in image(800, 1100) }
    if !options.isEmpty {
      let document = try #require(PDFDocument(url: url))
      #expect(document.write(to: url, withOptions: options))
    }
    return url
  }

  @Test func scanKeepsPagesAndProportionsAndStaysSmall() throws {
    let url = folder.appendingPathComponent("scan.pdf")
    let sizes: [(CGFloat, CGFloat)] = [(3000, 4200), (4200, 3000)]
    try DocumentTools.writePDF(pageCount: 2, to: url) { image(sizes[$0].0, sizes[$0].1) }
    let document = try #require(PDFDocument(url: url))
    #expect(document.pageCount == 2)
    let first = try #require(document.page(at: 0)).bounds(for: .mediaBox)
    let second = try #require(document.page(at: 1)).bounds(for: .mediaBox)
    #expect(abs(first.height / first.width - 1.4) < 0.01)
    #expect(second.width > second.height)
    #expect(try Data(contentsOf: url).count < 1_000_000)
  }

  @Test func appendAddsAllPagesInOrder() throws {
    let base = try pdf("base.pdf", pages: 1)
    let skipped = try DocumentTools.append(
      [pdf("a.pdf", pages: 2).path, pdf("b.pdf", pages: 3).path], to: base.path)
    #expect(skipped.isEmpty)
    #expect(PDFDocument(url: base)?.pageCount == 6)
  }

  @Test func appendReportsLockedAndBrokenFiles() throws {
    let base = try pdf("base.pdf", pages: 1)
    let locked = try pdf(
      "locked.pdf", pages: 1,
      options: [.userPasswordOption: "geheim", .ownerPasswordOption: "geheim"])
    let broken = folder.appendingPathComponent("broken.pdf")
    try Data("kein PDF".utf8).write(to: broken)
    let good = try pdf("good.pdf", pages: 1)
    let skipped = try DocumentTools.append([locked.path, broken.path, good.path], to: base.path)
    #expect(skipped == [locked.path, broken.path])
    #expect(PDFDocument(url: base)?.pageCount == 2)
  }
}
