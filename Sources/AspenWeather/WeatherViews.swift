import SwiftUI

struct WeatherRootView: View {
    @EnvironmentObject private var store: WeatherStore

    var body: some View {
        NavigationSplitView {
            WeatherSidebarView()
                .navigationTitle("Aspen Weather")
        } detail: {
            VStack(spacing: 0) {
                WeatherTopBar()
                Divider()
                WeatherPhaseBanner()
                WeatherDetailRouter(section: store.selectedSection)
            }
            .background(Color(nsColor: .windowBackgroundColor))
        }
        .navigationSplitViewStyle(.balanced)
    }
}

private struct WeatherSidebarView: View {
    @EnvironmentObject private var store: WeatherStore

    private let forecastSections: [WeatherSection] = [.today, .weatherCopilot, .weatherBriefing, .forecastIntelligence, .forecastConfidence, .bestTimeToday, .weatherTimeline, .feelsLike, .hourly, .daily, .radar, .stormMap, .alertMap, .savedLocationRiskMap, .radarTimeline, .weatherReplay, .mapLayers, .radarSettings, .severeAlerts, .stormTracker, .airQuality]
    private let plannerSections: [WeatherSection] = [.routeWeather, .drivingWeather, .tripWeather, .outdoorPlanner, .dogWalkPlanner, .exerciseWeather, .errandPlanner, .savedRoutes, .weatherReadiness]
    private let memorySections: [WeatherSection] = [.weatherMemory, .weatherJournal, .rainHistory, .snowHistory, .precipitationCalendar, .climateComparison]
    private let appSections: [WeatherSection] = [.smartNotifications, .savedLocations, .settings, .dataSources]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                sidebarGroup("Forecast", forecastSections)
                sidebarGroup("Planner", plannerSections)
                sidebarGroup("History", memorySections)
                sidebarGroup("App", appSections)
            }
            .padding(14)
        }
        .frame(minWidth: 250)
    }

    private func sidebarGroup(_ title: String, _ sections: [WeatherSection]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
                .textCase(.uppercase)
            ForEach(sections) { section in
                Button {
                    store.selectedSection = section
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: section.symbol)
                            .frame(width: 20)
                        Text(section.title)
                            .lineLimit(1)
                        Spacer()
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(store.selectedSection == section ? Color.accentColor.opacity(0.15) : Color.clear, in: RoundedRectangle(cornerRadius: 8))
                }
                .buttonStyle(.plain)
            }
        }
    }
}

private struct WeatherTopBar: View {
    @EnvironmentObject private var store: WeatherStore

    var body: some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text(store.primaryLocationName)
                    .font(.title2.weight(.semibold))
                    .lineLimit(1)
                Text(store.cacheStatusText)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if case .loading = store.phase {
                ProgressView()
                    .controlSize(.small)
            }
            Button {
                Task { await store.refresh(reason: "toolbar") }
            } label: {
                Label("Refresh", systemImage: "arrow.clockwise")
            }
            .disabled(!store.canRefresh)
            Button {
                store.selectedSection = .savedLocations
            } label: {
                Label("Locations", systemImage: "mappin.and.ellipse")
            }
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 14)
    }
}

private struct WeatherPhaseBanner: View {
    @EnvironmentObject private var store: WeatherStore

    var body: some View {
        switch store.phase {
        case .idle, .loaded:
            EmptyView()
        case .loading:
            banner("Loading live weather", "Open-Meteo, NWS alerts, and RainViewer radar are being refreshed.", .blue, "arrow.triangle.2.circlepath")
        case .empty(let message):
            banner("Location needed", message, .orange, "mappin.slash")
        case .offlineCached(let message):
            banner("Cached data", message, .blue, "externaldrive.fill")
        case .failed(let message):
            banner("Weather refresh failed", message, .red, "exclamationmark.triangle.fill")
        }
    }

    private func banner(_ title: String, _ detail: String, _ color: Color, _ symbol: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: symbol)
                .foregroundStyle(color)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
            Spacer()
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 10)
        .background(color.opacity(0.10))
    }
}

private struct WeatherDetailRouter: View {
    let section: WeatherSection

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                switch section {
                case .today:
                    TodayWeatherPage()
                case .weatherCopilot:
                    WeatherCopilotPage()
                case .weatherBriefing:
                    WeatherBriefingPage()
                case .forecastIntelligence:
                    ForecastIntelligencePage()
                case .smartNotifications:
                    SmartNotificationsPage()
                case .forecastConfidence:
                    ForecastConfidencePage()
                case .bestTimeToday:
                    BestTimeTodayPage()
                case .weatherTimeline:
                    WeatherTimelinePage()
                case .feelsLike:
                    FeelsLikePage()
                case .hourly:
                    HourlyForecastPage()
                case .daily:
                    DailyForecastPage()
                case .radar:
                    LiveRadarWorkspacePage()
                case .stormMap:
                    StormMapPage()
                case .alertMap:
                    AlertMapPage()
                case .savedLocationRiskMap:
                    SavedLocationRiskMapPage()
                case .radarTimeline:
                    RadarTimelinePage()
                case .weatherReplay:
                    WeatherReplayPage()
                case .mapLayers:
                    MapLayersPage()
                case .radarSettings:
                    RadarSettingsPage()
                case .routeWeather:
                    RouteWeatherPage()
                case .tripWeather:
                    TripWeatherPage()
                case .outdoorPlanner:
                    OutdoorPlannerPage()
                case .dogWalkPlanner:
                    DogWalkPlannerPage()
                case .drivingWeather:
                    DrivingWeatherPage()
                case .exerciseWeather:
                    ExerciseWeatherPage()
                case .errandPlanner:
                    ErrandPlannerPage()
                case .savedRoutes:
                    SavedRoutesPage()
                case .weatherReadiness:
                    WeatherReadinessPage()
                case .severeAlerts:
                    SevereAlertsPage()
                case .stormTracker:
                    StormTrackerPage()
                case .airQuality:
                    AirQualityPage()
                case .weatherMemory:
                    WeatherMemoryPage()
                case .weatherJournal:
                    WeatherJournalPage()
                case .rainHistory:
                    RainHistoryPage()
                case .snowHistory:
                    SnowHistoryPage()
                case .precipitationCalendar:
                    PrecipitationCalendarPage()
                case .climateComparison:
                    ClimateComparisonPage()
                case .savedLocations:
                    SavedLocationsPage()
                case .settings:
                    WeatherSettingsPage()
                case .dataSources:
                    DataSourcesPage()
                }
            }
            .padding(22)
            .frame(maxWidth: 1180, alignment: .leading)
        }
    }
}

private struct TodayWeatherPage: View {
    @EnvironmentObject private var store: WeatherStore

    var body: some View {
        WeatherPageHeader(title: "Today", subtitle: store.primaryLocationName, symbol: "sun.max.fill")
        if let current = store.current {
            if store.desktopPresenceSettings.dynamicTodayBackgroundEnabled {
                CinematicWeatherHeroView()
            }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 260), spacing: 14)], spacing: 14) {
                WeatherCard("Current Conditions", symbol: "thermometer.medium", tint: .orange) {
                    VStack(alignment: .leading, spacing: 12) {
                        Text(WeatherFormatters.temperature(current.temperatureF))
                            .font(.system(size: 60, weight: .bold, design: .rounded))
                            .lineLimit(1)
                        Text(WeatherFormatters.weatherCode(current.weatherCode))
                            .font(.title3.weight(.semibold))
                        Text("Feels like \(WeatherFormatters.temperature(current.apparentTemperatureF ?? current.temperatureF))")
                            .foregroundStyle(.secondary)
                        ProviderFootnote(source: current.source, quality: current.quality)
                    }
                }
                WeatherCard("Threat Score", symbol: "shield.lefthalf.filled", tint: store.threatScore.score > 60 ? .red : .green) {
                    RiskScoreView(score: store.threatScore.score, level: store.threatScore.level, detail: store.threatScore.explanation)
                }
                WeatherCard("Rain Memory", symbol: "drop.fill", tint: .blue) {
                    if let memory = store.weatherMemorySummary {
                        MetricStack(items: [
                            ("Today", WeatherFormatters.inches(memory.rainToday)),
                            ("Last 7 days", WeatherFormatters.inches(memory.rainLast7Days)),
                            ("This month", WeatherFormatters.inches(memory.rainThisMonth))
                        ])
                    } else {
                        EmptyInlineState("Rain history loads after a forecast refresh.")
                    }
                }
            }

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 170), spacing: 12)], spacing: 12) {
                MetricTile(title: "Humidity", value: WeatherFormatters.percent(current.humidity), symbol: "humidity.fill", tint: .teal)
                MetricTile(title: "Wind", value: WeatherFormatters.wind(current.windSpeedMph), detail: WeatherFormatters.compass(current.windDirection), symbol: "wind", tint: .cyan)
                MetricTile(title: "Gusts", value: WeatherFormatters.wind(current.windGustMph), symbol: "tornado", tint: .purple)
                MetricTile(title: "Pressure", value: WeatherFormatters.pressure(current.pressureInHg), symbol: "barometer", tint: .indigo)
                MetricTile(title: "Visibility", value: WeatherFormatters.miles(current.visibilityMiles), symbol: "eye.fill", tint: .green)
                MetricTile(title: "UV Index", value: current.uvIndex.map { String(format: "%.1f", $0) } ?? "Unavailable", symbol: "sun.max.trianglebadge.exclamationmark", tint: .yellow)
            }

            if !store.alerts.isEmpty {
                AlertSummaryStrip(alerts: store.alerts)
            }
            WeatherCopilotTodayCard()
            TodayIntelligencePreviewGrid()
            TodayRadarPreviewGrid()
            DesktopPresenceTodayGrid()
            RouteOutdoorTodayGrid()
            ForecastStrip(daily: Array(store.daily.prefix(7)))
        } else {
            EmptyWeatherState(title: "No current weather loaded", detail: "Add a location or refresh an existing saved location to load the live weather snapshot.", symbol: "cloud.sun")
        }
    }
}

private struct FeelsLikePage: View {
    @EnvironmentObject private var store: WeatherStore

    var body: some View {
        WeatherPageHeader(title: "Feels Like", subtitle: "Heat index, wind chill, humidity, UV, AQI, and alert pressure", symbol: "thermometer.sun.fill")
        if let breakdown = store.feelsLikeBreakdown {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 230), spacing: 14)], spacing: 14) {
                MetricTile(title: "Actual", value: WeatherFormatters.temperature(breakdown.actualTemperatureF), symbol: "thermometer", tint: .secondary)
                MetricTile(title: "Feels Like", value: WeatherFormatters.temperature(breakdown.apparentTemperatureF), detail: breakdown.mainReason, symbol: "thermometer.sun.fill", tint: .orange)
                MetricTile(title: "Comfort", value: "\(breakdown.comfortScore.score)", detail: breakdown.comfortScore.label, symbol: "figure.walk", tint: .green)
                MetricTile(title: "Confidence", value: "\(Int(round(breakdown.confidence * 100)))%", detail: breakdown.isEstimated ? "Estimated" : "Provider apparent temp", symbol: "checkmark.seal.fill", tint: .blue)
            }
            WeatherCard("Why It Feels This Way", symbol: "text.bubble.fill", tint: .orange) {
                VStack(alignment: .leading, spacing: 10) {
                    Text(breakdown.explanation)
                    ForEach(breakdown.recommendations, id: \.self) { item in
                        Label(item, systemImage: "checkmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                }
            }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 280), spacing: 14)], spacing: 14) {
                DetailBlock(title: "Heat Index", value: breakdown.heatIndex.heatIndexF.map(WeatherFormatters.temperature) ?? "Not active", detail: breakdown.heatIndex.explanation, tint: .red)
                DetailBlock(title: "Wind Chill", value: breakdown.windChill.windChillF.map(WeatherFormatters.temperature) ?? "Not active", detail: breakdown.windChill.explanation, tint: .cyan)
                DetailBlock(title: "Humidity", value: breakdown.humidity.label, detail: breakdown.humidity.explanation, tint: .teal)
            }
            TimelineList(points: store.feelsLikeTimeline)
        } else {
            EmptyWeatherState(title: "Feels-like analysis unavailable", detail: "Load current weather to calculate heat index, wind chill, humidity comfort, and outdoor comfort score.", symbol: "thermometer.sun")
        }
    }
}

private struct HourlyForecastPage: View {
    @EnvironmentObject private var store: WeatherStore

    var body: some View {
        WeatherPageHeader(title: "Hourly", subtitle: "Next 48 loaded hours from Open-Meteo", symbol: "clock.fill")
        if store.hourly.isEmpty {
            EmptyWeatherState(title: "No hourly forecast loaded", detail: "Refresh a saved location to load hourly forecast data.", symbol: "clock")
        } else {
            LazyVStack(spacing: 8) {
                ForEach(store.hourly.prefix(48)) { hour in
                    ForecastRow(
                        title: WeatherFormatters.shortTime(hour.time),
                        subtitle: WeatherFormatters.weatherCode(hour.weatherCode),
                        values: [
                            WeatherFormatters.temperature(hour.temperatureF),
                            "Feels \(WeatherFormatters.temperature(hour.apparentTemperatureF ?? hour.temperatureF))",
                            "Rain \(WeatherFormatters.percent(hour.precipitationProbability))",
                            WeatherFormatters.wind(hour.windSpeedMph)
                        ],
                        symbol: "clock.fill"
                    )
                }
            }
        }
    }
}

private struct DailyForecastPage: View {
    @EnvironmentObject private var store: WeatherStore

    var body: some View {
        WeatherPageHeader(title: "Daily Forecast", subtitle: "Daily highs, lows, precipitation, sunrise, and sunset", symbol: "calendar")
        if store.daily.isEmpty {
            EmptyWeatherState(title: "No daily forecast loaded", detail: "Refresh a saved location to load the 16-day forecast and recent daily record.", symbol: "calendar")
        } else {
            LazyVStack(spacing: 10) {
                ForEach(store.daily) { day in
                    ForecastRow(
                        title: WeatherFormatters.day(day.date),
                        subtitle: WeatherFormatters.weatherCode(day.weatherCode),
                        values: [
                            "High \(WeatherFormatters.temperature(day.highF))",
                            "Low \(WeatherFormatters.temperature(day.lowF))",
                            "Rain \(WeatherFormatters.inches(day.rainInches))",
                            "Snow \(WeatherFormatters.inches(day.snowInches))",
                            "Sunrise \(WeatherFormatters.shortTime(day.sunrise))",
                            "Sunset \(WeatherFormatters.shortTime(day.sunset))"
                        ],
                        symbol: "calendar"
                    )
                }
            }
        }
    }
}

private struct RadarPage: View {
    @EnvironmentObject private var store: WeatherStore
    @State private var selectedFrameID: String?

    private var selectedFrame: RadarFrame? {
        if let selectedFrameID, let frame = store.radarFrames.first(where: { $0.id == selectedFrameID }) {
            return frame
        }
        return store.radarFrames.last
    }

    var body: some View {
        WeatherPageHeader(title: "Radar", subtitle: "Live RainViewer frames, labeled separately from official alerts", symbol: "map.fill")
        if let frame = selectedFrame, let url = radarTileURL(frame: frame) {
            WeatherCard("Radar Tile Near \(store.primaryLocationName)", symbol: "map.fill", tint: .blue) {
                VStack(alignment: .leading, spacing: 12) {
                    AsyncImage(url: url) { phase in
                        switch phase {
                        case .empty:
                            ProgressView()
                                .frame(maxWidth: .infinity, minHeight: 320)
                        case .success(let image):
                            image
                                .resizable()
                                .interpolation(.none)
                                .scaledToFit()
                                .frame(maxWidth: .infinity, minHeight: 320, maxHeight: 420)
                                .background(Color.black.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))
                        case .failure:
                            EmptyInlineState("The RainViewer catalog loaded, but this map tile did not render.")
                                .frame(maxWidth: .infinity, minHeight: 220)
                        @unknown default:
                            EmptyInlineState("Radar tile state is unavailable.")
                        }
                    }
                    Text("Frame time: \(WeatherFormatters.shortTime(frame.time))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            WeatherCard("Frame Loop", symbol: "film.stack.fill", tint: .purple) {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 120), spacing: 8)], spacing: 8) {
                    ForEach(store.radarFrames) { frame in
                        Button {
                            selectedFrameID = frame.id
                        } label: {
                            Text(WeatherFormatters.shortTime(frame.time))
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                    }
                }
            }
        } else {
            EmptyWeatherState(title: "Radar unavailable", detail: "RainViewer frames have not loaded yet. Refresh will try again without inventing radar imagery.", symbol: "map")
        }
    }

    private func radarTileURL(frame: RadarFrame) -> URL? {
        guard let location = store.selectedLocation ?? store.snapshot?.location else { return nil }
        let zoom = 6
        let latRad = location.latitude * Double.pi / 180.0
        let tileCount = pow(2.0, Double(zoom))
        let x = Int(((location.longitude + 180.0) / 360.0) * tileCount)
        let mercator = log(tan(latRad) + 1.0 / cos(latRad))
        let y = Int(((1.0 - mercator / Double.pi) / 2.0) * tileCount)
        let maxTile = Int(tileCount) - 1
        let clampedX = min(max(x, 0), maxTile)
        let clampedY = min(max(y, 0), maxTile)
        let urlString = frame.tileTemplate
            .replacingOccurrences(of: "{z}", with: "\(zoom)")
            .replacingOccurrences(of: "{x}", with: "\(clampedX)")
            .replacingOccurrences(of: "{y}", with: "\(clampedY)")
        return URL(string: urlString)
    }
}

private struct SevereAlertsPage: View {
    @EnvironmentObject private var store: WeatherStore

    var body: some View {
        WeatherPageHeader(title: "Severe Alerts", subtitle: "Official National Weather Service active alerts where available", symbol: "exclamationmark.triangle.fill")
        if store.alerts.isEmpty {
            EmptyWeatherState(title: "No active NWS alerts loaded", detail: "This can mean no current alerts, or that the selected location is outside NWS coverage.", symbol: "checkmark.shield")
        } else {
            LazyVStack(spacing: 12) {
                ForEach(store.alerts) { alert in
                    WeatherCard(alert.event, symbol: alert.isSevere ? "exclamationmark.triangle.fill" : "info.circle.fill", tint: alert.isSevere ? .red : .orange) {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(alert.headline)
                                .font(.headline)
                            Text(alert.area)
                                .foregroundStyle(.secondary)
                            Text(alert.description)
                                .lineLimit(6)
                            if let instruction = alert.instruction, !instruction.isEmpty {
                                Text(instruction)
                                    .font(.callout.weight(.semibold))
                            }
                            Text("\(alert.severity) severity, \(alert.urgency) urgency. Ends \(WeatherFormatters.fullDate(alert.endsAt)).")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
    }
}

private struct StormTrackerPage: View {
    @EnvironmentObject private var store: WeatherStore

    var body: some View {
        WeatherPageHeader(title: "Storm Tracker", subtitle: "Local risk drivers from alerts, wind, precipitation, temperature, and AQI", symbol: "cloud.bolt.rain.fill")
        WeatherCard("Threat Score", symbol: "shield.lefthalf.filled", tint: store.threatScore.score > 60 ? .red : .orange) {
            RiskScoreView(score: store.threatScore.score, level: store.threatScore.level, detail: store.threatScore.explanation)
            if !store.threatScore.drivers.isEmpty {
                Divider()
                ForEach(store.threatScore.drivers, id: \.self) { driver in
                    Label(driver, systemImage: "exclamationmark.circle.fill")
                }
            }
        }
        WeatherCard("Next Hours To Watch", symbol: "wind", tint: .cyan) {
            LazyVStack(spacing: 8) {
                ForEach(store.hourly.prefix(12)) { hour in
                    ForecastRow(
                        title: WeatherFormatters.shortTime(hour.time),
                        subtitle: WeatherFormatters.weatherCode(hour.weatherCode),
                        values: [
                            WeatherFormatters.temperature(hour.apparentTemperatureF ?? hour.temperatureF),
                            "Rain \(WeatherFormatters.inches(hour.precipitationInches))",
                            "Gust \(WeatherFormatters.wind(hour.windGustMph))"
                        ],
                        symbol: "cloud.rain.fill"
                    )
                }
            }
        }
    }
}

private struct AirQualityPage: View {
    @EnvironmentObject private var store: WeatherStore

    var body: some View {
        let aqi = store.aqiReading
        WeatherPageHeader(title: "Air Quality", subtitle: "AirNow status is explicit so missing keys do not become fake AQI", symbol: "aqi.medium")
        WeatherCard("AQI", symbol: "aqi.medium", tint: aqi.value == nil ? .orange : .green) {
            VStack(alignment: .leading, spacing: 12) {
                Text(aqi.value.map { String($0) } ?? "Unavailable")
                    .font(.system(size: 52, weight: .bold, design: .rounded))
                Text(aqi.category)
                    .font(.title3.weight(.semibold))
                Text(aqi.recommendation)
                    .foregroundStyle(.secondary)
                ProviderFootnote(source: aqi.source, quality: aqi.quality)
            }
        }
        DataSourcesPage(filter: .airNow)
    }
}

private struct WeatherMemoryPage: View {
    @EnvironmentObject private var store: WeatherStore

    var body: some View {
        WeatherPageHeader(title: "Weather Memory", subtitle: "Recent daily rain and snow memory from the loaded daily record", symbol: "clock.arrow.circlepath")
        if let memory = store.weatherMemorySummary {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 190), spacing: 12)], spacing: 12) {
                MetricTile(title: "Last rain", value: memory.daysSinceRain.map { "\($0)d ago" } ?? "No rain", detail: WeatherFormatters.inches(memory.lastRainAmount), symbol: "drop.fill", tint: .blue)
                MetricTile(title: "Last snow", value: memory.daysSinceSnow.map { "\($0)d ago" } ?? "No snow", detail: WeatherFormatters.inches(memory.lastSnowAmount), symbol: "snowflake", tint: .cyan)
                MetricTile(title: "Rain this week", value: WeatherFormatters.inches(memory.rainThisWeek), symbol: "calendar.badge.clock", tint: .teal)
                MetricTile(title: "Rain this month", value: WeatherFormatters.inches(memory.rainThisMonth), symbol: "calendar", tint: .indigo)
                MetricTile(title: "Snow season", value: WeatherFormatters.inches(memory.snowThisSeason), symbol: "mountain.2.fill", tint: .mint)
                MetricTile(title: "Dry streak", value: "\(memory.longestDryStreak)d", symbol: "sun.max.fill", tint: .yellow)
            }
            ProviderFootnote(source: memory.source, quality: memory.quality)
        } else {
            EmptyWeatherState(title: "No weather memory yet", detail: "Load a location to create rain, snow, wet-streak, and dry-streak memory from provider records.", symbol: "clock.arrow.circlepath")
        }
    }
}

private struct RainHistoryPage: View {
    @EnvironmentObject private var store: WeatherStore

    var body: some View {
        WeatherPageHeader(title: "Rain History", subtitle: "Daily rain records and event grouping", symbol: "drop.fill")
        HistorySummary(type: .rain)
        HistoryRecordList(records: store.precipitationRecords.filter { $0.rainInches >= PrecipitationHistoryService.measurableRain }, value: \.rainInches, emptyTitle: "No measurable rain in the loaded record")
    }
}

private struct SnowHistoryPage: View {
    @EnvironmentObject private var store: WeatherStore

    var body: some View {
        WeatherPageHeader(title: "Snow History", subtitle: "Daily snow records and season totals", symbol: "snowflake")
        HistorySummary(type: .snow)
        HistoryRecordList(records: store.precipitationRecords.filter { $0.snowInches >= PrecipitationHistoryService.measurableSnow }, value: \.snowInches, emptyTitle: "No measurable snow in the loaded record")
    }
}

private struct HistorySummary: View {
    @EnvironmentObject private var store: WeatherStore
    let type: PrecipitationType

    var body: some View {
        if let memory = store.weatherMemorySummary {
            let isRain = type == .rain
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 180), spacing: 12)], spacing: 12) {
                MetricTile(title: isRain ? "Today" : "Today", value: WeatherFormatters.inches(isRain ? memory.rainToday : memory.snowToday), symbol: isRain ? "drop.fill" : "snowflake", tint: isRain ? .blue : .cyan)
                MetricTile(title: "This week", value: WeatherFormatters.inches(isRain ? memory.rainThisWeek : memory.snowThisWeek), symbol: "calendar.badge.clock", tint: .teal)
                MetricTile(title: "This month", value: WeatherFormatters.inches(isRain ? memory.rainThisMonth : memory.snowThisMonth), symbol: "calendar", tint: .indigo)
                MetricTile(title: isRain ? "Rainy days" : "Snowy days", value: "\(isRain ? memory.rainyDaysThisMonth : memory.snowyDaysThisSeason)", symbol: "number.circle.fill", tint: .purple)
            }
        }
    }
}

private struct HistoryRecordList: View {
    let records: [PrecipitationRecord]
    let value: KeyPath<PrecipitationRecord, Double>
    let emptyTitle: String

    var body: some View {
        if records.isEmpty {
            EmptyWeatherState(title: emptyTitle, detail: "The app keeps this empty rather than inventing a storm record.", symbol: "tray")
        } else {
            WeatherCard("Daily Records", symbol: "chart.bar.fill", tint: .blue) {
                LazyVStack(spacing: 8) {
                    ForEach(records.sorted(by: { $0.date > $1.date }).prefix(80)) { record in
                        HStack(spacing: 12) {
                            Text(WeatherFormatters.day(record.date))
                                .frame(width: 120, alignment: .leading)
                            GeometryReader { geometry in
                                let width = min(geometry.size.width, max(CGFloat(8), geometry.size.width * CGFloat(min(record[keyPath: value] / 3.0, 1.0))))
                                RoundedRectangle(cornerRadius: 4)
                                    .fill(record.precipitationType == .snow ? Color.cyan : Color.blue)
                                    .frame(width: width, height: 10)
                                    .frame(maxHeight: .infinity, alignment: .center)
                            }
                            .frame(height: 18)
                            Text(WeatherFormatters.inches(record[keyPath: value]))
                                .font(.callout.monospacedDigit())
                                .frame(width: 78, alignment: .trailing)
                        }
                    }
                }
            }
        }
    }
}

private struct PrecipitationCalendarPage: View {
    @EnvironmentObject private var store: WeatherStore

    private let columns = Array(repeating: GridItem(.flexible(minimum: 70), spacing: 8), count: 7)

    var body: some View {
        WeatherPageHeader(title: "Precipitation Calendar", subtitle: "Daily rain and snow by month", symbol: "calendar.badge.clock")
        WeatherCard("Calendar", symbol: "calendar", tint: .indigo) {
            VStack(spacing: 14) {
                HStack {
                    Button {
                        moveMonth(-1)
                    } label: {
                        Image(systemName: "chevron.left")
                    }
                    Text(WeatherFormatters.month(store.selectedCalendarDate))
                        .font(.title3.weight(.semibold))
                        .frame(maxWidth: .infinity)
                    Button {
                        moveMonth(1)
                    } label: {
                        Image(systemName: "chevron.right")
                    }
                }
                LazyVGrid(columns: columns, spacing: 8) {
                    ForEach(["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"], id: \.self) { day in
                        Text(day)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                    ForEach(calendarDays.indices, id: \.self) { index in
                        CalendarDayCell(date: calendarDays[index], record: calendarDays[index].flatMap(recordForDate))
                    }
                }
            }
        }
    }

    private var calendarDays: [Date?] {
        let calendar = Calendar.current
        guard let interval = calendar.dateInterval(of: .month, for: store.selectedCalendarDate),
              let range = calendar.range(of: .day, in: .month, for: interval.start)
        else { return [] }
        let firstWeekday = calendar.component(.weekday, from: interval.start) - 1
        let dates = range.compactMap { day -> Date? in
            calendar.date(byAdding: .day, value: day - 1, to: interval.start)
        }
        return Array(repeating: nil, count: firstWeekday) + dates
    }

    private func recordForDate(_ date: Date) -> PrecipitationRecord? {
        store.precipitationRecords.first { Calendar.current.isDate($0.date, inSameDayAs: date) }
    }

    private func moveMonth(_ delta: Int) {
        store.selectedCalendarDate = Calendar.current.date(byAdding: .month, value: delta, to: store.selectedCalendarDate) ?? store.selectedCalendarDate
    }
}

private struct CalendarDayCell: View {
    let date: Date?
    let record: PrecipitationRecord?

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(dayText)
                .font(.caption.weight(.semibold))
            Spacer(minLength: 4)
            Text(amountText)
                .font(.caption2.monospacedDigit())
                .foregroundStyle(.secondary)
        }
        .padding(8)
        .frame(minHeight: 68, alignment: .topLeading)
        .background(cellColor.opacity(date == nil ? 0.05 : 0.16), in: RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(cellColor.opacity(0.25)))
    }

    private var dayText: String {
        guard let date else { return "" }
        return "\(Calendar.current.component(.day, from: date))"
    }

    private var amountText: String {
        guard let record else { return "0.00" }
        if record.snowInches >= PrecipitationHistoryService.measurableSnow {
            return WeatherFormatters.inches(record.snowInches)
        }
        return WeatherFormatters.inches(record.rainInches)
    }

    private var cellColor: Color {
        guard let record else { return .secondary }
        switch record.precipitationType {
        case .rain: return .blue
        case .snow: return .cyan
        case .mixed: return .purple
        case .dry: return .secondary
        }
    }
}

private struct ClimateComparisonPage: View {
    @EnvironmentObject private var store: WeatherStore

    var body: some View {
        WeatherPageHeader(title: "Climate Comparison", subtitle: "Recent local memory plus explicit climate-normal status", symbol: "chart.line.uptrend.xyaxis")
        let comparison = store.climateComparison
        WeatherCard(comparison.title, symbol: "chart.line.uptrend.xyaxis", tint: .orange) {
            VStack(alignment: .leading, spacing: 10) {
                Text(comparison.detail)
                ProviderFootnote(source: comparison.source, quality: comparison.quality)
            }
        }
        if let memory = store.weatherMemorySummary {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 190), spacing: 12)], spacing: 12) {
                MetricTile(title: "Last 30 days rain", value: WeatherFormatters.inches(memory.rainLast30Days), symbol: "drop.fill", tint: .blue)
                MetricTile(title: "Last 90 days rain", value: WeatherFormatters.inches(memory.rainLast90Days), symbol: "cloud.rain.fill", tint: .teal)
                MetricTile(title: "Wettest day", value: memory.wettestDayThisYear.map { WeatherFormatters.inches($0.rainInches) } ?? "Unavailable", detail: memory.wettestDayThisYear.map { WeatherFormatters.day($0.date) }, symbol: "chart.bar.fill", tint: .indigo)
                MetricTile(title: "Wettest month", value: memory.wettestMonthThisYear ?? "Unavailable", symbol: "calendar", tint: .purple)
            }
        }
    }
}

private struct SavedLocationsPage: View {
    @EnvironmentObject private var store: WeatherStore

    var body: some View {
        WeatherPageHeader(title: "Saved Locations", subtitle: "Search, save, select, and remove weather locations", symbol: "mappin.and.ellipse")
        WeatherCard("Search", symbol: "magnifyingglass", tint: .blue) {
            HStack {
                TextField("City, ZIP, or place name", text: $store.searchQuery)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit {
                        Task { await store.searchLocations() }
                    }
                Button {
                    Task { await store.searchLocations() }
                } label: {
                    Label("Search", systemImage: "magnifyingglass")
                }
                .disabled(store.searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).count < 2 || store.isSearching)
            }
            if store.isSearching {
                ProgressView()
                    .padding(.top, 8)
            }
            ForEach(store.searchResults) { result in
                HStack {
                    VStack(alignment: .leading) {
                        Text(result.name)
                            .font(.headline)
                        Text([result.admin1, result.country].compactMap { $0 }.joined(separator: ", "))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button {
                        Task { await store.addLocation(result) }
                    } label: {
                        Label("Add", systemImage: "plus.circle.fill")
                    }
                }
                .padding(.vertical, 6)
            }
        }
        WeatherCard("Saved", symbol: "bookmark.fill", tint: .green) {
            if store.savedLocations.isEmpty {
                EmptyInlineState("No saved locations yet.")
            } else {
                LazyVStack(spacing: 8) {
                    ForEach(store.savedLocations) { location in
                        HStack(spacing: 12) {
                            VStack(alignment: .leading, spacing: 2) {
                                HStack {
                                    Text(location.displayName)
                                        .font(.headline)
                                    if location.isHome {
                                        Label("Home", systemImage: "house.fill")
                                            .font(.caption)
                                            .foregroundStyle(.green)
                                    }
                                }
                                Text("\(String(format: "%.4f", location.latitude)), \(String(format: "%.4f", location.longitude))")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button {
                                Task { await store.selectLocation(location) }
                            } label: {
                                Label("Load", systemImage: "arrow.right.circle")
                            }
                            Button {
                                store.setHome(location)
                            } label: {
                                Image(systemName: "house")
                            }
                            Button(role: .destructive) {
                                store.removeLocation(location)
                            } label: {
                                Image(systemName: "trash")
                            }
                        }
                        .padding(10)
                        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
                    }
                }
            }
        }
    }
}

struct WeatherSettingsPage: View {
    @EnvironmentObject private var store: WeatherStore

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            WeatherPageHeader(title: "Settings", subtitle: "Local-only preferences for the standalone weather app", symbol: "gearshape.fill")
            WeatherCard("Refresh", symbol: "arrow.clockwise", tint: .blue) {
                Toggle("Auto refresh", isOn: $store.autoRefreshEnabled)
                HStack {
                    Text("Refresh interval")
                    Slider(value: $store.refreshMinutes, in: 5...60, step: 5)
                    Text("\(Int(store.refreshMinutes)) min")
                        .frame(width: 64, alignment: .trailing)
                }
            }
            WeatherCard("Alerts", symbol: "bell.badge.fill", tint: .orange) {
                Toggle("Severe notification prompts", isOn: $store.severeNotificationPromptsEnabled)
                Text("Native notification delivery is not enabled until permissions and scheduling are wired. Alert data still appears in the app.")
                    .foregroundStyle(.secondary)
            }
            WeatherCard("Display", symbol: "sidebar.left", tint: .purple) {
                Toggle("Compact forecast rows", isOn: $store.prefersCompactRows)
            }
            ForecastIntelligenceSettingsSection()
            PlanningSettingsSection()
            NotificationSettingsSection()
            DesktopPresenceSettingsView()
            RouteOutdoorPlannerSettingsView()
            DataSourcesPage()
        }
    }
}

private struct DataSourcesPage: View {
    @EnvironmentObject private var store: WeatherStore
    var filter: WeatherProviderKind?

    init(filter: WeatherProviderKind? = nil) {
        self.filter = filter
    }

    var body: some View {
        WeatherPageHeader(title: filter == nil ? "Data Sources" : "Provider Status", subtitle: "Live, cached, unavailable, and missing-key states", symbol: "antenna.radiowaves.left.and.right")
        WeatherCard("Provider Health", symbol: "antenna.radiowaves.left.and.right", tint: .green) {
            LazyVStack(spacing: 10) {
                ForEach(store.providerStatuses.filter { filter == nil || $0.kind == filter }) { status in
                    ProviderStatusRow(status: status)
                }
            }
        }
        WeatherCard("Cache", symbol: "externaldrive.fill", tint: .blue) {
            Text(store.cacheStatusText)
                .foregroundStyle(.secondary)
        }
    }
}

private struct WeatherPageHeader: View {
    let title: String
    let subtitle: String
    let symbol: String

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.title2)
                .foregroundStyle(Color.accentColor)
                .frame(width: 34, height: 34)
                .background(Color.accentColor.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.largeTitle.weight(.bold))
                    .lineLimit(1)
                Text(subtitle)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
        }
    }
}

private struct WeatherCard<Content: View>: View {
    private let title: String?
    private let symbol: String?
    private let tint: Color
    private let content: Content

    init(_ title: String? = nil, symbol: String? = nil, tint: Color = .blue, @ViewBuilder content: () -> Content) {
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
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Color.primary.opacity(0.08)))
    }
}

private struct MetricTile: View {
    let title: String
    let value: String
    var detail: String?
    let symbol: String
    let tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: symbol)
                    .foregroundStyle(tint)
                Text(title)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
            }
            Text(value)
                .font(.title2.weight(.bold))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            if let detail, !detail.isEmpty {
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
        }
        .padding(12)
        .frame(minHeight: 110, alignment: .topLeading)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(tint.opacity(0.22)))
    }
}

private struct DetailBlock: View {
    let title: String
    let value: String
    let detail: String
    let tint: Color

    var body: some View {
        WeatherCard(title, symbol: "info.circle.fill", tint: tint) {
            Text(value)
                .font(.title2.weight(.bold))
            Text(detail)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

private struct MetricStack: View {
    let items: [(String, String)]

    var body: some View {
        VStack(spacing: 8) {
            ForEach(items, id: \.0) { item in
                HStack {
                    Text(item.0)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text(item.1)
                        .font(.callout.monospacedDigit().weight(.semibold))
                }
            }
        }
    }
}

private struct ForecastRow: View {
    let title: String
    let subtitle: String
    let values: [String]
    let symbol: String

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: symbol)
                .foregroundStyle(.tint)
                .frame(width: 26)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.headline)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 12)
            HStack(spacing: 8) {
                ForEach(values, id: \.self) { value in
                    Text(value)
                        .font(.callout.monospacedDigit())
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 6))
                }
            }
        }
        .padding(10)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 8))
    }
}

private struct ForecastStrip: View {
    let daily: [DailyForecast]

    var body: some View {
        WeatherCard("Next Days", symbol: "calendar", tint: .indigo) {
            if daily.isEmpty {
                EmptyInlineState("Daily forecast is not loaded.")
            } else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 132), spacing: 10)], spacing: 10) {
                    ForEach(daily) { day in
                        VStack(spacing: 6) {
                            Text(WeatherFormatters.day(day.date))
                                .font(.caption.weight(.semibold))
                            Text(WeatherFormatters.weatherCode(day.weatherCode))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                            Text("\(WeatherFormatters.temperature(day.highF)) / \(WeatherFormatters.temperature(day.lowF))")
                                .font(.callout.monospacedDigit().weight(.semibold))
                            Text(WeatherFormatters.inches(day.precipitationInches))
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                        .padding(10)
                        .frame(maxWidth: .infinity, minHeight: 116)
                        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
                    }
                }
            }
        }
    }
}

private struct AlertSummaryStrip: View {
    let alerts: [WeatherAlert]

    var body: some View {
        WeatherCard("Active Alerts", symbol: "exclamationmark.triangle.fill", tint: alerts.contains(where: \.isSevere) ? .red : .orange) {
            ForEach(alerts.prefix(3)) { alert in
                HStack {
                    Image(systemName: alert.isSevere ? "exclamationmark.triangle.fill" : "info.circle.fill")
                        .foregroundStyle(alert.isSevere ? .red : .orange)
                    VStack(alignment: .leading) {
                        Text(alert.event)
                            .font(.headline)
                        Text(alert.headline)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                    }
                }
            }
        }
    }
}

private struct TimelineList: View {
    let points: [FeelsLikeTimelinePoint]

    var body: some View {
        WeatherCard("Feels-Like Timeline", symbol: "clock.fill", tint: .orange) {
            if points.isEmpty {
                EmptyInlineState("Hourly apparent temperature is not loaded.")
            } else {
                LazyVStack(spacing: 8) {
                    ForEach(points.prefix(24)) { point in
                        HStack {
                            Text(WeatherFormatters.shortTime(point.time))
                                .frame(width: 74, alignment: .leading)
                            Text(WeatherFormatters.temperature(point.actualTemperatureF))
                                .frame(width: 60, alignment: .leading)
                            GeometryReader { geometry in
                                let ratio = min(max((point.apparentTemperatureF + 20) / 140, 0), 1)
                                RoundedRectangle(cornerRadius: 4)
                                    .fill(point.apparentTemperatureF >= point.actualTemperatureF ? Color.orange : Color.cyan)
                                    .frame(width: geometry.size.width * CGFloat(ratio), height: 9)
                                    .frame(maxHeight: .infinity, alignment: .center)
                            }
                            .frame(height: 18)
                            Text(WeatherFormatters.temperature(point.apparentTemperatureF))
                                .frame(width: 68, alignment: .trailing)
                            Text(point.comfortLabel)
                                .foregroundStyle(.secondary)
                                .frame(width: 120, alignment: .leading)
                        }
                        .font(.callout.monospacedDigit())
                    }
                }
            }
        }
    }
}

private struct RiskScoreView: View {
    let score: Int
    let level: String
    let detail: String

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("\(score)")
                    .font(.system(size: 48, weight: .bold, design: .rounded))
                Text(level)
                    .font(.title3.weight(.semibold))
            }
            ProgressView(value: Double(score), total: 100)
                .tint(score > 60 ? .red : score > 35 ? .orange : .green)
            Text(detail)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

private struct ProviderStatusRow: View {
    let status: ProviderStatus

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Circle()
                .fill(status.state.tint)
                .frame(width: 10, height: 10)
                .padding(.top, 6)
            VStack(alignment: .leading, spacing: 3) {
                HStack {
                    Text(status.title)
                        .font(.headline)
                    Text(status.state.rawValue)
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(status.state.tint.opacity(0.15), in: Capsule())
                }
                Text(status.detail)
                    .foregroundStyle(.secondary)
                if let lastSuccess = status.lastSuccess {
                    Text("Last success \(WeatherFormatters.age(lastSuccess))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
        }
        .padding(10)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
    }
}

private struct ProviderFootnote: View {
    let source: String
    let quality: WeatherDataQuality

    var body: some View {
        Text("\(source) - \(quality.title)")
            .font(.caption)
            .foregroundStyle(.secondary)
    }
}

private struct EmptyWeatherState: View {
    let title: String
    let detail: String
    let symbol: String

    var body: some View {
        WeatherCard {
            VStack(spacing: 12) {
                Image(systemName: symbol)
                    .font(.system(size: 42))
                    .foregroundStyle(.secondary)
                Text(title)
                    .font(.title3.weight(.semibold))
                Text(detail)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity, minHeight: 220)
        }
    }
}

private struct EmptyInlineState: View {
    let message: String

    init(_ message: String) {
        self.message = message
    }

    var body: some View {
        Text(message)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}
