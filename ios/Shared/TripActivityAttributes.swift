import ActivityKit
import Foundation

/// Laufende Fahrt auf Sperrbildschirm und Dynamic Island. Gehört zur App und
/// zur Widget-Erweiterung; beide müssen dieselbe Beschreibung verwenden.
@available(iOS 16.2, *)
struct TripActivityAttributes: ActivityAttributes {
  struct ContentState: Codable, Hashable {
    /// Fertig formatiert, z. B. „12,4 km“.
    var distance: String
    var status: String
    /// `false`, solange das Fahrzeug steht oder das GPS-Signal fehlt.
    var moving: Bool
  }

  var vehicle: String
  var startedAt: Date
}

enum SharedStore {
  static let group = "group.de.autobuddy.autobuddy"
  static let key = "widget"
}
