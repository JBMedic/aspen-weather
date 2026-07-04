import AppKit
import SwiftUI

struct MenuBarWeatherMenuLabel: View {
    @EnvironmentObject private var store: WeatherStore

    var body: some View {
        Label {
            Text(MenuBarWeatherService.displayText(for: store.menuBarWeatherState, settings: store.desktopPresenceSettings))
        } icon: {
            Image(systemName: store.menuBarWeatherState.iconName)
                .foregroundStyle(menuBarTint)
        }
    }

    private var menuBarTint: Color {
        let score = store.menuBarWeatherState.threatScore ?? 0
        if store.menuBarWeatherState.alertCount > 0 || score >= 70 { return .red }
        if store.menuBarWeatherState.rainSoon || store.menuBarWeatherState.snowSoon || score >= 45 { return .orange }
        return .primary
    }
}

struct MenuBarWeatherPopover: View {
    @EnvironmentObject private var store: WeatherStore
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            PresenceHeader(title: store.primaryLocationName, subtitle: "Updated \(WeatherFormatters.age(store.snapshot?.fetchedAt))", symbol: store.menuBarWeatherState.iconName, tint: presenceTint(score: store.menuBarWeatherState.threatScore ?? 0, alertCount: store.menuBarWeatherState.alertCount))

            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text(WeatherFormatters.temperature(store.menuBarWeatherState.displayTemperature))
                    .font(.system(size: 46, weight: .bold, design: .rounded))
                VStack(alignment: .leading, spacing: 3) {
                    Text(store.menuBarWeatherState.condition)
                        .font(.headline)
                    Text("Feels \(WeatherFormatters.temperature(store.menuBarWeatherState.feelsLikeTemperature))")
                        .foregroundStyle(.secondary)
                }
            }

            if let today = store.daily.first {
                PresenceMetricRow(label: "High / Low", value: "\(WeatherFormatters.temperature(today.highF)) / \(WeatherFormatters.temperature(today.lowF))")
            }
            PresenceMetricRow(label: "Threat", value: "\(store.threatScore.level) \(store.threatScore.score)")
            PresenceMetricRow(label: "Comfort", value: store.feelsLikeBreakdown.map { "\($0.comfortScore.label) \($0.comfortScore.score)" } ?? "Unavailable")

            MenuBarAlertSummaryView()
            MenuBarMiniRadarView()

            if let memory = store.weatherMemorySummary {
                HStack(spacing: 8) {
                    MiniMemoryCard(title: "Last Rain", value: memory.daysSinceRain.map { "\($0)d ago" } ?? "Unavailable", detail: WeatherFormatters.inches(memory.lastRainAmount), tint: .blue)
                    MiniMemoryCard(title: "Last Snow", value: memory.daysSinceSnow.map { "\($0)d ago" } ?? "Unavailable", detail: WeatherFormatters.inches(memory.lastSnowAmount), tint: .cyan)
                }
            }

            Divider()

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 96), spacing: 8)], spacing: 8) {
                PresenceRouteButton("Today", "sun.max.fill", .today)
                PresenceRouteButton("Radar", "map.fill", .radar)
                PresenceRouteButton("Alerts", "exclamationmark.triangle.fill", .alerts)
                PresenceRouteButton("Feels", "thermometer.sun.fill", .feelsLike)
                Button {
                    openWindow(id: "quick-glance")
                } label: {
                    Label("Glance", systemImage: "macwindow")
                }
                Button {
                    Task { await store.refresh(reason: "menu-bar") }
                } label: {
                    Label("Refresh", systemImage: "arrow.clockwise")
                }
            }
            .buttonStyle(.bordered)
        }
        .padding(16)
        .frame(width: 420)
        .background(.regularMaterial)
    }
}

struct MenuBarMiniRadarView: View {
    @EnvironmentObject private var store: WeatherStore

    var body: some View {
        PresencePanel(title: "Mini Radar", symbol: "map.fill", tint: .blue) {
            if let frame = store.selectedRadarFrame {
                PresenceMetricRow(label: "Frame", value: WeatherFormatters.shortTime(frame.timestamp))
                PresenceMetricRow(label: "Source", value: frame.attribution)
                Text(store.radarMotionEstimate?.explanation ?? "Radar motion estimate unavailable.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(3)
            } else {
                Text("Radar preview unavailable until RainViewer frames load.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

struct MenuBarAlertSummaryView: View {
    @EnvironmentObject private var store: WeatherStore

    var body: some View {
        PresencePanel(title: "Alerts", symbol: "exclamationmark.triangle.fill", tint: store.alerts.isEmpty ? .green : .orange) {
            if let alert = store.alerts.first {
                PresenceMetricRow(label: "\(store.alerts.count) active", value: alert.event)
                Text(alert.headline)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            } else {
                Text("No active NWS alerts loaded.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

struct WidgetCurrentWeatherView: View {
    let snapshot: WeatherWidgetSnapshot
    var body: some View { WeatherWidgetSnapshotCard(snapshot: snapshot) }
}

struct WidgetDailyBriefingView: View {
    let snapshot: WeatherWidgetSnapshot
    var body: some View { WeatherWidgetSnapshotCard(snapshot: snapshot) }
}

struct WidgetMiniRadarView: View {
    let snapshot: WeatherWidgetSnapshot
    var body: some View { WeatherWidgetSnapshotCard(snapshot: snapshot) }
}

struct WidgetSevereAlertsView: View {
    let snapshot: WeatherWidgetSnapshot
    var body: some View { WeatherWidgetSnapshotCard(snapshot: snapshot) }
}

struct WidgetRainSnowMemoryView: View {
    let snapshot: WeatherWidgetSnapshot
    var body: some View { WeatherWidgetSnapshotCard(snapshot: snapshot) }
}

struct WidgetFeelsLikeView: View {
    let snapshot: WeatherWidgetSnapshot
    var body: some View { WeatherWidgetSnapshotCard(snapshot: snapshot) }
}

struct WidgetBestTimeView: View {
    let snapshot: WeatherWidgetSnapshot
    var body: some View { WeatherWidgetSnapshotCard(snapshot: snapshot) }
}

struct CinematicWeatherHeroView: View {
    @EnvironmentObject private var store: WeatherStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            WeatherSceneBackgroundView(state: effectiveScene)
                .frame(minHeight: 360)
                .clipShape(RoundedRectangle(cornerRadius: 8))

            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(store.primaryLocationName)
                            .font(.headline)
                            .foregroundStyle(.white.opacity(0.86))
                        Text(WeatherFormatters.temperature(store.current?.temperatureF))
                            .font(.system(size: 78, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                        Text("\(WeatherFormatters.weatherCode(store.current?.weatherCode)) - feels \(WeatherFormatters.temperature(store.current?.apparentTemperatureF ?? store.current?.temperatureF))")
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(.white.opacity(0.92))
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 8) {
                        PresenceBadge(text: store.threatScore.level, tint: presenceTint(score: store.threatScore.score, alertCount: store.alerts.count))
                        if store.alerts.isEmpty {
                            PresenceBadge(text: "No active alerts", tint: .green)
                        } else {
                            PresenceBadge(text: "\(store.alerts.count) alert\(store.alerts.count == 1 ? "" : "s")", tint: .orange)
                        }
                    }
                }
                Text(heroExplanation)
                    .font(.title3)
                    .foregroundStyle(.white.opacity(0.92))
                    .fixedSize(horizontal: false, vertical: true)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 190), spacing: 10)], spacing: 10) {
                    HeroChip(title: "Main concern", value: store.weatherBriefing?.mainConcern ?? store.threatScore.explanation)
                    HeroChip(title: "Best time", value: bestWindowText)
                    HeroChip(title: "Rain/snow soon", value: rainSnowText)
                    HeroChip(title: "Updated", value: WeatherFormatters.age(store.snapshot?.fetchedAt))
                    HeroChip(title: "Source", value: store.current?.source ?? "No source")
                }
            }
            .padding(24)
            .background(
                LinearGradient(colors: [.black.opacity(0.55), .black.opacity(0.20), .clear], startPoint: .bottom, endPoint: .top)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
            )
        }
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Color.white.opacity(0.14)))
    }

    private var effectiveScene: WeatherSceneState {
        var state = store.weatherSceneState
        if reduceMotion {
            state.reduceMotionEnabled = true
            state.animationIntensity = 0
        }
        return state
    }

    private var heroExplanation: String {
        if let feels = store.feelsLikeBreakdown {
            return feels.mainReason
        }
        if let briefing = store.weatherBriefing {
            return briefing.summary
        }
        return "Load live weather to build the cinematic weather scene."
    }

    private var bestWindowText: String {
        guard let best = store.planningWindows.first(where: { $0.activityType == .overall }) else { return "Unavailable" }
        return WeatherWidgetSnapshotProvider.windowTextForJournal(best)
    }

    private var rainSnowText: String {
        if store.menuBarWeatherState.snowSoon { return "Snow signal nearby" }
        if store.menuBarWeatherState.rainSoon { return "Rain signal nearby" }
        return "No near-term signal"
    }
}

struct WeatherSceneBackgroundView: View {
    let state: WeatherSceneState
    @State private var phase = false

    var body: some View {
        ZStack {
            LinearGradient(colors: gradientColors, startPoint: .topLeading, endPoint: .bottomTrailing)
            sunOrMoon
            cloudLayer
            if state.sceneType == .rain || state.sceneType == .heavyRain || state.sceneType == .thunderstorm {
                RainSceneView(intensity: state.animationIntensity, reduceMotion: state.reduceMotionEnabled)
            }
            if state.sceneType == .snow || state.sceneType == .heavySnow {
                SnowSceneView(intensity: state.animationIntensity, reduceMotion: state.reduceMotionEnabled)
            }
            if state.sceneType == .fog {
                FogSceneView(reduceMotion: state.reduceMotionEnabled)
            }
            if state.sceneType == .thunderstorm {
                ThunderstormSceneView(reduceMotion: state.reduceMotionEnabled)
            }
            if state.sceneType == .hazeSmoke {
                HazeSceneView(reduceMotion: state.reduceMotionEnabled)
            }
            if state.sceneType == .windy {
                WindSceneView(intensity: state.animationIntensity, reduceMotion: state.reduceMotionEnabled)
            }
            vignette
        }
        .onAppear {
            guard !state.reduceMotionEnabled else { return }
            withAnimation(.easeInOut(duration: 9).repeatForever(autoreverses: true)) {
                phase = true
            }
        }
    }

    private var gradientColors: [Color] {
        switch state.sceneType {
        case .clearDay: return [.cyan, .blue, .indigo]
        case .partlyCloudy: return [.teal, .blue, .gray]
        case .cloudy: return [.gray, .blue.opacity(0.55), .secondary]
        case .rain, .heavyRain, .thunderstorm: return [.indigo, .blue.opacity(0.65), .black.opacity(0.7)]
        case .snow, .heavySnow, .extremeCold: return [.cyan.opacity(0.8), .blue.opacity(0.55), .white.opacity(0.7)]
        case .fog, .hazeSmoke: return [.gray, .secondary, .brown.opacity(0.35)]
        case .windy: return [.mint, .blue.opacity(0.65), .gray]
        case .sunrise: return [.orange, .pink, .blue]
        case .sunset, .extremeHeat: return [.red, .orange, .purple]
        case .nightClear, .nightCloudy: return [.black, .indigo, .blue.opacity(0.45)]
        case .unavailable: return [.gray, .secondary]
        }
    }

    private var sunOrMoon: some View {
        Circle()
            .fill((state.timeOfDay == "night" ? Color.white : Color.yellow).opacity(0.75))
            .frame(width: 120, height: 120)
            .blur(radius: 8)
            .offset(x: phase ? 130 : 90, y: phase ? -85 : -70)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private var cloudLayer: some View {
        ZStack {
            ForEach(0..<4, id: \.self) { index in
                Capsule()
                    .fill(Color.white.opacity(state.sceneType == .nightClear || state.sceneType == .clearDay ? 0.12 : 0.24))
                    .frame(width: CGFloat(180 + index * 46), height: CGFloat(42 + index * 6))
                    .blur(radius: 10)
                    .offset(x: phase ? CGFloat(index * 82) : CGFloat(index * 52 - 30), y: CGFloat(index * 32 - 40))
            }
        }
    }

    private var vignette: some View {
        LinearGradient(colors: [.clear, .black.opacity(0.42)], startPoint: .top, endPoint: .bottom)
    }
}

struct RainSceneView: View {
    let intensity: Double
    let reduceMotion: Bool
    @State private var phase = false

    var body: some View {
        GeometryReader { geometry in
            ForEach(0..<28, id: \.self) { index in
                Rectangle()
                    .fill(Color.white.opacity(0.26 + intensity * 0.2))
                    .frame(width: 2, height: 34)
                    .rotationEffect(.degrees(12))
                    .offset(x: CGFloat(index) * geometry.size.width / 28, y: reduceMotion ? CGFloat(index % 9) * 34 : (phase ? geometry.size.height + CGFloat(index * 7) : -80 - CGFloat(index * 13)))
            }
        }
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.linear(duration: max(1.2, 2.8 - intensity)).repeatForever(autoreverses: false)) {
                phase = true
            }
        }
    }
}

struct SnowSceneView: View {
    let intensity: Double
    let reduceMotion: Bool
    @State private var phase = false

    var body: some View {
        GeometryReader { geometry in
            ForEach(0..<36, id: \.self) { index in
                Circle()
                    .fill(Color.white.opacity(0.35))
                    .frame(width: CGFloat(4 + index % 5), height: CGFloat(4 + index % 5))
                    .offset(x: CGFloat((index * 37) % 320) / 320 * geometry.size.width + (phase ? CGFloat(index % 4) * 14 : 0), y: reduceMotion ? CGFloat((index * 29) % 220) : (phase ? geometry.size.height + CGFloat(index * 5) : -60 - CGFloat(index * 8)))
            }
        }
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.linear(duration: max(4, 7 - intensity * 2)).repeatForever(autoreverses: false)) {
                phase = true
            }
        }
    }
}

struct FogSceneView: View {
    let reduceMotion: Bool
    @State private var phase = false

    var body: some View {
        VStack(spacing: 24) {
            ForEach(0..<6, id: \.self) { index in
                Capsule()
                    .fill(Color.white.opacity(0.16))
                    .frame(height: 28)
                    .blur(radius: 10)
                    .offset(x: reduceMotion ? 0 : (phase ? 46 : -46), y: CGFloat(index * 18))
            }
        }
        .padding(.horizontal, -80)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 10).repeatForever(autoreverses: true)) {
                phase = true
            }
        }
    }
}

struct ThunderstormSceneView: View {
    let reduceMotion: Bool
    @State private var flash = false

    var body: some View {
        Color.white.opacity(flash ? 0.18 : 0)
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.easeInOut(duration: 2.8).repeatForever(autoreverses: true)) {
                    flash = true
                }
            }
    }
}

struct HazeSceneView: View {
    let reduceMotion: Bool

    var body: some View {
        RadialGradient(colors: [.yellow.opacity(0.22), .orange.opacity(0.16), .clear], center: .center, startRadius: 40, endRadius: 420)
            .blur(radius: reduceMotion ? 18 : 28)
    }
}

struct WindSceneView: View {
    let intensity: Double
    let reduceMotion: Bool
    @State private var phase = false

    var body: some View {
        VStack(spacing: 24) {
            ForEach(0..<7, id: \.self) { index in
                Capsule()
                    .fill(Color.white.opacity(0.20))
                    .frame(width: CGFloat(140 + index * 38), height: 4)
                    .offset(x: reduceMotion ? 0 : (phase ? 90 : -90))
            }
        }
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: max(2.0, 5 - intensity * 2)).repeatForever(autoreverses: true)) {
                phase = true
            }
        }
    }
}

struct DesktopPresenceTodayGrid: View {
    @EnvironmentObject private var store: WeatherStore
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 300), spacing: 14)], spacing: 14) {
            PresencePanel(title: "Menu Bar Status", symbol: "menubar.rectangle", tint: .blue) {
                Toggle("Enable menu bar weather", isOn: $store.desktopPresenceSettings.menuBarEnabled)
                PresenceMetricRow(label: "Current label", value: MenuBarWeatherService.displayText(for: store.menuBarWeatherState, settings: store.desktopPresenceSettings))
                Button("Save Presence Settings") { store.saveDesktopPresenceSettings() }
            }
            PresencePanel(title: "Widget Preview", symbol: "rectangle.grid.2x2.fill", tint: .purple) {
                if store.widgetSnapshots.isEmpty {
                    Text("Widget snapshots will appear after the next refresh.")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(store.widgetSnapshots.prefix(3)) { snapshot in
                        WeatherWidgetSnapshotCard(snapshot: snapshot)
                    }
                    Text("WidgetKit source definitions read these cached snapshots; installable widget extension packaging requires an Xcode app-extension target.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            PresencePanel(title: "Weather Replay", symbol: "play.rectangle.fill", tint: .orange) {
                if let event = store.weatherReplayEvents.first {
                    Text(event.title)
                        .font(.headline)
                    Text(event.summary)
                        .foregroundStyle(.secondary)
                        .lineLimit(4)
                } else {
                    Text("Replay data unavailable until weather memory, alerts, or radar frames exist.")
                        .foregroundStyle(.secondary)
                }
                Button("Open Weather Replay") { store.route(.replay) }
            }
            PresencePanel(title: "Weather Journal", symbol: "book.pages.fill", tint: .green) {
                if let entry = store.weatherJournalEntries.first {
                    Text(entry.isPreliminary ? "Today’s draft" : WeatherFormatters.fullDate(entry.date))
                        .font(.headline)
                    Text(entry.summary)
                        .foregroundStyle(.secondary)
                        .lineLimit(4)
                } else {
                    Text("Journal entries are created after a weather snapshot loads.")
                        .foregroundStyle(.secondary)
                }
                Button("Open Journal") { store.route(.journal) }
            }
            PresencePanel(title: "Quick Glance", symbol: "macwindow", tint: .teal) {
                Toggle("Enable Quick Glance", isOn: $store.desktopPresenceSettings.quickGlanceEnabled)
                PresenceMetricRow(label: "Mode", value: store.desktopPresenceSettings.quickGlanceDefaultMode.title)
                Button("Open Quick Glance") { openWindow(id: "quick-glance") }
            }
        }
    }
}

struct WeatherReplayPage: View {
    @EnvironmentObject private var store: WeatherStore

    var body: some View {
        PresencePageShell(title: "Weather Replay", subtitle: "Replay actual known rain, snow, alerts, wind, heat, cold, and radar context without inventing event data.", symbol: "play.rectangle.fill") {
            PresencePanel(title: "Event Picker", symbol: "list.bullet", tint: .blue) {
                if store.weatherReplayEvents.isEmpty {
                    Text("Replay data unavailable. Load weather memory, alert, and radar data first.")
                        .foregroundStyle(.secondary)
                } else {
                    Picker("Replay Event", selection: Binding(get: {
                        store.selectedWeatherReplayEventID ?? store.weatherReplayEvents.first?.id
                    }, set: { store.selectedWeatherReplayEventID = $0 })) {
                        ForEach(store.weatherReplayEvents) { event in
                            Text(event.eventType.title).tag(Optional(event.id))
                        }
                    }
                    .pickerStyle(.segmented)
                }
            }
            if let event = store.selectedWeatherReplayEvent {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 330), spacing: 14)], spacing: 14) {
                    PresencePanel(title: "Event Summary", symbol: "text.bubble.fill", tint: .orange) {
                        Text(event.title)
                            .font(.title3.weight(.semibold))
                        Text(event.summary)
                            .foregroundStyle(.secondary)
                        PresenceMetricRow(label: "Confidence", value: event.confidence)
                        PresenceMetricRow(label: "Source", value: event.source)
                    }
                    WeatherReplayStatsView(event: event)
                }
                WeatherReplayTimelineView(event: event)
                WeatherReplayMapView(event: event)
            }
        }
    }
}

struct WeatherReplayTimelineView: View {
    let event: WeatherReplayEvent

    var body: some View {
        PresencePanel(title: "Replay Timeline", symbol: "clock.arrow.circlepath", tint: .purple) {
            ReplayTimelineRow(title: "Start", time: event.startTime, detail: "Event start from provider/cached record.")
            ReplayTimelineRow(title: "Peak", time: event.peakTime, detail: "Peak signal from daily/hourly/alert data.")
            ReplayTimelineRow(title: "End", time: event.endTime, detail: "Event end if the provider supplied one.")
            if !event.alertIds.isEmpty {
                PresenceBadge(text: "\(event.alertIds.count) alert reference\(event.alertIds.count == 1 ? "" : "s")", tint: .orange)
            }
            if event.radarFrameIds.isEmpty {
                Text("Radar unavailable for this replay; timeline-only replay is shown.")
                    .font(.caption)
                    .foregroundStyle(.orange)
            }
        }
    }
}

struct WeatherReplayMapView: View {
    @EnvironmentObject private var store: WeatherStore
    let event: WeatherReplayEvent

    var body: some View {
        PresencePanel(title: "Replay Map", symbol: "map.fill", tint: .blue) {
            if event.radarFrameIds.isEmpty || store.selectedRadarFrame == nil {
                Text("Radar frames are unavailable for this replay. The app is not inventing radar history.")
                    .foregroundStyle(.secondary)
            } else {
                RadarMapView(
                    centerLocation: store.selectedLocation ?? store.snapshot?.location,
                    savedLocations: store.savedLocations,
                    risks: store.savedLocationRisks,
                    selectedFrame: store.selectedRadarFrame,
                    radarOpacity: store.radarSettings.defaultRadarOpacity,
                    radarLayerEnabled: store.radarLayerEnabled,
                    savedLocationsEnabled: true,
                    currentLocationEnabled: true,
                    alertLayerEnabled: store.alertLayerEnabled,
                    alertPolygons: store.alertPolygons,
                    terrainEnabled: false
                )
                .frame(minHeight: 360)
                .clipShape(RoundedRectangle(cornerRadius: 8))
                Text("Frame \(WeatherFormatters.shortTime(store.selectedRadarFrame?.timestamp))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

struct WeatherReplayStatsView: View {
    let event: WeatherReplayEvent

    var body: some View {
        PresencePanel(title: "Event Stats", symbol: "chart.bar.fill", tint: .green) {
            PresenceMetricRow(label: "Rain", value: WeatherFormatters.inches(event.totalRain))
            PresenceMetricRow(label: "Snow", value: WeatherFormatters.inches(event.totalSnow))
            PresenceMetricRow(label: "Peak wind", value: WeatherFormatters.wind(event.peakWind))
            PresenceMetricRow(label: "High / Low", value: "\(WeatherFormatters.temperature(event.highTemperature)) / \(WeatherFormatters.temperature(event.lowTemperature))")
            PresenceMetricRow(label: "Max feels-like", value: WeatherFormatters.temperature(event.maxFeelsLike))
            PresenceMetricRow(label: "Min wind chill", value: WeatherFormatters.temperature(event.minWindChill))
            PresenceMetricRow(label: "Radar frames", value: "\(event.radarFrameIds.count)")
        }
    }
}

struct WeatherJournalPage: View {
    @EnvironmentObject private var store: WeatherStore

    var body: some View {
        PresencePageShell(title: "Weather Journal", subtitle: "Automatic daily logs for each saved location, labeled preliminary/cached when appropriate.", symbol: "book.pages.fill") {
            WeatherJournalSearchView()
            WeatherJournalMonthlySummaryView()
            HStack {
                Button("Export CSV") { store.exportJournal(format: "csv") }
                Button("Export JSON") { store.exportJournal(format: "json") }
                Button("Export Markdown") { store.exportJournal(format: "md") }
                if let url = store.lastJournalExportURL {
                    Text(url.lastPathComponent)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            if store.filteredWeatherJournalEntries.isEmpty {
                PresencePanel(tint: .orange) {
                    Text("No journal entries match the current filters.")
                        .foregroundStyle(.secondary)
                }
            } else {
                LazyVStack(spacing: 12) {
                    ForEach(store.filteredWeatherJournalEntries) { entry in
                        WeatherJournalEntryCard(entry: entry)
                    }
                }
            }
        }
    }
}

struct WeatherJournalEntryCard: View {
    let entry: WeatherJournalEntry

    var body: some View {
        PresencePanel(title: WeatherFormatters.fullDate(entry.date), symbol: entry.isPreliminary ? "pencil.and.outline" : "checkmark.seal.fill", tint: entry.alertCount > 0 ? .orange : .green) {
            Text(entry.summary)
                .font(.callout)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 160), spacing: 10)], spacing: 10) {
                PresenceMetricRow(label: "High / Low", value: "\(WeatherFormatters.temperature(entry.highTemperature)) / \(WeatherFormatters.temperature(entry.lowTemperature))")
                PresenceMetricRow(label: "Feels", value: "\(WeatherFormatters.temperature(entry.maxFeelsLike)) / \(WeatherFormatters.temperature(entry.minFeelsLike))")
                PresenceMetricRow(label: "Rain", value: WeatherFormatters.inches(entry.rainTotal))
                PresenceMetricRow(label: "Snow", value: WeatherFormatters.inches(entry.snowTotal))
                PresenceMetricRow(label: "Wind", value: WeatherFormatters.wind(entry.maxWind))
                PresenceMetricRow(label: "Alerts", value: "\(entry.alertCount)")
            }
            Text(entry.memoryNote)
                .font(.caption)
                .foregroundStyle(.secondary)
            HStack {
                PresenceBadge(text: entry.isPreliminary ? "Preliminary" : "Finalized", tint: entry.isPreliminary ? .orange : .green)
                if entry.isCached {
                    PresenceBadge(text: "Cached", tint: .blue)
                }
                Text(entry.source.isEmpty ? "Source unavailable" : entry.source)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
        }
    }
}

struct WeatherJournalSearchView: View {
    @EnvironmentObject private var store: WeatherStore

    var body: some View {
        PresencePanel(title: "Search And Filters", symbol: "magnifyingglass", tint: .blue) {
            TextField("Search journal", text: $store.weatherJournalSearchQuery)
                .textFieldStyle(.roundedBorder)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 130), spacing: 8)], spacing: 8) {
                Toggle("Rain", isOn: $store.weatherJournalFilters.rainDays)
                Toggle("Snow", isOn: $store.weatherJournalFilters.snowDays)
                Toggle("Alerts", isOn: $store.weatherJournalFilters.alertDays)
                Toggle("Hot", isOn: $store.weatherJournalFilters.hotDays)
                Toggle("Cold", isOn: $store.weatherJournalFilters.coldDays)
                Toggle("Poor AQI", isOn: $store.weatherJournalFilters.poorAQIDays)
                Toggle("Windy", isOn: $store.weatherJournalFilters.windyDays)
            }
        }
    }
}

struct WeatherJournalMonthlySummaryView: View {
    @EnvironmentObject private var store: WeatherStore

    var body: some View {
        PresencePanel(title: "Monthly Summary", symbol: "calendar", tint: .purple) {
            Text(WeatherJournalService.monthlySummary(entries: store.filteredWeatherJournalEntries))
                .foregroundStyle(.secondary)
        }
    }
}

struct QuickGlanceWindowView: View {
    @EnvironmentObject private var store: WeatherStore

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Image(systemName: store.menuBarWeatherState.iconName)
                    .font(.title2)
                    .foregroundStyle(.tint)
                VStack(alignment: .leading) {
                    Text(store.primaryLocationName)
                        .font(.headline)
                    Text(WeatherFormatters.age(store.quickGlanceState.lastUpdated))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button {
                    store.route(.today)
                } label: {
                    Image(systemName: "arrow.up.right.square.fill")
                }
            }
            Text(WeatherFormatters.temperature(store.quickGlanceState.currentTemperature))
                .font(.system(size: 54, weight: .bold, design: .rounded))
            Text("\(store.quickGlanceState.condition), feels \(WeatherFormatters.temperature(store.quickGlanceState.feelsLikeTemperature))")
                .foregroundStyle(.secondary)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 130), spacing: 8)], spacing: 8) {
                QuickMetric(title: "Rain/Snow", value: store.quickGlanceState.snowSoon ? "Snow soon" : store.quickGlanceState.rainSoon ? "Rain soon" : "No signal")
                QuickMetric(title: "Alerts", value: "\(store.quickGlanceState.alertCount)")
                QuickMetric(title: "Comfort", value: store.quickGlanceState.comfortScore.map(String.init) ?? "NA")
                QuickMetric(title: "Threat", value: store.quickGlanceState.threatScore.map(String.init) ?? "NA")
                QuickMetric(title: "Best", value: store.quickGlanceState.bestWindow)
            }
            HStack {
                Button("Radar") { store.route(.radar) }
                Button("Alerts") { store.route(.alerts) }
                Button("Refresh") { Task { await store.refresh(reason: "quick-glance") } }
            }
        }
        .padding(16)
        .background(.regularMaterial)
    }
}

struct DesktopPresenceSettingsView: View {
    @EnvironmentObject private var store: WeatherStore
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        PresencePageShell(title: "Desktop Presence", subtitle: "Menu bar weather, quick glance, cinematic visuals, widgets, journal, app badges, and deep links.", symbol: "menubar.rectangle") {
            PresencePanel(title: "Menu Bar Weather", symbol: "menubar.rectangle", tint: .blue) {
                Toggle("Enable menu bar weather", isOn: $store.desktopPresenceSettings.menuBarEnabled)
                Picker("Menu bar display", selection: $store.desktopPresenceSettings.menuBarDisplayMode) {
                    ForEach(MenuBarDisplayMode.allCases) { mode in
                        Text(mode.title).tag(mode)
                    }
                }
                Toggle("Show actual temperature", isOn: $store.desktopPresenceSettings.showActualTemperatureInMenuBar)
                Toggle("Show feels-like temperature", isOn: $store.desktopPresenceSettings.showFeelsLikeInMenuBar)
                Toggle("Show weather icon", isOn: $store.desktopPresenceSettings.showWeatherIconInMenuBar)
                Toggle("Show alert badge", isOn: $store.desktopPresenceSettings.showAlertBadgeInMenuBar)
                Toggle("Show rain/snow soon", isOn: $store.desktopPresenceSettings.showRainSnowSoonInMenuBar)
                Toggle("Show AQI warning", isOn: $store.desktopPresenceSettings.showAQIWarningInMenuBar)
                Toggle("Open popover on click", isOn: $store.desktopPresenceSettings.menuBarOpenPopoverOnClick)
                Toggle("Open full app on click", isOn: $store.desktopPresenceSettings.menuBarOpenAppOnClick)
                HStack {
                    Text("Refresh interval")
                    Slider(value: $store.desktopPresenceSettings.refreshIntervalMinutes, in: 5...60, step: 5)
                    Text("\(Int(store.desktopPresenceSettings.refreshIntervalMinutes)) min")
                        .frame(width: 70, alignment: .trailing)
                }
            }
            PresencePanel(title: "Quick Glance", symbol: "macwindow", tint: .teal) {
                Toggle("Enable Quick Glance window", isOn: $store.desktopPresenceSettings.quickGlanceEnabled)
                Toggle("Always on top", isOn: $store.desktopPresenceSettings.quickGlanceAlwaysOnTop)
                Picker("Default mode", selection: $store.desktopPresenceSettings.quickGlanceDefaultMode) {
                    ForEach(QuickGlanceMode.allCases) { mode in
                        Text(mode.title).tag(mode)
                    }
                }
                HStack {
                    Text("Opacity")
                    Slider(value: $store.desktopPresenceSettings.quickGlanceOpacity, in: 0.55...1.0)
                    Text("\(Int(store.desktopPresenceSettings.quickGlanceOpacity * 100))%")
                        .frame(width: 52, alignment: .trailing)
                }
                Button("Open Quick Glance") { openWindow(id: "quick-glance") }
            }
            PresencePanel(title: "Cinematic Today", symbol: "sparkles", tint: .purple) {
                Toggle("Enable dynamic Today background", isOn: $store.desktopPresenceSettings.dynamicTodayBackgroundEnabled)
                Toggle("Enable cinematic animations", isOn: $store.desktopPresenceSettings.cinematicAnimationsEnabled)
                Toggle("Reduce motion", isOn: $store.desktopPresenceSettings.reduceMotion)
                Toggle("Low power weather visuals", isOn: $store.desktopPresenceSettings.lowPowerWeatherVisuals)
            }
            PresencePanel(title: "Journal, Widgets, And Deep Links", symbol: "rectangle.grid.2x2.fill", tint: .green) {
                Toggle("Enable Weather Journal", isOn: $store.desktopPresenceSettings.weatherJournalEnabled)
                Toggle("Auto-finalize daily journal entries", isOn: $store.desktopPresenceSettings.autoFinalizeDailyJournal)
                Toggle("Deep link routing enabled", isOn: $store.desktopPresenceSettings.deepLinkRoutingEnabled)
                Toggle("Meaningful app badges", isOn: $store.desktopPresenceSettings.appBadgesEnabled)
                HStack {
                    Text("Journal retention")
                    Stepper("\(store.desktopPresenceSettings.journalRetentionDays) days", value: $store.desktopPresenceSettings.journalRetentionDays, in: 30...3650, step: 30)
                }
                Text(store.desktopPresenceSettings.widgetDataRefreshBehavior)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            HStack {
                Button("Save Desktop Presence") { store.saveDesktopPresenceSettings() }
                    .buttonStyle(.borderedProminent)
                Text("Menu bar and widget caches update on refresh and when settings are saved.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

struct QuickGlanceWindowConfigurator: NSViewRepresentable {
    let settings: DesktopPresenceSettings

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async {
            QuickGlanceWindowController.shared.configure(window: view.window, settings: settings)
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        DispatchQueue.main.async {
            QuickGlanceWindowController.shared.configure(window: nsView.window, settings: settings)
        }
    }
}

struct MenuBarWeatherStatusConfigurator: NSViewRepresentable {
    @ObservedObject var store: WeatherStore

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async {
            MenuBarWeatherStatusController.shared.update(
                state: store.menuBarWeatherState,
                settings: store.desktopPresenceSettings,
                store: store
            )
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        DispatchQueue.main.async {
            MenuBarWeatherStatusController.shared.update(
                state: store.menuBarWeatherState,
                settings: store.desktopPresenceSettings,
                store: store
            )
        }
    }
}

final class MenuBarWeatherStatusController: NSObject {
    static let shared = MenuBarWeatherStatusController()

    private var statusItem: NSStatusItem?
    private var popover: NSPopover?
    private var latestState = MenuBarWeatherState.empty
    private var latestSettings = DesktopPresenceSettings.standard
    private weak var store: WeatherStore?

    func update(state: MenuBarWeatherState, settings: DesktopPresenceSettings, store: WeatherStore) {
        latestState = state
        latestSettings = settings
        self.store = store

        guard settings.menuBarEnabled else {
            if let statusItem {
                NSStatusBar.system.removeStatusItem(statusItem)
            }
            statusItem = nil
            popover?.close()
            popover = nil
            return
        }

        let item = statusItem ?? NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem = item
        guard let button = item.button else { return }
        button.title = MenuBarWeatherService.displayText(for: state, settings: settings)
        button.image = NSImage(systemSymbolName: state.iconName, accessibilityDescription: state.condition)
        button.imagePosition = .imageLeading
        button.target = self
        button.action = #selector(togglePopover(_:))
    }

    @objc private func togglePopover(_ sender: NSStatusBarButton) {
        if latestSettings.menuBarOpenAppOnClick, !latestSettings.menuBarOpenPopoverOnClick {
            Task { @MainActor in
                store?.route(.today)
            }
            return
        }
        if popover?.isShown == true {
            popover?.performClose(sender)
            return
        }
        guard let store else { return }
        let popover = NSPopover()
        popover.behavior = .transient
        popover.contentSize = NSSize(width: 420, height: 620)
        popover.contentViewController = NSHostingController(rootView: MenuBarWeatherPopover().environmentObject(store))
        self.popover = popover
        popover.show(relativeTo: sender.bounds, of: sender, preferredEdge: .minY)
    }
}

private struct WeatherWidgetSnapshotCard: View {
    let snapshot: WeatherWidgetSnapshot

    var body: some View {
        Button {
            NSWorkspace.shared.open(URL(string: snapshot.deepLinkDestination.rawValue) ?? URL(fileURLWithPath: "/"))
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Image(systemName: snapshot.iconName)
                        .foregroundStyle(sceneAccent(snapshot.backgroundCondition))
                    Text(snapshot.title)
                        .font(.headline)
                    Spacer()
                    if let badge = snapshot.alertBadge {
                        PresenceBadge(text: badge, tint: .orange)
                    }
                }
                Text(snapshot.primaryValue)
                    .font(.title2.weight(.bold))
                Text(snapshot.secondaryValue)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Text(snapshot.summary)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(3)
                Text(snapshot.isCached ? "Cached - \(snapshot.source)" : snapshot.source)
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
            .padding(12)
            .frame(maxWidth: .infinity, minHeight: 148, alignment: .topLeading)
            .background(sceneAccent(snapshot.backgroundCondition).opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(sceneAccent(snapshot.backgroundCondition).opacity(0.18)))
        }
        .buttonStyle(.plain)
    }
}

private struct PresenceRouteButton: View {
    @EnvironmentObject private var store: WeatherStore
    let title: String
    let symbol: String
    let destination: WeatherDeepLinkDestination

    init(_ title: String, _ symbol: String, _ destination: WeatherDeepLinkDestination) {
        self.title = title
        self.symbol = symbol
        self.destination = destination
    }

    var body: some View {
        Button {
            store.route(destination)
        } label: {
            Label(title, systemImage: symbol)
        }
    }
}

private struct PresencePageShell<Content: View>: View {
    let title: String
    let subtitle: String
    let symbol: String
    let content: Content

    init(title: String, subtitle: String, symbol: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.subtitle = subtitle
        self.symbol = symbol
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            PresenceHeader(title: title, subtitle: subtitle, symbol: symbol, tint: .accentColor)
            content
        }
    }
}

private struct PresenceHeader: View {
    let title: String
    let subtitle: String
    let symbol: String
    let tint: Color

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.title2)
                .foregroundStyle(tint)
                .frame(width: 38, height: 38)
                .background(tint.opacity(0.13), in: RoundedRectangle(cornerRadius: 8))
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.largeTitle.weight(.bold))
                Text(subtitle)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

private struct PresencePanel<Content: View>: View {
    var title: String?
    var symbol: String?
    var tint: Color
    let content: Content

    init(title: String? = nil, symbol: String? = nil, tint: Color = .blue, @ViewBuilder content: () -> Content) {
        self.title = title
        self.symbol = symbol
        self.tint = tint
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let title {
                HStack {
                    if let symbol {
                        Image(systemName: symbol)
                            .foregroundStyle(tint)
                    }
                    Text(title)
                        .font(.headline)
                    Spacer()
                }
            }
            content
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(tint.opacity(0.18)))
    }
}

private struct PresenceMetricRow: View {
    let label: String
    let value: String

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(label)
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .font(.callout.weight(.semibold))
                .multilineTextAlignment(.trailing)
        }
    }
}

private struct PresenceBadge: View {
    let text: String
    let tint: Color

    var body: some View {
        Text(text)
            .font(.caption.weight(.semibold))
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(tint.opacity(0.16), in: Capsule())
            .foregroundStyle(tint)
    }
}

private struct MiniMemoryCard: View {
    let title: String
    let value: String
    let detail: String
    let tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.headline)
            Text(detail)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(tint.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
    }
}

private struct HeroChip: View {
    let title: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.white.opacity(0.72))
            Text(value)
                .font(.callout.weight(.semibold))
                .foregroundStyle(.white)
                .lineLimit(2)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.white.opacity(0.13), in: RoundedRectangle(cornerRadius: 8))
    }
}

private struct ReplayTimelineRow: View {
    let title: String
    let time: Date?
    let detail: String

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Circle()
                .fill(time == nil ? Color.orange : Color.green)
                .frame(width: 10, height: 10)
                .padding(.top, 6)
            VStack(alignment: .leading, spacing: 3) {
                Text("\(title): \(WeatherFormatters.shortTime(time))")
                    .font(.headline)
                Text(time == nil ? "Unavailable from loaded data." : detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

private struct QuickMetric: View {
    let title: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.callout.weight(.semibold))
                .lineLimit(2)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
    }
}

private func presenceTint(score: Int, alertCount: Int) -> Color {
    if alertCount > 0 || score >= 75 { return .red }
    if score >= 45 { return .orange }
    if score >= 25 { return .yellow }
    return .green
}

private func sceneAccent(_ scene: WeatherSceneType) -> Color {
    switch scene {
    case .clearDay, .sunrise: .yellow
    case .partlyCloudy, .cloudy, .fog: .gray
    case .rain, .heavyRain, .thunderstorm: .blue
    case .snow, .heavySnow, .extremeCold: .cyan
    case .hazeSmoke, .extremeHeat, .sunset: .orange
    case .windy: .mint
    case .nightClear, .nightCloudy: .indigo
    case .unavailable: .secondary
    }
}
