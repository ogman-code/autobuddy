import Foundation
import Testing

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
