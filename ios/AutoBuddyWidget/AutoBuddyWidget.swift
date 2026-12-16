import ActivityKit
import SwiftUI
import WidgetKit

@main
struct AutoBuddyWidgets: WidgetBundle {
  var body: some Widget {
    CarWidget()
    TripLiveActivity()
  }
}

// MARK: - Daten

/// Von der App geschrieben (lib/features/surfaces). Texte sind bereits in der
/// App-Sprache formatiert.
struct CarData: Codable {
  struct Item: Codable {
    let title: String
    let due: String
    let symbol: String
    let status: String
    let dueAt: Double?
    let progress: Double?
  }
  let vehicle: String
  let odometer: String
  let unit: String
  let label: String
  let items: [Item]

  static func load() -> CarData? {
    guard let json = UserDefaults(suiteName: SharedStore.group)?.string(forKey: SharedStore.key)
    else { return nil }
    return try? JSONDecoder().decode(CarData.self, from: Data(json.utf8))
  }

  static let sample = CarData(
    vehicle: "VW Golf", odometer: "85.155", unit: "km", label: "",
    items: [
      Item(title: "TÜV", due: "07/2027", symbol: "checkmark.seal.fill", status: "ok", dueAt: nil, progress: 0.4),
      Item(title: "Service", due: "845 km", symbol: "wrench.and.screwdriver.fill", status: "soon", dueAt: nil, progress: 0.9),
    ])
}

extension CarData.Item {
  /// Die App rechnet nur, wenn sie läuft. Termine, die seitdem näher gerückt
  /// sind, stuft das Widget selbst hoch (Grenze wie in MaintenanceSchedule).
  func color(at now: Date) -> Color {
    var level = ["ok": 0, "soon": 1, "overdue": 2][status] ?? 0
    if let dueAt {
      let due = Calendar.current.startOfDay(for: Date(timeIntervalSince1970: dueAt / 1000))
      let today = Calendar.current.startOfDay(for: now)
      let days = Calendar.current.dateComponents([.day], from: today, to: due).day ?? 0
      level = max(level, days < 0 ? 2 : days <= 30 ? 1 : 0)
    }
    return [Color.green, .orange, .red][level]
  }
}

private let accent = Color(red: 0.30, green: 0.55, blue: 1)

private var emptyText: String {
  switch Locale.preferredLanguages.first?.prefix(2) {
  case "de": "Fahrzeug in AutoBuddy anlegen"
  case "tr": "AutoBuddy'de araç ekle"
  case "fr": "Ajoute un véhicule dans AutoBuddy"
  case "it": "Aggiungi un veicolo in AutoBuddy"
  case "es": "Añade un vehículo en AutoBuddy"
  default: "Add a vehicle in AutoBuddy"
  }
}

// MARK: - Widget

struct CarEntry: TimelineEntry {
  let date: Date
  let data: CarData?
}

struct CarProvider: TimelineProvider {
  func placeholder(in context: Context) -> CarEntry { CarEntry(date: .now, data: .sample) }

  func getSnapshot(in context: Context, completion: @escaping (CarEntry) -> Void) {
    completion(CarEntry(date: .now, data: CarData.load() ?? (context.isPreview ? .sample : nil)))
  }

  /// Ein Eintrag je Tag, damit sich die Ampelfarben auch ohne App ändern.
  func getTimeline(in context: Context, completion: @escaping (Timeline<CarEntry>) -> Void) {
    let data = CarData.load()
    let today = Calendar.current.startOfDay(for: .now)
    let entries =
      [CarEntry(date: .now, data: data)]
      + (1...7).compactMap { day in
        Calendar.current.date(byAdding: .day, value: day, to: today).map {
          CarEntry(date: $0, data: data)
        }
      }
    completion(Timeline(entries: entries, policy: .atEnd))
  }
}

struct CarWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: "CarWidget", provider: CarProvider()) { entry in
      CarWidgetRoot(entry: entry)
        .containerBackground(for: .widget) { widgetBackground }
    }
    .configurationDisplayName("AutoBuddy")
    .supportedFamilies([
      .systemSmall, .systemMedium, .accessoryRectangular, .accessoryCircular, .accessoryInline,
    ])
  }
}

private let widgetBackground = LinearGradient(
  colors: [Color(red: 0.10, green: 0.17, blue: 0.31), Color(red: 0.035, green: 0.043, blue: 0.06)],
  startPoint: .topTrailing, endPoint: .bottomLeading)

struct CarWidgetRoot: View {
  @Environment(\.widgetFamily) private var family
  let entry: CarEntry
  var body: some View { CarWidgetView(entry: entry, family: family) }
}

struct CarWidgetView: View {
  let entry: CarEntry
  let family: WidgetFamily

  var body: some View {
    if let data = entry.data {
      switch family {
      case .accessoryInline:
        Text("\(data.odometer) \(data.unit)")
      case .accessoryCircular:
        circular(data)
      case .accessoryRectangular:
        VStack(alignment: .leading, spacing: 1) {
          Text("\(data.odometer) \(data.unit)").font(.headline)
          if let item = data.items.first {
            Text(item.title).font(.caption).lineLimit(1)
            Text(item.due).font(.caption).foregroundStyle(.secondary).lineLimit(1)
          }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
      case .systemMedium:
        HStack(spacing: 16) {
          odometer(data)
          VStack(alignment: .leading, spacing: 12) {
            ForEach(Array(data.items.prefix(2).enumerated()), id: \.offset) { row($0.element) }
          }
          .frame(maxWidth: .infinity, alignment: .leading)
        }
      default:
        VStack(alignment: .leading, spacing: 8) {
          odometer(data)
          if let item = data.items.first { row(item) }
        }
      }
    } else if family == .accessoryCircular {
      Image(systemName: "car.fill")
    } else {
      VStack(spacing: 8) {
        if family == .systemSmall || family == .systemMedium {
          Image(systemName: "car.fill").font(.title).foregroundStyle(accent)
        }
        Text(emptyText).font(.caption).multilineTextAlignment(.center)
      }
      .foregroundStyle(.white)
    }
  }

  private func odometer(_ data: CarData) -> some View {
    VStack(alignment: .leading, spacing: 2) {
      Text(data.vehicle)
        .font(.caption.weight(.semibold)).foregroundStyle(accent).lineLimit(1)
      Spacer(minLength: 0)
      HStack(alignment: .firstTextBaseline, spacing: 4) {
        Text(data.odometer)
          .font(.system(size: 30, weight: .bold, design: .rounded)).monospacedDigit()
          .foregroundStyle(.white).minimumScaleFactor(0.5)
        Text(data.unit).font(.caption.weight(.semibold)).foregroundStyle(.white.opacity(0.6))
      }
      .lineLimit(1)
      Text(data.label).font(.caption2).foregroundStyle(.white.opacity(0.6)).lineLimit(1)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
  }

  private func row(_ item: CarData.Item) -> some View {
    let color = item.color(at: entry.date)
    return HStack(spacing: 8) {
      ZStack {
        Circle().stroke(color.opacity(0.25), lineWidth: 3)
        Circle().trim(from: 0, to: item.progress ?? 1)
          .stroke(color, style: StrokeStyle(lineWidth: 3, lineCap: .round))
          .rotationEffect(.degrees(-90))
        Image(systemName: item.symbol).font(.system(size: 11)).foregroundStyle(color)
      }
      .frame(width: 30, height: 30)
      VStack(alignment: .leading, spacing: 0) {
        Text(item.title).font(.caption.weight(.semibold)).foregroundStyle(.white)
        Text(item.due).font(.caption2).foregroundStyle(.white.opacity(0.7))
      }
      .lineLimit(1).minimumScaleFactor(0.8)
    }
  }

  @ViewBuilder private func circular(_ data: CarData) -> some View {
    if let item = data.items.first {
      Gauge(value: item.progress ?? 1) {
        Image(systemName: item.symbol)
      } currentValueLabel: {
        Image(systemName: item.symbol)
      }
      .gaugeStyle(.accessoryCircularCapacity)
    } else {
      Image(systemName: "car.fill")
    }
  }
}

// MARK: - Live-Aktivität

struct TripLiveActivity: Widget {
  var body: some WidgetConfiguration {
    ActivityConfiguration(for: TripActivityAttributes.self) { context in
      TripCard(
        vehicle: context.attributes.vehicle, startedAt: context.attributes.startedAt,
        state: context.state, isStale: context.isStale
      )
      .activityBackgroundTint(Color(red: 0.06, green: 0.09, blue: 0.15))
      .activitySystemActionForegroundColor(.white)
    } dynamicIsland: { context in
      DynamicIsland {
        DynamicIslandExpandedRegion(.leading) {
          Label(context.attributes.vehicle, systemImage: "car.fill")
            .font(.caption.weight(.semibold)).foregroundStyle(accent).lineLimit(1)
        }
        DynamicIslandExpandedRegion(.trailing) {
          TripTimer(startedAt: context.attributes.startedAt).font(.headline).frame(width: 72)
        }
        DynamicIslandExpandedRegion(.bottom) {
          HStack {
            Text(context.state.distance)
              .font(.system(size: 30, weight: .bold, design: .rounded)).monospacedDigit()
            Spacer()
            TripStatus(state: context.state, isStale: context.isStale)
          }
        }
      } compactLeading: {
        Image(systemName: "car.fill").foregroundStyle(context.state.moving ? accent : .orange)
      } compactTrailing: {
        Text(context.state.distance).monospacedDigit()
      } minimal: {
        Image(systemName: "car.fill").foregroundStyle(accent)
      }
    }
  }
}

struct TripCard: View {
  let vehicle: String
  let startedAt: Date
  let state: TripActivityAttributes.ContentState
  let isStale: Bool

  var body: some View {
    HStack(alignment: .center) {
      VStack(alignment: .leading, spacing: 4) {
        Label(vehicle, systemImage: "car.fill")
          .font(.caption.weight(.semibold)).foregroundStyle(accent)
        Text(state.distance)
          .font(.system(size: 34, weight: .bold, design: .rounded)).monospacedDigit()
        TripStatus(state: state, isStale: isStale)
      }
      .lineLimit(1)
      Spacer()
      TripTimer(startedAt: startedAt).font(.title2.weight(.semibold)).frame(width: 96)
    }
    .padding(16)
    .foregroundStyle(.white)
  }
}

struct TripTimer: View {
  let startedAt: Date
  var body: some View {
    Text(startedAt, style: .timer).monospacedDigit().multilineTextAlignment(.trailing)
  }
}

struct TripStatus: View {
  let state: TripActivityAttributes.ContentState
  let isStale: Bool
  var body: some View {
    Label(
      state.status,
      systemImage: state.moving && !isStale ? "location.fill" : "pause.circle.fill"
    )
    .font(.caption).foregroundStyle(isStale ? .orange : .white.opacity(0.7))
  }
}
