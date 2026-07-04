import SwiftUI

#if canImport(WidgetKit)
import WidgetKit

@available(macOS 13.0, *)
struct AspenWeatherWidgetEntry: TimelineEntry {
    let date: Date
    let snapshot: WeatherWidgetSnapshot
}

@available(macOS 13.0, *)
struct AspenWeatherWidgetProvider: TimelineProvider {
    let type: WeatherWidgetType

    func placeholder(in context: Context) -> AspenWeatherWidgetEntry {
        AspenWeatherWidgetEntry(date: Date(), snapshot: WeatherWidgetSnapshotProvider.loadCachedSnapshot(type: type))
    }

    func getSnapshot(in context: Context, completion: @escaping (AspenWeatherWidgetEntry) -> Void) {
        completion(AspenWeatherWidgetEntry(date: Date(), snapshot: WeatherWidgetSnapshotProvider.loadCachedSnapshot(type: type)))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<AspenWeatherWidgetEntry>) -> Void) {
        let entry = AspenWeatherWidgetEntry(date: Date(), snapshot: WeatherWidgetSnapshotProvider.loadCachedSnapshot(type: type))
        let nextRefresh = Calendar.current.date(byAdding: .minute, value: 15, to: Date()) ?? Date().addingTimeInterval(900)
        completion(Timeline(entries: [entry], policy: .after(nextRefresh)))
    }
}

@available(macOS 13.0, *)
struct AspenWeatherWidgetEntryView: View {
    let entry: AspenWeatherWidgetEntry

    var body: some View {
        AspenWeatherWidgetCard(snapshot: entry.snapshot)
            .widgetURL(URL(string: entry.snapshot.deepLinkDestination.rawValue))
    }
}

@available(macOS 13.0, *)
struct AspenWeatherCurrentWidget: Widget {
    let kind = "AspenWeatherCurrentWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: AspenWeatherWidgetProvider(type: .currentWeather)) { entry in
            AspenWeatherWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("Current Weather")
        .description("Temperature, condition, high/low, location, last update, and alert badge from Aspen Weather cache.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

@available(macOS 13.0, *)
struct AspenWeatherBriefingWidget: Widget {
    let kind = "AspenWeatherBriefingWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: AspenWeatherWidgetProvider(type: .dailyBriefing)) { entry in
            AspenWeatherWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("Daily Briefing")
        .description("Plain-English briefing, main concern, best window, and tonight preview from cached forecast intelligence.")
        .supportedFamilies([.systemMedium, .systemLarge])
    }
}

@available(macOS 13.0, *)
struct AspenWeatherMiniRadarWidget: Widget {
    let kind = "AspenWeatherMiniRadarWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: AspenWeatherWidgetProvider(type: .miniRadar)) { entry in
            AspenWeatherWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("Mini Radar")
        .description("Latest cached radar timestamp and rain-approaching status with a deep link to Radar.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

@available(macOS 13.0, *)
struct AspenWeatherAlertsWidget: Widget {
    let kind = "AspenWeatherAlertsWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: AspenWeatherWidgetProvider(type: .severeAlerts)) { entry in
            AspenWeatherWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("Severe Alerts")
        .description("Active NWS alert count and highest alert summary from cached weather data.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

@available(macOS 13.0, *)
struct AspenWeatherRainSnowMemoryWidget: Widget {
    let kind = "AspenWeatherRainSnowMemoryWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: AspenWeatherWidgetProvider(type: .rainSnowMemory)) { entry in
            AspenWeatherWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("Rain/Snow Memory")
        .description("Last rain, last snow, weekly rain, monthly rain, and seasonal snow from local memory.")
        .supportedFamilies([.systemMedium, .systemLarge])
    }
}

@available(macOS 13.0, *)
struct AspenWeatherFeelsLikeWidget: Widget {
    let kind = "AspenWeatherFeelsLikeWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: AspenWeatherWidgetProvider(type: .feelsLike)) { entry in
            AspenWeatherWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("Feels Like")
        .description("Actual, feels-like, comfort reason, and heat/cold risk from cached current weather.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

@available(macOS 13.0, *)
struct AspenWeatherBestTimeWidget: Widget {
    let kind = "AspenWeatherBestTimeWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: AspenWeatherWidgetProvider(type: .bestTimeToday)) { entry in
            AspenWeatherWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("Best Time Today")
        .description("Best outdoor window, worst weather window, and activity concern from cached planning scores.")
        .supportedFamilies([.systemMedium, .systemLarge])
    }
}

@available(macOS 13.0, *)
struct AspenWeatherWidgetCard: View {
    let snapshot: WeatherWidgetSnapshot

    var body: some View {
        ZStack(alignment: .topLeading) {
            LinearGradient(colors: widgetGradient(snapshot.backgroundCondition), startPoint: .topLeading, endPoint: .bottomTrailing)
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Image(systemName: snapshot.iconName)
                        .font(.title3)
                    Text(snapshot.title)
                        .font(.headline)
                        .lineLimit(1)
                    Spacer()
                    if let badge = snapshot.alertBadge {
                        Text(badge)
                            .font(.caption.weight(.bold))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(.orange.opacity(0.28), in: Capsule())
                    }
                }
                Spacer(minLength: 2)
                Text(snapshot.primaryValue)
                    .font(.title.weight(.bold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.65)
                Text(snapshot.secondaryValue)
                    .font(.caption.weight(.semibold))
                    .lineLimit(2)
                Text(snapshot.summary)
                    .font(.caption2)
                    .lineLimit(3)
                    .foregroundStyle(.secondary)
                Text(snapshot.isCached ? "Cached - \(WeatherFormatters.age(snapshot.generatedAt))" : WeatherFormatters.age(snapshot.generatedAt))
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
            .padding(12)
        }
    }

    private func widgetGradient(_ scene: WeatherSceneType) -> [Color] {
        switch scene {
        case .rain, .heavyRain, .thunderstorm: return [.blue.opacity(0.35), .indigo.opacity(0.22)]
        case .snow, .heavySnow, .extremeCold: return [.cyan.opacity(0.30), .white.opacity(0.18)]
        case .hazeSmoke, .extremeHeat, .sunset: return [.orange.opacity(0.30), .red.opacity(0.16)]
        case .nightClear, .nightCloudy: return [.indigo.opacity(0.35), .black.opacity(0.16)]
        case .unavailable: return [.gray.opacity(0.25), .secondary.opacity(0.12)]
        default: return [.blue.opacity(0.24), .teal.opacity(0.16)]
        }
    }
}
#endif
