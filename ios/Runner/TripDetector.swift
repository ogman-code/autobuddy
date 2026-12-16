import CoreLocation
import CoreMotion
import UIKit
import UserNotifications

/// Automatische Fahrterkennung. Läuft ohne Flutter, denn iOS startet die App
/// im Hintergrund ohne Oberfläche. Fertige Fahrten warten als Datei, bis die
/// App sie beim nächsten Öffnen übernimmt.
///
/// Geweckt wird über den verlassenen Parkplatz (Region) und über deutliche
/// Ortsänderungen. Erst dann geht für kurze Zeit das GPS an.
final class TripDetector: NSObject, CLLocationManagerDelegate {
  static let shared = TripDetector()

  private let manager = CLLocationManager()
  private let motion = CMMotionActivityManager()
  private let defaults = UserDefaults.standard
  private var core = TripDetectorCore()
  private var file: FileHandle?
  private var activeURL: URL?
  private var startedAt: Date?
  private var timer: Timer?
  private var suspended = false
  private var wantsAlways = false

  private static let configKey = "tripDetector"
  private static let region = "parked"

  private var config: [String: Any] { defaults.dictionary(forKey: Self.configKey) ?? [:] }
  private var isEnabled: Bool { config["enabled"] as? Bool ?? false }

  private var directory: URL {
    let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
    let url = base.appendingPathComponent("detected_trips", isDirectory: true)
    try? FileManager.default.createDirectory(
      at: url, withIntermediateDirectories: true,
      // Muss auch bei gesperrtem Handy beschreibbar sein.
      attributes: [.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication])
    return url
  }

  /// Bei jedem App-Start, auch im Hintergrund.
  func launch() {
    manager.delegate = self
    // Reste einer vom System beendeten Aufzeichnung gelten als fertige Fahrt.
    for url in files("active") { complete(url) }
    if isEnabled { watch() }
  }

  // MARK: Steuerung durch die App

  func configure(_ new: [String: Any]) {
    let was = isEnabled
    defaults.set(new, forKey: Self.configKey)
    if isEnabled && !was { watch() }
    if !isEnabled && was {
      apply(core.stop())
      unwatch()
      clear()
    }
  }

  /// Während einer manuellen Aufzeichnung würde dieselbe Fahrt doppelt erfasst.
  func suspend(_ on: Bool) {
    suspended = on
    if on {
      apply(core.stop())
    } else if isEnabled, let here = manager.location {
      // Das Auto steht nach der manuellen Fahrt woanders.
      park(at: here)
    }
  }

  func requestPermission() {
    wantsAlways = true
    switch manager.authorizationStatus {
    case .notDetermined: manager.requestWhenInUseAuthorization()
    case .authorizedWhenInUse: askAlways()
    default: wantsAlways = false
    }
  }

  var status: [String: Any] {
    let location: String
    switch manager.authorizationStatus {
    case .authorizedAlways: location = "always"
    case .authorizedWhenInUse: location = "whenInUse"
    case .notDetermined: location = "notDetermined"
    default: location = "denied"
    }
    return [
      "location": location,
      "precise": manager.accuracyAuthorization == .fullAccuracy,
      "driving": core.phase == .driving,
    ]
  }

  /// Fertige Fahrten mit Punkten [Breite, Länge, Genauigkeit, Tempo, Zeit in ms].
  func finishedTrips() -> [[String: Any]] {
    files("trip").map { url in
      let lines = (try? String(contentsOf: url, encoding: .utf8))?.split(separator: "\n") ?? []
      let points = lines.compactMap { line -> [Double]? in
        // Eine beim Abbruch halb geschriebene letzte Zeile fällt hier heraus.
        let values = line.split(separator: ",").compactMap { Double($0) }
        return values.count == 5 ? values : nil
      }
      return ["id": url.deletingPathExtension().lastPathComponent, "points": points]
    }
  }

  func discard(_ ids: [String]) {
    for url in files("trip") where ids.contains(url.deletingPathExtension().lastPathComponent) {
      try? FileManager.default.removeItem(at: url)
    }
  }

  /// Löscht alles Erfasste, auch eine gerade laufende Fahrt.
  func clear() {
    _ = core.stop()
    stopGps()
    try? file?.close()
    file = nil
    activeURL = nil
    for url in files("trip") + files("active") { try? FileManager.default.removeItem(at: url) }
  }

  // MARK: Ortung

  private func watch() {
    guard manager.authorizationStatus == .authorizedAlways else { return }
    manager.startMonitoringSignificantLocationChanges()
  }

  private func unwatch() {
    manager.stopMonitoringSignificantLocationChanges()
    for region in manager.monitoredRegions where region.identifier == Self.region {
      manager.stopMonitoring(for: region)
    }
  }

  private func park(at location: CLLocation) {
    guard isEnabled, location.horizontalAccuracy >= 0 else { return }
    let radius = max(120, min(location.horizontalAccuracy * 1.5, 500))
    let region = CLCircularRegion(
      center: location.coordinate, radius: radius, identifier: Self.region)
    region.notifyOnEntry = false
    manager.startMonitoring(for: region)
  }

  private func wake() {
    guard isEnabled, !suspended, core.phase == .idle,
      manager.authorizationStatus == .authorizedAlways
    else { return }
    core.wake(at: Date())
    manager.desiredAccuracy = kCLLocationAccuracyBest
    manager.distanceFilter = kCLDistanceFilterNone
    manager.activityType = .automotiveNavigation
    manager.pausesLocationUpdatesAutomatically = false
    manager.allowsBackgroundLocationUpdates = true
    manager.showsBackgroundLocationIndicator = true
    manager.startUpdatingLocation()
    timer?.invalidate()
    timer = Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { [weak self] _ in
      guard let self else { return }
      self.apply(self.core.tick(Date()))
    }
  }

  private func stopGps() {
    timer?.invalidate()
    timer = nil
    manager.stopUpdatingLocation()
    manager.allowsBackgroundLocationUpdates = false
  }

  func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
    guard isEnabled, !suspended else { return }
    if core.phase == .idle {
      guard let location = locations.last else { return }
      let parked =
        manager.monitoredRegions.first { $0.identifier == Self.region } as? CLCircularRegion
      guard let parked else { return park(at: location) }
      let center = CLLocation(latitude: parked.center.latitude, longitude: parked.center.longitude)
      // Grobe Funkzellenortung allein soll das GPS nicht einschalten.
      if location.distance(from: center) - location.horizontalAccuracy > parked.radius { wake() }
      return
    }
    for l in locations {
      apply(
        core.add(
          Fix(
            latitude: l.coordinate.latitude, longitude: l.coordinate.longitude,
            accuracy: l.horizontalAccuracy, speed: l.speed, at: l.timestamp)))
    }
  }

  func locationManager(_ manager: CLLocationManager, didExitRegion region: CLRegion) {
    if region.identifier == Self.region { wake() }
  }

  func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
    // Vorübergehend ohne Empfang. Der Takt beendet die Fahrt, falls es dauert.
  }

  func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
    switch manager.authorizationStatus {
    case .authorizedWhenInUse:
      if wantsAlways { askAlways() } else { apply(core.stop()) }
    case .authorizedAlways:
      wantsAlways = false
      if isEnabled { watch() }
    case .notDetermined:
      break
    default:
      wantsAlways = false
      apply(core.stop())
    }
  }

  private func askAlways() {
    wantsAlways = false
    manager.requestAlwaysAuthorization()
    // Löst die Abfrage für Bewegungsdaten aus. Ohne sie geht es auch, nur
    // schlechter bei schnellen Radfahrten.
    if CMMotionActivityManager.isActivityAvailable() {
      motion.queryActivityStarting(from: Date().addingTimeInterval(-60), to: Date(), to: .main) {
        _, _ in
      }
    }
  }

  // MARK: Dateien

  private func files(_ ext: String) -> [URL] {
    ((try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil))
      ?? []).filter { $0.pathExtension == ext }
  }

  private func apply(_ actions: [TripDetectorCore.Action]) {
    for action in actions {
      switch action {
      case .begin:
        let url = directory.appendingPathComponent("\(UUID().uuidString.lowercased()).active")
        FileManager.default.createFile(atPath: url.path, contents: nil)
        activeURL = url
        startedAt = nil
        file = try? FileHandle(forWritingTo: url)
      case .store(let f):
        startedAt = startedAt ?? f.at
        let ms = Int64(f.at.timeIntervalSince1970 * 1000)
        let line = "\(f.latitude),\(f.longitude),\(f.accuracy),\(f.speed),\(ms)\n"
        try? file?.write(contentsOf: Data(line.utf8))
      case .finish(let distance):
        try? file?.close()
        file = nil
        guard let url = activeURL else { break }
        activeURL = nil
        if distance < 500 {
          try? FileManager.default.removeItem(at: url)
        } else {
          finish(url, from: startedAt ?? Date())
        }
      case .sleep:
        stopGps()
        if let here = manager.location { park(at: here) }
      }
    }
  }

  /// Radfahrten aussortieren, dann bereitstellen und Bescheid geben.
  private func finish(_ url: URL, from start: Date) {
    let task = UIApplication.shared.beginBackgroundTask()
    let done = { (cycling: Bool) in
      // Inzwischen ausgeschaltet: Die Datei ist schon gelöscht.
      if !FileManager.default.fileExists(atPath: url.path) {
      } else if cycling {
        try? FileManager.default.removeItem(at: url)
      } else {
        self.complete(url)
        self.notify()
      }
      UIApplication.shared.endBackgroundTask(task)
    }
    guard CMMotionActivityManager.isActivityAvailable(),
      CMMotionActivityManager.authorizationStatus() == .authorized
    else { return done(false) }
    motion.queryActivityStarting(from: start, to: Date(), to: .main) { activities, _ in
      let sure = (activities ?? []).filter { $0.confidence != .low }
      done(sure.contains { $0.cycling } && !sure.contains { $0.automotive })
    }
  }

  private func complete(_ url: URL) {
    try? FileManager.default.moveItem(
      at: url, to: url.deletingPathExtension().appendingPathExtension("trip"))
  }

  private func notify() {
    let config = config
    guard config["notify"] as? Bool ?? false, let title = config["title"] as? String,
      let body = config["body"] as? String
    else { return }
    let content = UNMutableNotificationContent()
    content.title = title
    content.body = body
    content.sound = .default
    UNUserNotificationCenter.current().add(
      UNNotificationRequest(identifier: "detected-trip", content: content, trigger: nil))
  }
}
