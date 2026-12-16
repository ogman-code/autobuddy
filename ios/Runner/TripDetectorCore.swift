import Foundation

struct Fix: Codable, Equatable {
  var latitude: Double
  var longitude: Double
  var accuracy: Double
  /// Negativ, wenn der Empfänger kein Tempo kennt.
  var speed: Double
  var at: Date

  func distance(to other: Fix) -> Double {
    let rad = Double.pi / 180
    let dLat = (other.latitude - latitude) * rad
    let dLon = (other.longitude - longitude) * rad
    let h =
      pow(sin(dLat / 2), 2) + cos(latitude * rad) * cos(other.latitude * rad) * pow(sin(dLon / 2), 2)
    return 2 * 6_371_008.8 * asin(min(1, sqrt(h)))
  }
}

/// Entscheidet, wann eine Fahrt beginnt und endet. Ohne Plattformzugriff, damit
/// es sich mit erfundenen Punkten testen lässt. Grenzwerte wie TrackingConfig
/// in Dart; die Strecke selbst berechnet später die App.
struct TripDetectorCore {
  enum Phase { case idle, checking, driving }
  enum Action: Equatable {
    case begin
    case store(Fix)
    case finish(distance: Double)
    /// GPS aus, bis das System die App wieder weckt.
    case sleep
  }

  static let drivingSpeed = 5.0
  static let carSpeed = 8.3
  static let standstillSpeed = 1.2
  static let maxAccuracy = 50.0
  static let checkFor: TimeInterval = 180
  static let endAfter: TimeInterval = 300

  private(set) var phase = Phase.idle
  private var deadline = Date.distantPast
  private var candidates: [Fix] = []
  private var stored: Fix?
  private var lastMoving = Date.distantPast
  private var distance = 0.0
  private var topSpeed = 0.0

  /// Das System meldet eine Ortsänderung: kurz mit GPS nachsehen.
  mutating func wake(at now: Date) {
    guard phase == .idle else { return }
    phase = .checking
    deadline = now.addingTimeInterval(Self.checkFor)
    candidates = []
  }

  mutating func add(_ fix: Fix) -> [Action] {
    guard fix.accuracy >= 0, fix.accuracy <= Self.maxAccuracy else { return tick(fix.at) }
    switch phase {
    case .idle:
      return []
    case .checking:
      if fix.speed >= Self.drivingSpeed {
        candidates.append(fix)
        deadline = fix.at.addingTimeInterval(Self.checkFor)
      }
      // Mehrere zügige Punkte über eine echte Strecke, kein einzelner Sprung.
      if candidates.count >= 8, let first = candidates.first, first.distance(to: fix) >= 100 {
        phase = .driving
        distance = 0
        topSpeed = 0
        stored = nil
        let points = candidates
        candidates = []
        return [.begin] + points.flatMap { store($0) }
      }
      return tick(fix.at)
    case .driving:
      let ended = tick(fix.at)
      return ended.isEmpty ? store(fix) : ended
    }
  }

  /// Regelmäßig aufrufen: Im Parkhaus kommen keine Punkte mehr.
  mutating func tick(_ now: Date) -> [Action] {
    switch phase {
    case .idle:
      return []
    case .checking:
      guard now > deadline else { return [] }
      phase = .idle
      candidates = []
      return [.sleep]
    case .driving:
      return now.timeIntervalSince(lastMoving) >= Self.endAfter ? stop() : []
    }
  }

  /// Beendet eine laufende Fahrt sofort, etwa bei manueller Aufzeichnung.
  mutating func stop() -> [Action] {
    let wasDriving = phase == .driving
    let wasIdle = phase == .idle
    phase = .idle
    candidates = []
    if wasIdle { return [] }
    // Nie schneller als 30 km/h: eher Fahrrad als Auto, also verwerfen.
    return wasDriving
      ? [.finish(distance: topSpeed >= Self.carSpeed ? distance : 0), .sleep] : [.sleep]
  }

  private mutating func store(_ fix: Fix) -> [Action] {
    topSpeed = max(topSpeed, fix.speed)
    guard let previous = stored else {
      stored = fix
      lastMoving = fix.at
      return [.store(fix)]
    }
    let step = previous.distance(to: fix)
    guard step >= 10 else { return [] }
    if fix.speed > Self.standstillSpeed { lastMoving = fix.at }
    stored = fix
    distance += step
    return [.store(fix)]
  }
}
