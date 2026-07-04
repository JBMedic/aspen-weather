import Foundation

@MainActor
final class MenuBarWeatherViewModel: ObservableObject {
    @Published var state = MenuBarWeatherState.empty
    @Published var displayText = ""

    func update(snapshot: WeatherSnapshot?, memory: WeatherMemorySummary?, threat: WeatherThreatScore, feelsLike: FeelsLikeBreakdown?, settings: DesktopPresenceSettings) {
        state = MenuBarWeatherService.state(snapshot: snapshot, memory: memory, threat: threat, feelsLike: feelsLike, settings: settings)
        displayText = MenuBarWeatherService.displayText(for: state, settings: settings)
    }
}

@MainActor
final class WidgetPreviewViewModel: ObservableObject {
    @Published var snapshots: [WeatherWidgetSnapshot] = []

    func update(snapshot: WeatherSnapshot?, briefing: WeatherBriefing?, memory: WeatherMemorySummary?, feelsLike: FeelsLikeBreakdown?, bestWindow: PlanningWindow?, worstWindow: PlanningWindow?, threat: WeatherThreatScore, scene: WeatherSceneState, radarMotion: RadarMotionEstimate?) {
        snapshots = WeatherWidgetSnapshotProvider.snapshots(snapshot: snapshot, briefing: briefing, memory: memory, feelsLike: feelsLike, bestWindow: bestWindow, worstWindow: worstWindow, threat: threat, scene: scene, radarMotion: radarMotion)
    }
}

@MainActor
final class WeatherSceneViewModel: ObservableObject {
    @Published var state = WeatherSceneState.unavailable

    func update(snapshot: WeatherSnapshot?, aqi: AQIReading?, settings: DesktopPresenceSettings) {
        state = WeatherSceneEngine.scene(snapshot: snapshot, aqi: aqi, settings: settings)
    }
}

@MainActor
final class WeatherReplayViewModel: ObservableObject {
    @Published var events: [WeatherReplayEvent] = []
    @Published var selectedEventID: String?

    var selectedEvent: WeatherReplayEvent? {
        selectedEventID.flatMap { id in events.first { $0.id == id } } ?? events.first
    }

    func update(snapshot: WeatherSnapshot?, memory: WeatherMemorySummary?, precipitationEvents: [PrecipitationEvent], radarFrames: [RadarFrame]) {
        events = WeatherReplayEngine.events(snapshot: snapshot, memory: memory, precipitationEvents: precipitationEvents, radarFrames: radarFrames)
        if selectedEventID == nil || !(events.contains { $0.id == selectedEventID }) {
            selectedEventID = events.first?.id
        }
    }
}

@MainActor
final class WeatherJournalViewModel: ObservableObject {
    @Published var entries: [WeatherJournalEntry] = []
    @Published var searchQuery = ""
    @Published var filters = WeatherJournalFilters()

    var filteredEntries: [WeatherJournalEntry] {
        WeatherJournalService.filter(entries, query: searchQuery, filters: filters)
    }

    func update(existing: [WeatherJournalEntry], snapshot: WeatherSnapshot?, briefing: WeatherBriefing?, memory: WeatherMemorySummary?, threat: WeatherThreatScore, feelsLike: FeelsLikeBreakdown?, planningWindows: [PlanningWindow], settings: DesktopPresenceSettings) {
        entries = WeatherJournalService.updatedEntries(existing: existing, snapshot: snapshot, briefing: briefing, memory: memory, threat: threat, feelsLike: feelsLike, planningWindows: planningWindows, settings: settings)
    }
}

@MainActor
final class QuickGlanceViewModel: ObservableObject {
    @Published var state = QuickGlanceState.empty

    func update(from menuBarState: MenuBarWeatherState, snapshot: WeatherSnapshot?, bestWindow: PlanningWindow?) {
        state = QuickGlanceState(
            id: "quick-\(menuBarState.id)",
            locationId: menuBarState.locationId,
            timestamp: Date(),
            currentTemperature: menuBarState.displayTemperature,
            feelsLikeTemperature: menuBarState.feelsLikeTemperature,
            condition: menuBarState.condition,
            alertCount: menuBarState.alertCount,
            rainSoon: menuBarState.rainSoon,
            snowSoon: menuBarState.snowSoon,
            comfortScore: menuBarState.comfortScore,
            threatScore: menuBarState.threatScore,
            bestWindow: bestWindow.map { WeatherWidgetSnapshotProvider.windowTextForJournal($0) } ?? "Unavailable",
            lastUpdated: snapshot?.fetchedAt,
            isCached: snapshot?.isCached ?? true
        )
    }
}

@MainActor
final class DesktopPresenceSettingsViewModel: ObservableObject {
    @Published var settings = DesktopPresenceSettings.standard

    func load() {
        settings = DesktopPresenceSettingsStore.load()
    }

    func save() {
        DesktopPresenceSettingsStore.save(settings)
    }
}
