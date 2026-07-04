import AppKit
import Foundation
#if canImport(WidgetKit)
import WidgetKit
#endif

enum DesktopPresenceStorage {
    static var folderURL: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first ?? FileManager.default.temporaryDirectory
        return base.appendingPathComponent("AspenWeather", isDirectory: true).appendingPathComponent("DesktopPresence", isDirectory: true)
    }

    static func ensureFolder() throws {
        try FileManager.default.createDirectory(at: folderURL, withIntermediateDirectories: true)
    }
}

struct DesktopPresenceSettingsStore {
    static func load() -> DesktopPresenceSettings {
        let url = DesktopPresenceStorage.folderURL.appendingPathComponent("settings.json")
        guard let data = try? Data(contentsOf: url),
              let settings = try? JSONDecoder.withWeatherDates.decode(DesktopPresenceSettings.self, from: data)
        else { return .standard }
        return settings
    }

    static func save(_ settings: DesktopPresenceSettings) {
        do {
            try DesktopPresenceStorage.ensureFolder()
            let data = try JSONEncoder.withWeatherDates.encode(settings)
            try data.write(to: DesktopPresenceStorage.folderURL.appendingPathComponent("settings.json"), options: [.atomic])
        } catch {
        }
    }
}

struct MenuBarWeatherService {
    static func state(
        snapshot: WeatherSnapshot?,
        memory: WeatherMemorySummary?,
        threat: WeatherThreatScore,
        feelsLike: FeelsLikeBreakdown?,
        settings: DesktopPresenceSettings
    ) -> MenuBarWeatherState {
        guard let snapshot, let current = snapshot.current else { return .empty }
        let rainSoon = snapshot.hourly.prefix(6).contains { ($0.precipitationProbability ?? 0) >= 45 || ($0.precipitationInches ?? 0) >= 0.01 }
        let snowSoon = snapshot.hourly.prefix(8).contains { WeatherFormatters.weatherCode($0.weatherCode).lowercased().contains("snow") || (($0.precipitationProbability ?? 0) >= 35 && ($0.apparentTemperatureF ?? $0.temperatureF) <= 34) }
        let aqiConcern: String?
        if let value = snapshot.aqi?.value, value >= 151 {
            aqiConcern = "Unhealthy"
        } else if let value = snapshot.aqi?.value, value >= 101 {
            aqiConcern = "Sensitive"
        } else {
            aqiConcern = nil
        }
        return MenuBarWeatherState(
            id: "\(snapshot.location.id)-\(Int(snapshot.fetchedAt.timeIntervalSince1970))",
            locationId: snapshot.location.id,
            timestamp: snapshot.fetchedAt,
            displayTemperature: current.temperatureF,
            feelsLikeTemperature: current.apparentTemperatureF ?? current.temperatureF,
            condition: WeatherFormatters.weatherCode(current.weatherCode),
            iconName: weatherIcon(for: current.weatherCode, rainSoon: rainSoon, snowSoon: snowSoon),
            alertCount: snapshot.alerts.count,
            highestAlertSeverity: snapshot.alerts.first(where: \.isSevere)?.severity ?? snapshot.alerts.first?.severity,
            rainSoon: rainSoon || (memory?.rainToday ?? 0) > 0,
            snowSoon: snowSoon || (memory?.snowToday ?? 0) > 0,
            aqiConcern: settings.showAQIWarningInMenuBar ? aqiConcern : nil,
            threatScore: threat.score,
            comfortScore: feelsLike?.comfortScore.score,
            source: current.source,
            isCached: snapshot.isCached
        )
    }

    static func displayText(for state: MenuBarWeatherState, settings: DesktopPresenceSettings) -> String {
        guard settings.menuBarEnabled else { return "" }
        var pieces: [String] = []
        if settings.showWeatherIconInMenuBar {
            pieces.append(symbolText(for: state.iconName))
        }
        switch settings.menuBarDisplayMode {
        case .actualTemperature:
            pieces.append(shortTemperature(state.displayTemperature))
        case .feelsLike:
            pieces.append("Feels \(shortTemperature(state.feelsLikeTemperature))")
        case .rainOrSnowSoon:
            if state.snowSoon {
                pieces.append("Snow soon")
            } else if state.rainSoon {
                pieces.append("Rain soon")
            } else {
                pieces.append(shortTemperature(state.displayTemperature))
            }
        case .threat:
            pieces.append(state.threatScore.map { "Threat \($0)" } ?? shortTemperature(state.displayTemperature))
        case .aqi:
            pieces.append(state.aqiConcern.map { "AQI \($0)" } ?? shortTemperature(state.displayTemperature))
        }
        if settings.showFeelsLikeInMenuBar, settings.menuBarDisplayMode != .feelsLike {
            pieces.append("/ \(shortTemperature(state.feelsLikeTemperature))")
        }
        if settings.showAlertBadgeInMenuBar, state.alertCount > 0 {
            pieces.append("!")
        }
        return pieces.filter { !$0.isEmpty }.joined(separator: " ")
    }

    static func updateDockBadge(for state: MenuBarWeatherState, settings: DesktopPresenceSettings) {
        guard settings.appBadgesEnabled else {
            NSApplication.shared.dockTile.badgeLabel = nil
            return
        }
        if state.alertCount > 0 {
            NSApplication.shared.dockTile.badgeLabel = "\(state.alertCount)"
        } else if state.snowSoon {
            NSApplication.shared.dockTile.badgeLabel = "Snow"
        } else if state.rainSoon {
            NSApplication.shared.dockTile.badgeLabel = "Rain"
        } else if (state.threatScore ?? 0) >= 70 {
            NSApplication.shared.dockTile.badgeLabel = "!"
        } else {
            NSApplication.shared.dockTile.badgeLabel = nil
        }
    }

    static func weatherIcon(for code: Int?, rainSoon: Bool = false, snowSoon: Bool = false) -> String {
        if snowSoon { return "snowflake" }
        if rainSoon { return "cloud.rain.fill" }
        switch code {
        case 0: return "sun.max.fill"
        case 1, 2: return "cloud.sun.fill"
        case 3: return "cloud.fill"
        case 45, 48: return "cloud.fog.fill"
        case 51, 53, 55, 56, 57, 61, 63, 65, 66, 67, 80, 81, 82: return "cloud.rain.fill"
        case 71, 73, 75, 77, 85, 86: return "snowflake"
        case 95, 96, 99: return "cloud.bolt.rain.fill"
        default: return "cloud.sun.fill"
        }
    }

    static func shortTemperature(_ value: Double?) -> String {
        guard let value else { return "--" }
        return "\(Int(round(value)))deg"
    }

    static func symbolText(for iconName: String) -> String {
        switch iconName {
        case "sun.max.fill": return "Sun"
        case "cloud.sun.fill": return "Partly"
        case "cloud.fill": return "Cloudy"
        case "cloud.fog.fill": return "Fog"
        case "cloud.rain.fill": return "Rain"
        case "snowflake": return "Snow"
        case "cloud.bolt.rain.fill": return "Storm"
        default: return "Weather"
        }
    }
}

struct WeatherWidgetSnapshotProvider {
    static func snapshots(
        snapshot: WeatherSnapshot?,
        briefing: WeatherBriefing?,
        memory: WeatherMemorySummary?,
        feelsLike: FeelsLikeBreakdown?,
        bestWindow: PlanningWindow?,
        worstWindow: PlanningWindow?,
        threat: WeatherThreatScore,
        scene: WeatherSceneState,
        radarMotion: RadarMotionEstimate?
    ) -> [WeatherWidgetSnapshot] {
        guard let snapshot else {
            return WeatherWidgetType.allCases.map { emptySnapshot(type: $0) }
        }
        let locationId = snapshot.location.id
        let generated = Date()
        let current = snapshot.current
        let today = snapshot.daily.first
        let alertBadge = snapshot.alerts.isEmpty ? nil : "\(snapshot.alerts.count)"
        return [
            WeatherWidgetSnapshot(id: "widget-current-\(locationId)", widgetType: .currentWeather, locationId: locationId, generatedAt: generated, title: snapshot.location.displayName, primaryValue: WeatherFormatters.temperature(current?.temperatureF), secondaryValue: "Feels \(WeatherFormatters.temperature(current?.apparentTemperatureF ?? current?.temperatureF))", summary: "\(WeatherFormatters.weatherCode(current?.weatherCode)) High \(WeatherFormatters.temperature(today?.highF)) Low \(WeatherFormatters.temperature(today?.lowF))", iconName: MenuBarWeatherService.weatherIcon(for: current?.weatherCode), alertBadge: alertBadge, backgroundCondition: scene.sceneType, deepLinkDestination: .today, source: current?.source ?? "Cached weather", isCached: snapshot.isCached),
            WeatherWidgetSnapshot(id: "widget-briefing-\(locationId)", widgetType: .dailyBriefing, locationId: locationId, generatedAt: generated, title: "Daily Briefing", primaryValue: briefing?.mainConcern ?? threat.level, secondaryValue: bestWindow.map { windowText($0) } ?? "Best time unavailable", summary: briefing?.summary ?? "Briefing unavailable until forecast intelligence loads.", iconName: "doc.text.image.fill", alertBadge: alertBadge, backgroundCondition: scene.sceneType, deepLinkDestination: .briefing, source: briefing?.sourceSummary ?? "Forecast intelligence cache", isCached: snapshot.isCached),
            WeatherWidgetSnapshot(id: "widget-radar-\(locationId)", widgetType: .miniRadar, locationId: locationId, generatedAt: generated, title: "Mini Radar", primaryValue: snapshot.radarFrames.isEmpty ? "Radar unavailable" : WeatherFormatters.shortTime(snapshot.radarFrames.last?.timestamp), secondaryValue: radarMotion?.approachingLocation == true ? "Rain may approach" : "Open radar", summary: snapshot.radarFrames.isEmpty ? "No cached radar frame is available. Open Radar to refresh." : "Latest cached RainViewer frame, tap to open full radar.", iconName: "map.fill", alertBadge: alertBadge, backgroundCondition: scene.sceneType, deepLinkDestination: .radar, source: snapshot.radarFrames.last?.attribution ?? "Radar cache", isCached: snapshot.isCached || snapshot.radarFrames.last?.isCached == true),
            WeatherWidgetSnapshot(id: "widget-alerts-\(locationId)", widgetType: .severeAlerts, locationId: locationId, generatedAt: generated, title: "Severe Alerts", primaryValue: "\(snapshot.alerts.count)", secondaryValue: snapshot.alerts.first?.event ?? "No active alerts", summary: snapshot.alerts.first?.headline ?? "No active NWS alerts loaded for this location.", iconName: "exclamationmark.triangle.fill", alertBadge: alertBadge, backgroundCondition: scene.sceneType, deepLinkDestination: .alerts, source: "National Weather Service", isCached: snapshot.isCached),
            WeatherWidgetSnapshot(id: "widget-memory-\(locationId)", widgetType: .rainSnowMemory, locationId: locationId, generatedAt: generated, title: "Rain/Snow Memory", primaryValue: memory?.daysSinceRain.map { "\($0)d since rain" } ?? "Rain unavailable", secondaryValue: memory?.daysSinceSnow.map { "\($0)d since snow" } ?? "Snow unavailable", summary: "This week rain \(WeatherFormatters.inches(memory?.rainThisWeek)); snow season \(WeatherFormatters.inches(memory?.snowThisSeason)).", iconName: "drop.fill", alertBadge: nil, backgroundCondition: scene.sceneType, deepLinkDestination: .weatherMemory, source: memory?.source ?? "Weather memory cache", isCached: snapshot.isCached),
            WeatherWidgetSnapshot(id: "widget-feels-\(locationId)", widgetType: .feelsLike, locationId: locationId, generatedAt: generated, title: "Feels Like", primaryValue: WeatherFormatters.temperature(feelsLike?.apparentTemperatureF ?? current?.apparentTemperatureF), secondaryValue: feelsLike?.mainReason ?? "Feels-like unavailable", summary: feelsLike?.explanation ?? "Load current weather to explain comfort.", iconName: "thermometer.sun.fill", alertBadge: alertBadge, backgroundCondition: scene.sceneType, deepLinkDestination: .feelsLike, source: feelsLike?.source ?? current?.source ?? "Current weather cache", isCached: snapshot.isCached),
            WeatherWidgetSnapshot(id: "widget-best-\(locationId)", widgetType: .bestTimeToday, locationId: locationId, generatedAt: generated, title: "Best Time Today", primaryValue: bestWindow.map { windowText($0) } ?? "Unavailable", secondaryValue: worstWindow.map { "Avoid \(windowText($0))" } ?? "Worst window unavailable", summary: bestWindow?.recommendation ?? "Hourly planning scores are not loaded.", iconName: "figure.walk.motion", alertBadge: alertBadge, backgroundCondition: scene.sceneType, deepLinkDestination: .bestTime, source: "Planning recommendation engine", isCached: snapshot.isCached)
        ]
    }

    static func save(_ snapshots: [WeatherWidgetSnapshot]) {
        do {
            try DesktopPresenceStorage.ensureFolder()
            let data = try JSONEncoder.withWeatherDates.encode(snapshots)
            try data.write(to: DesktopPresenceStorage.folderURL.appendingPathComponent("widget-snapshots.json"), options: [.atomic])
            #if canImport(WidgetKit)
            WidgetCenter.shared.reloadAllTimelines()
            #endif
        } catch {
        }
    }

    static func loadCachedSnapshots() -> [WeatherWidgetSnapshot] {
        let url = DesktopPresenceStorage.folderURL.appendingPathComponent("widget-snapshots.json")
        guard let data = try? Data(contentsOf: url),
              let snapshots = try? JSONDecoder.withWeatherDates.decode([WeatherWidgetSnapshot].self, from: data)
        else { return WeatherWidgetType.allCases.map { emptySnapshot(type: $0) } }
        return snapshots
    }

    static func loadCachedSnapshot(type: WeatherWidgetType) -> WeatherWidgetSnapshot {
        loadCachedSnapshots().first { $0.widgetType == type } ?? emptySnapshot(type: type)
    }

    private static func emptySnapshot(type: WeatherWidgetType) -> WeatherWidgetSnapshot {
        WeatherWidgetSnapshot(id: "empty-\(type.rawValue)", widgetType: type, locationId: "none", generatedAt: Date(), title: type.title, primaryValue: "Unavailable", secondaryValue: "No cached weather", summary: "Open Aspen Weather and refresh a location before this widget has real data.", iconName: type.symbol, alertBadge: nil, backgroundCondition: .unavailable, deepLinkDestination: type.destination, source: "Widget cache", isCached: true)
    }

    private static func windowText(_ window: PlanningWindow) -> String {
        guard let start = window.startTime, let end = window.endTime else { return window.label }
        return "\(WeatherFormatters.shortTime(start))-\(WeatherFormatters.shortTime(end))"
    }
}

struct WeatherSceneEngine {
    static func scene(snapshot: WeatherSnapshot?, aqi: AQIReading?, settings: DesktopPresenceSettings) -> WeatherSceneState {
        guard let snapshot, let current = snapshot.current else { return .unavailable }
        let code = current.weatherCode
        let condition = WeatherFormatters.weatherCode(code)
        let calendar = Calendar.current
        let hour = calendar.component(.hour, from: current.time)
        let timeOfDay: String = hour < 6 || hour >= 20 ? "night" : hour < 9 ? "sunrise" : hour >= 17 ? "sunset" : "day"
        let precip = current.precipitationInches ?? snapshot.hourly.first { $0.time >= Date() }?.precipitationInches ?? 0
        let precipType: PrecipitationType = condition.lowercased().contains("snow") ? .snow : precip > 0 ? .rain : .dry
        let apparent = current.apparentTemperatureF ?? current.temperatureF
        let sceneType: WeatherSceneType
        if apparent >= 100 {
            sceneType = .extremeHeat
        } else if apparent <= 10 {
            sceneType = .extremeCold
        } else if let value = aqi?.value, value >= 101 {
            sceneType = .hazeSmoke
        } else if condition.lowercased().contains("thunder") {
            sceneType = .thunderstorm
        } else if precipType == .snow && precip >= 0.2 {
            sceneType = .heavySnow
        } else if precipType == .snow {
            sceneType = .snow
        } else if precip >= 0.2 {
            sceneType = .heavyRain
        } else if precip > 0 || condition.lowercased().contains("rain") || condition.lowercased().contains("drizzle") {
            sceneType = .rain
        } else if condition.lowercased().contains("fog") {
            sceneType = .fog
        } else if (current.windGustMph ?? current.windSpeedMph ?? 0) >= 30 {
            sceneType = .windy
        } else if timeOfDay == "night" {
            sceneType = (current.cloudCover ?? 0) >= 65 ? .nightCloudy : .nightClear
        } else if timeOfDay == "sunrise" {
            sceneType = .sunrise
        } else if timeOfDay == "sunset" {
            sceneType = .sunset
        } else if (current.cloudCover ?? 0) >= 80 || condition.lowercased().contains("overcast") {
            sceneType = .cloudy
        } else if (current.cloudCover ?? 0) >= 25 || condition.lowercased().contains("mostly") {
            sceneType = .partlyCloudy
        } else {
            sceneType = .clearDay
        }
        let reduceMotion = settings.reduceMotion || settings.lowPowerWeatherVisuals || !settings.cinematicAnimationsEnabled
        return WeatherSceneState(
            id: "\(snapshot.location.id)-scene-\(Int(snapshot.fetchedAt.timeIntervalSince1970))",
            locationId: snapshot.location.id,
            timestamp: snapshot.fetchedAt,
            condition: condition,
            timeOfDay: timeOfDay,
            cloudCover: current.cloudCover,
            precipitationIntensity: precip,
            precipitationType: precipType,
            windSpeed: current.windGustMph ?? current.windSpeedMph,
            lightningPossible: condition.lowercased().contains("thunder"),
            visibility: current.visibilityMiles,
            aqiCategory: aqi?.category,
            temperatureCategory: apparent >= 95 ? "Hot" : apparent <= 20 ? "Cold" : "Seasonal",
            sceneType: sceneType,
            animationIntensity: reduceMotion ? 0 : min(1, max(0.18, precip * 2 + ((current.windGustMph ?? 0) / 80))),
            reduceMotionEnabled: reduceMotion
        )
    }
}

struct WeatherReplayEngine {
    static func events(snapshot: WeatherSnapshot?, memory: WeatherMemorySummary?, precipitationEvents: [PrecipitationEvent], radarFrames: [RadarFrame]) -> [WeatherReplayEvent] {
        guard let snapshot else { return [] }
        var events: [WeatherReplayEvent] = []
        if let rain = precipitationEvents.last(where: { $0.totalRainInches >= PrecipitationHistoryService.measurableRain }) {
            events.append(event(from: rain, type: .lastRain, title: "Last rain event", radarFrames: radarFrames))
        }
        if let snow = precipitationEvents.last(where: { $0.totalSnowInches >= PrecipitationHistoryService.measurableSnow }) {
            events.append(event(from: snow, type: .lastSnow, title: "Last snow event", radarFrames: radarFrames))
        }
        if let wettest = memory?.wettestDayThisYear {
            events.append(WeatherReplayEvent(id: "wettest-\(wettest.id)", locationId: snapshot.location.id, eventType: .wettestDay, title: "Wettest day this year", startTime: wettest.date, peakTime: wettest.date, endTime: wettest.date, totalRain: wettest.rainInches, totalSnow: wettest.snowInches, peakWind: nil, highTemperature: nil, lowTemperature: nil, maxFeelsLike: nil, minWindChill: nil, alertIds: [], radarFrameIds: radarFrames.map(\.id), summary: "\(WeatherFormatters.day(wettest.date)) holds \(WeatherFormatters.inches(wettest.rainInches)) of rain in the loaded memory.", source: wettest.source, confidence: wettest.isEstimated ? "Estimated daily record" : "Provider daily record"))
        }
        if let snowiest = memory?.snowiestDayThisSeason {
            events.append(WeatherReplayEvent(id: "snowiest-\(snowiest.id)", locationId: snapshot.location.id, eventType: .snowiestDay, title: "Snowiest day this season", startTime: snowiest.date, peakTime: snowiest.date, endTime: snowiest.date, totalRain: snowiest.rainInches, totalSnow: snowiest.snowInches, peakWind: nil, highTemperature: nil, lowTemperature: nil, maxFeelsLike: nil, minWindChill: nil, alertIds: [], radarFrameIds: radarFrames.map(\.id), summary: "\(WeatherFormatters.day(snowiest.date)) holds \(WeatherFormatters.inches(snowiest.snowInches)) of snow in the loaded memory.", source: snowiest.source, confidence: snowiest.isEstimated ? "Estimated daily record" : "Provider daily record"))
        }
        if let alert = snapshot.alerts.first(where: \.isSevere) ?? snapshot.alerts.first {
            events.append(WeatherReplayEvent(id: "alert-\(alert.id)", locationId: snapshot.location.id, eventType: .severeAlert, title: alert.event, startTime: alert.startsAt, peakTime: alert.startsAt, endTime: alert.endsAt, totalRain: nil, totalSnow: nil, peakWind: snapshot.hourly.compactMap(\.windGustMph).max(), highTemperature: snapshot.daily.first?.highF, lowTemperature: snapshot.daily.first?.lowF, maxFeelsLike: snapshot.hourly.map { $0.apparentTemperatureF ?? $0.temperatureF }.max(), minWindChill: snapshot.hourly.map { $0.apparentTemperatureF ?? $0.temperatureF }.min(), alertIds: [alert.id], radarFrameIds: radarFrames.map(\.id), summary: alert.headline, source: alert.source, confidence: "Official alert"))
        }
        if let wind = snapshot.hourly.compactMap(\.windGustMph).max(), wind >= 30 {
            let hour = snapshot.hourly.max { ($0.windGustMph ?? 0) < ($1.windGustMph ?? 0) }
            events.append(WeatherReplayEvent(id: "wind-\(snapshot.location.id)-\(Int((hour?.time ?? snapshot.fetchedAt).timeIntervalSince1970))", locationId: snapshot.location.id, eventType: .highWind, title: "Highest wind signal", startTime: hour?.time, peakTime: hour?.time, endTime: hour?.time, totalRain: nil, totalSnow: nil, peakWind: wind, highTemperature: nil, lowTemperature: nil, maxFeelsLike: nil, minWindChill: nil, alertIds: [], radarFrameIds: [], summary: "Loaded hourly forecast shows a peak gust near \(WeatherFormatters.wind(wind)).", source: "Open-Meteo hourly forecast", confidence: "Forecast signal"))
        }
        if let heat = snapshot.hourly.map({ $0.apparentTemperatureF ?? $0.temperatureF }).max(), heat >= 90 {
            events.append(WeatherReplayEvent(id: "heat-\(snapshot.location.id)", locationId: snapshot.location.id, eventType: .heatEvent, title: "Hottest feels-like window", startTime: snapshot.hourly.first { ($0.apparentTemperatureF ?? $0.temperatureF) == heat }?.time, peakTime: snapshot.hourly.first { ($0.apparentTemperatureF ?? $0.temperatureF) == heat }?.time, endTime: nil, totalRain: nil, totalSnow: nil, peakWind: nil, highTemperature: snapshot.daily.first?.highF, lowTemperature: nil, maxFeelsLike: heat, minWindChill: nil, alertIds: [], radarFrameIds: [], summary: "Feels-like temperature peaks near \(WeatherFormatters.temperature(heat)) in the loaded hourly data.", source: "Open-Meteo hourly forecast", confidence: "Forecast signal"))
        }
        if let cold = snapshot.hourly.map({ $0.apparentTemperatureF ?? $0.temperatureF }).min(), cold <= 20 {
            events.append(WeatherReplayEvent(id: "cold-\(snapshot.location.id)", locationId: snapshot.location.id, eventType: .coldSnap, title: "Coldest wind-chill window", startTime: snapshot.hourly.first { ($0.apparentTemperatureF ?? $0.temperatureF) == cold }?.time, peakTime: snapshot.hourly.first { ($0.apparentTemperatureF ?? $0.temperatureF) == cold }?.time, endTime: nil, totalRain: nil, totalSnow: nil, peakWind: snapshot.hourly.compactMap(\.windGustMph).max(), highTemperature: nil, lowTemperature: snapshot.daily.first?.lowF, maxFeelsLike: nil, minWindChill: cold, alertIds: [], radarFrameIds: [], summary: "Feels-like temperature drops near \(WeatherFormatters.temperature(cold)) in the loaded hourly data.", source: "Open-Meteo hourly forecast", confidence: "Forecast signal"))
        }
        return events
    }

    private static func event(from precipitation: PrecipitationEvent, type: WeatherReplayEventType, title: String, radarFrames: [RadarFrame]) -> WeatherReplayEvent {
        WeatherReplayEvent(
            id: "\(type.rawValue)-\(precipitation.id)",
            locationId: precipitation.locationId,
            eventType: type,
            title: title,
            startTime: precipitation.startDate,
            peakTime: precipitation.peakDay,
            endTime: precipitation.endDate,
            totalRain: precipitation.totalRainInches,
            totalSnow: precipitation.totalSnowInches,
            peakWind: nil,
            highTemperature: nil,
            lowTemperature: nil,
            maxFeelsLike: nil,
            minWindChill: nil,
            alertIds: [],
            radarFrameIds: radarFrames.map(\.id),
            summary: "\(title) ran from \(WeatherFormatters.day(precipitation.startDate)) to \(WeatherFormatters.day(precipitation.endDate)). Rain total \(WeatherFormatters.inches(precipitation.totalRainInches)); snow total \(WeatherFormatters.inches(precipitation.totalSnowInches)).",
            source: precipitation.source,
            confidence: precipitation.confidence >= 0.8 ? "Medium-High" : "Estimated daily record"
        )
    }
}

struct WeatherJournalService {
    static func loadEntries() -> [WeatherJournalEntry] {
        let url = DesktopPresenceStorage.folderURL.appendingPathComponent("journal.json")
        guard let data = try? Data(contentsOf: url),
              let entries = try? JSONDecoder.withWeatherDates.decode([WeatherJournalEntry].self, from: data)
        else { return [] }
        return entries
    }

    static func saveEntries(_ entries: [WeatherJournalEntry]) {
        do {
            try DesktopPresenceStorage.ensureFolder()
            let data = try JSONEncoder.withWeatherDates.encode(entries)
            try data.write(to: DesktopPresenceStorage.folderURL.appendingPathComponent("journal.json"), options: [.atomic])
        } catch {
        }
    }

    static func updatedEntries(existing: [WeatherJournalEntry], snapshot: WeatherSnapshot?, briefing: WeatherBriefing?, memory: WeatherMemorySummary?, threat: WeatherThreatScore, feelsLike: FeelsLikeBreakdown?, planningWindows: [PlanningWindow], settings: DesktopPresenceSettings) -> [WeatherJournalEntry] {
        guard settings.weatherJournalEnabled, let snapshot else { return existing }
        let today = Calendar.current.startOfDay(for: Date())
        let entry = entry(for: today, snapshot: snapshot, briefing: briefing, memory: memory, threat: threat, feelsLike: feelsLike, planningWindows: planningWindows)
        var next = existing.filter { !(Calendar.current.isDate($0.date, inSameDayAs: today) && $0.locationId == snapshot.location.id) }
        next.append(entry)
        let cutoff = Calendar.current.date(byAdding: .day, value: -settings.journalRetentionDays, to: Date()) ?? .distantPast
        return next.filter { $0.date >= cutoff }.sorted { $0.date > $1.date }
    }

    static func filter(_ entries: [WeatherJournalEntry], query: String, filters: WeatherJournalFilters) -> [WeatherJournalEntry] {
        entries.filter { entry in
            let text = "\(entry.summary) \(entry.mainConcern) \(entry.memoryNote) \(entry.source)".lowercased()
            if !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !text.contains(query.lowercased()) {
                return false
            }
            if filters.rainDays && (entry.rainTotal ?? 0) < PrecipitationHistoryService.measurableRain { return false }
            if filters.snowDays && (entry.snowTotal ?? 0) < PrecipitationHistoryService.measurableSnow { return false }
            if filters.alertDays && entry.alertCount == 0 { return false }
            if filters.hotDays && (entry.maxFeelsLike ?? entry.highTemperature ?? 0) < 90 { return false }
            if filters.coldDays && (entry.minFeelsLike ?? entry.lowTemperature ?? 999) > 25 { return false }
            if filters.poorAQIDays && (entry.maxAQI ?? 0) < 101 { return false }
            if filters.windyDays && (entry.maxWind ?? 0) < 30 { return false }
            return true
        }
    }

    static func monthlySummary(entries: [WeatherJournalEntry]) -> String {
        guard !entries.isEmpty else { return "No journal entries are available yet." }
        let rain = entries.reduce(0) { $0 + ($1.rainTotal ?? 0) }
        let snow = entries.reduce(0) { $0 + ($1.snowTotal ?? 0) }
        let alerts = entries.reduce(0) { $0 + $1.alertCount }
        return "\(entries.count) entries, \(WeatherFormatters.inches(rain)) rain, \(WeatherFormatters.inches(snow)) snow, \(alerts) alert references."
    }

    static func export(entries: [WeatherJournalEntry], format: String) -> URL? {
        do {
            try DesktopPresenceStorage.ensureFolder()
            let folder = DesktopPresenceStorage.folderURL.appendingPathComponent("Exports", isDirectory: true)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let filename = "weather-journal-\(Int(Date().timeIntervalSince1970)).\(format)"
            let url = folder.appendingPathComponent(filename)
            let text: String
            switch format {
            case "json":
                let data = try JSONEncoder.withWeatherDates.encode(entries)
                try data.write(to: url, options: [.atomic])
                return url
            case "md":
                text = entries.map { "# \(WeatherFormatters.fullDate($0.date))\n\n\($0.summary)\n\n- Rain: \(WeatherFormatters.inches($0.rainTotal))\n- Snow: \(WeatherFormatters.inches($0.snowTotal))\n- Source: \($0.source)\n" }.joined(separator: "\n")
            default:
                var rows = ["date,locationId,summary,high,low,rain,snow,maxWind,alerts,mainConcern,source,isCached"]
                rows += entries.map { entry in
                    [
                        WeatherFormatters.fullDate(entry.date),
                        entry.locationId,
                        entry.summary.replacingOccurrences(of: ",", with: " "),
                        WeatherFormatters.temperature(entry.highTemperature),
                        WeatherFormatters.temperature(entry.lowTemperature),
                        WeatherFormatters.inches(entry.rainTotal),
                        WeatherFormatters.inches(entry.snowTotal),
                        WeatherFormatters.wind(entry.maxWind),
                        "\(entry.alertCount)",
                        entry.mainConcern.replacingOccurrences(of: ",", with: " "),
                        entry.source.replacingOccurrences(of: ",", with: " "),
                        "\(entry.isCached)"
                    ].joined(separator: ",")
                }
                text = rows.joined(separator: "\n")
            }
            try text.write(to: url, atomically: true, encoding: .utf8)
            return url
        } catch {
            return nil
        }
    }

    private static func entry(for date: Date, snapshot: WeatherSnapshot, briefing: WeatherBriefing?, memory: WeatherMemorySummary?, threat: WeatherThreatScore, feelsLike: FeelsLikeBreakdown?, planningWindows: [PlanningWindow]) -> WeatherJournalEntry {
        let todayDaily = snapshot.daily.first { Calendar.current.isDate($0.date, inSameDayAs: date) } ?? snapshot.daily.first
        let sameDayHours = snapshot.hourly.filter { Calendar.current.isDate($0.time, inSameDayAs: date) }
        let best = planningWindows.first { $0.activityType == .overall }
        let worst = planningWindows.first { $0.activityType == .worstWeather }
        let rain = todayDaily?.rainInches
        let snow = todayDaily?.snowInches
        let maxFeels = sameDayHours.map { $0.apparentTemperatureF ?? $0.temperatureF }.max()
        let minFeels = sameDayHours.map { $0.apparentTemperatureF ?? $0.temperatureF }.min()
        let memoryNote = memory?.daysSinceRain.map { "Last measurable rain was \($0) days ago." } ?? "Rain memory unavailable."
        let summary = briefing?.summary ?? "\(WeatherFormatters.fullDate(date)) - \(WeatherFormatters.weatherCode(snapshot.current?.weatherCode)) for \(snapshot.location.displayName). High \(WeatherFormatters.temperature(todayDaily?.highF)), low \(WeatherFormatters.temperature(todayDaily?.lowF))."
        return WeatherJournalEntry(
            id: "\(snapshot.location.id)-journal-\(Int(date.timeIntervalSince1970))",
            locationId: snapshot.location.id,
            date: date,
            summary: summary,
            highTemperature: todayDaily?.highF,
            lowTemperature: todayDaily?.lowF,
            maxFeelsLike: maxFeels,
            minFeelsLike: minFeels,
            rainTotal: rain,
            snowTotal: snow,
            maxWind: sameDayHours.compactMap(\.windGustMph).max() ?? snapshot.current?.windGustMph,
            maxAQI: snapshot.aqi?.value,
            alertCount: snapshot.alerts.count,
            comfortScoreAverage: feelsLike?.comfortScore.score,
            threatScoreMax: threat.score,
            mainConcern: briefing?.mainConcern ?? threat.level,
            bestWindow: best.map { WeatherWidgetSnapshotProvider.windowTextForJournal($0) } ?? "Unavailable",
            worstWindow: worst.map { WeatherWidgetSnapshotProvider.windowTextForJournal($0) } ?? "Unavailable",
            memoryNote: memoryNote,
            source: [snapshot.current?.source, memory?.source, briefing?.sourceSummary].compactMap { $0 }.joined(separator: " + "),
            isPreliminary: Calendar.current.isDateInToday(date),
            isCached: snapshot.isCached,
            createdAt: Date(),
            updatedAt: Date()
        )
    }
}

extension WeatherWidgetSnapshotProvider {
    static func windowTextForJournal(_ window: PlanningWindow) -> String {
        guard let start = window.startTime, let end = window.endTime else { return window.label }
        return "\(WeatherFormatters.shortTime(start))-\(WeatherFormatters.shortTime(end))"
    }
}

@MainActor
struct WeatherDeepLinkRouter {
    static func route(_ destination: WeatherDeepLinkDestination, store: WeatherStore) {
        switch destination {
        case .today: store.selectedSection = .today
        case .weatherCopilot: store.selectedSection = .weatherCopilot
        case .radar: store.selectedSection = .radar
        case .alerts: store.selectedSection = .alertMap
        case .feelsLike: store.selectedSection = .feelsLike
        case .forecastConfidence: store.selectedSection = .forecastConfidence
        case .airQuality: store.selectedSection = .airQuality
        case .weatherMemory: store.selectedSection = .weatherMemory
        case .briefing: store.selectedSection = .weatherBriefing
        case .bestTime: store.selectedSection = .bestTimeToday
        case .replay: store.selectedSection = .weatherReplay
        case .journal: store.selectedSection = .weatherJournal
        case .routeWeather: store.selectedSection = .routeWeather
        case .drivingWeather: store.selectedSection = .drivingWeather
        case .tripWeather: store.selectedSection = .tripWeather
        case .outdoorPlanner: store.selectedSection = .outdoorPlanner
        case .dogWalkPlanner: store.selectedSection = .dogWalkPlanner
        case .exerciseWeather: store.selectedSection = .exerciseWeather
        case .errandPlanner: store.selectedSection = .errandPlanner
        case .savedRoutes: store.selectedSection = .savedRoutes
        case .weatherReadiness: store.selectedSection = .weatherReadiness
        }
        NSApp.activate(ignoringOtherApps: true)
    }
}

final class QuickGlanceWindowController {
    static let shared = QuickGlanceWindowController()

    func configure(window: NSWindow?, settings: DesktopPresenceSettings) {
        guard let window else { return }
        window.level = settings.quickGlanceAlwaysOnTop ? .floating : .normal
        window.alphaValue = settings.quickGlanceOpacity
        window.isMovableByWindowBackground = true
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.setFrameAutosaveName("AspenWeatherQuickGlance")
    }
}
