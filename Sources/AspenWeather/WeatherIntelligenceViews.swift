import SwiftUI

struct TodayIntelligencePreviewGrid: View {
    @EnvironmentObject private var store: WeatherStore

    var body: some View {
        if store.weatherBriefing != nil || store.forecastConfidence != nil || !store.planningWindows.isEmpty {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 300), spacing: 14)], spacing: 14) {
                if let briefing = store.weatherBriefing {
                    IntelligenceCard(title: "Daily Briefing", symbol: "doc.text.image.fill", tint: .blue) {
                        VStack(alignment: .leading, spacing: 10) {
                            Text(briefing.summary)
                                .font(.callout)
                                .lineLimit(5)
                            IntelligencePill(text: "Main concern: \(briefing.mainConcern)", tint: concernTint(briefing.mainConcern))
                            BulletList(items: Array(briefing.whatToWatch.prefix(3)))
                        }
                    }
                }
                IntelligenceCard(title: "What Changed", symbol: "arrow.triangle.2.circlepath", tint: .orange) {
                    if store.forecastChanges.isEmpty {
                        Text("Tracking begins now. Meaningful changes appear after the next refresh.")
                            .foregroundStyle(.secondary)
                    } else {
                        BulletList(items: store.forecastChanges.prefix(3).map(\.explanation))
                    }
                }
                if let best = store.planningWindows.first(where: { $0.activityType == .overall }),
                   let worst = store.planningWindows.first(where: { $0.activityType == .worstWeather }) {
                    IntelligenceCard(title: "Best Time Today", symbol: "figure.walk.motion", tint: .green) {
                        VStack(alignment: .leading, spacing: 10) {
                            WindowSummaryLine(title: "Best", window: best)
                            WindowSummaryLine(title: "Avoid", window: worst)
                            Text(best.recommendation)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                if let confidence = store.forecastConfidence {
                    IntelligenceCard(title: "Forecast Confidence", symbol: "gauge.with.dots.needle.67percent", tint: scoreTint(confidence.overallScore)) {
                        HStack(spacing: 14) {
                            ScoreRing(score: confidence.overallScore, tint: scoreTint(confidence.overallScore), size: 78)
                            VStack(alignment: .leading, spacing: 6) {
                                Text(confidence.overallLabel)
                                    .font(.title3.weight(.semibold))
                                Text(confidence.explanation)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(4)
                            }
                        }
                    }
                }
                IntelligenceCard(title: "Timeline Preview", symbol: "point.3.connected.trianglepath.dotted", tint: .purple) {
                    if store.weatherTimelineEvents.isEmpty {
                        Text("Timeline events appear after hourly data loads.")
                            .foregroundStyle(.secondary)
                    } else {
                        VStack(alignment: .leading, spacing: 8) {
                            ForEach(store.weatherTimelineEvents.prefix(4)) { event in
                                TimelineMiniRow(event: event)
                            }
                        }
                    }
                }
                IntelligenceCard(title: "Smart Notifications", symbol: "bell.badge.fill", tint: .pink) {
                    let status = store.smartNotificationStatus
                    MetricPair(label: "Active rules", value: "\(status.activeRuleCount)")
                    MetricPair(label: "Next signal", value: status.nextLikelyAlert)
                    Text(status.deliverySummary)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }
}

struct WeatherBriefingPage: View {
    @EnvironmentObject private var store: WeatherStore

    var body: some View {
        IntelligencePageShell(title: "Weather Briefing", subtitle: "A plain-English meteorologist report generated from loaded forecast data.", symbol: "doc.text.image.fill") {
            if let briefing = store.weatherBriefing {
                IntelligenceCard(tint: .blue) {
                    VStack(alignment: .leading, spacing: 18) {
                        HStack(alignment: .top) {
                            VStack(alignment: .leading, spacing: 8) {
                                Text(briefing.title)
                                    .font(.largeTitle.weight(.bold))
                                Text(briefing.summary)
                                    .font(.title3)
                                    .foregroundStyle(.primary)
                            }
                            Spacer()
                            IntelligencePill(text: briefing.confidenceLabel, tint: .blue)
                        }
                        Divider()
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 230), spacing: 12)], spacing: 12) {
                            HeroMetric(title: "Main Concern", value: briefing.mainConcern, symbol: "exclamationmark.triangle.fill", tint: concernTint(briefing.mainConcern))
                            HeroMetric(title: "Best Window", value: windowText(briefing.bestWindowStart, briefing.bestWindowEnd), symbol: "figure.walk.motion", tint: .green)
                            HeroMetric(title: "Worst Window", value: windowText(briefing.worstWindowStart, briefing.worstWindowEnd), symbol: "clock.badge.exclamationmark", tint: .orange)
                        }
                    }
                }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 330), spacing: 14)], spacing: 14) {
                    IntelligenceCard(title: "What Changed", symbol: "arrow.triangle.2.circlepath", tint: .orange) {
                        if briefing.whatChanged.isEmpty {
                            Text("Tracking begins now. The next refresh can compare against this forecast.")
                                .foregroundStyle(.secondary)
                        } else {
                            BulletList(items: briefing.whatChanged)
                        }
                    }
                    IntelligenceCard(title: "What To Watch", symbol: "eye.fill", tint: .purple) {
                        BulletList(items: briefing.whatToWatch)
                    }
                    IntelligenceCard(title: "Tonight Preview", symbol: "moon.stars.fill", tint: .indigo) {
                        Text(briefing.tonightSummary)
                            .foregroundStyle(.secondary)
                    }
                    IntelligenceCard(title: "Tomorrow Preview", symbol: "sun.horizon.fill", tint: .teal) {
                        Text(briefing.tomorrowSummary)
                            .foregroundStyle(.secondary)
                    }
                    IntelligenceCard(title: "Sources", symbol: "antenna.radiowaves.left.and.right", tint: .green) {
                        Text(briefing.sourceSummary)
                            .foregroundStyle(.secondary)
                        if briefing.isCached {
                            IntelligencePill(text: "Cached briefing", tint: .blue)
                        }
                    }
                }
            } else {
                IntelligenceEmptyState(title: "No briefing yet", detail: "Load a saved location to generate a daily briefing from current, hourly, daily, alerts, radar, memory, and confidence data.", symbol: "doc.text")
            }
        }
    }
}

struct ForecastIntelligencePage: View {
    @EnvironmentObject private var store: WeatherStore

    var body: some View {
        IntelligencePageShell(title: "Forecast Intelligence", subtitle: "Rule-based analysis of trend, timing, risks, and meaningful changes.", symbol: "brain.head.profile") {
            if store.snapshot == nil {
                IntelligenceEmptyState(title: "No forecast intelligence yet", detail: "Load a location to analyze forecast trends, rain timing, snow timing, temperature, humidity, wind, and storm risk.", symbol: "brain.head.profile")
            } else {
                if let confidence = store.forecastConfidence {
                    IntelligenceCard(title: "Forecast Trend", symbol: trendSymbol(confidence.trend), tint: trendTint(confidence.trend)) {
                        HStack(spacing: 16) {
                            Image(systemName: trendSymbol(confidence.trend))
                                .font(.system(size: 34, weight: .semibold))
                                .foregroundStyle(trendTint(confidence.trend))
                            VStack(alignment: .leading, spacing: 6) {
                                Text(confidence.trend.title)
                                    .font(.largeTitle.weight(.bold))
                                Text(confidence.explanation)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 340), spacing: 14)], spacing: 14) {
                    RainSnowIntelligenceCard(kind: .rain)
                    RainSnowIntelligenceCard(kind: .snow)
                    TemperatureIntelligenceCard()
                    HumidityIntelligenceCard()
                    WindIntelligenceCard()
                    StormIntelligenceCard()
                }
                IntelligenceCard(title: "Forecast Change Log", symbol: "clock.arrow.circlepath", tint: .orange) {
                    if store.forecastChanges.isEmpty {
                        Text("Tracking begins now. Meaningful changes are stored after future refreshes.")
                            .foregroundStyle(.secondary)
                    } else {
                        VStack(spacing: 10) {
                            ForEach(store.forecastChanges.prefix(12)) { change in
                                ForecastChangeRow(change: change)
                            }
                        }
                    }
                }
            }
        }
    }
}

struct SmartNotificationsPage: View {
    @EnvironmentObject private var store: WeatherStore

    var body: some View {
        IntelligencePageShell(title: "Smart Notifications", subtitle: "Threshold-based weather monitoring with quiet hours and anti-spam history.", symbol: "bell.badge.fill") {
            let status = store.smartNotificationStatus
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 240), spacing: 12)], spacing: 12) {
                HeroMetric(title: "Active Rules", value: "\(status.activeRuleCount)", symbol: "checkmark.seal.fill", tint: .green)
                HeroMetric(title: "Delivery", value: status.deliverySummary, symbol: "bell.fill", tint: store.smartNotificationDeliveryEnabled ? .green : .orange)
                HeroMetric(title: "Quiet Hours", value: status.quietHoursSummary, symbol: "moon.fill", tint: .indigo)
            }
            IntelligenceCard(title: "Delivery Control", symbol: "bell.badge.fill", tint: .pink) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Notification delivery")
                            .font(.headline)
                        Text("Rules are always evaluated in-app. macOS notification delivery starts only after permission is granted.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button {
                        store.requestNotificationPermissionAndEnable()
                    } label: {
                        Label(store.smartNotificationDeliveryEnabled ? "Enabled" : "Enable", systemImage: "bell.badge.fill")
                    }
                }
            }
            IntelligenceCard(title: "Current Alert Candidates", symbol: "sparkles", tint: .orange) {
                if status.candidates.isEmpty {
                    Text("No smart notification condition is active right now.")
                        .foregroundStyle(.secondary)
                } else {
                    VStack(spacing: 10) {
                        ForEach(status.candidates.prefix(10)) { candidate in
                            NotificationCandidateRow(candidate: candidate)
                        }
                    }
                }
            }
            IntelligenceCard(title: "Rules", symbol: "slider.horizontal.3", tint: .blue) {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("Configure notification types")
                            .font(.headline)
                        Spacer()
                        Button("Reset") { store.resetNotificationRules() }
                        Button("Save Rules") { store.saveNotificationRules() }
                            .buttonStyle(.borderedProminent)
                    }
                    LazyVStack(spacing: 8) {
                        ForEach($store.smartNotificationRules) { $rule in
                            NotificationRuleEditor(rule: $rule)
                        }
                    }
                }
            }
            IntelligenceCard(title: "Notification History", symbol: "clock.fill", tint: .purple) {
                if store.notificationHistory.isEmpty {
                    Text("No notification history yet. Delivered notifications are kept for 90 days.")
                        .foregroundStyle(.secondary)
                } else {
                    HStack {
                        Text("Delivered notifications")
                            .font(.headline)
                        Spacer()
                        Button("Clear History") { store.clearNotificationHistory() }
                    }
                    VStack(spacing: 8) {
                        ForEach(store.notificationHistory.prefix(20)) { item in
                            NotificationHistoryRow(item: item)
                        }
                    }
                }
            }
        }
    }
}

struct ForecastConfidencePage: View {
    @EnvironmentObject private var store: WeatherStore

    var body: some View {
        IntelligencePageShell(title: "Forecast Confidence", subtitle: "Reliability score from provider status, stability, precipitation uncertainty, and alert context.", symbol: "gauge.with.dots.needle.67percent") {
            if let confidence = store.forecastConfidence {
                IntelligenceCard(tint: scoreTint(confidence.overallScore)) {
                    HStack(spacing: 22) {
                        ScoreRing(score: confidence.overallScore, tint: scoreTint(confidence.overallScore), size: 132)
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Forecast Confidence")
                                .font(.headline)
                                .foregroundStyle(.secondary)
                            Text(confidence.overallLabel)
                                .font(.largeTitle.weight(.bold))
                            Text(confidence.explanation)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 190), spacing: 12)], spacing: 12) {
                    HeroMetric(title: "Temperature", value: "\(confidence.temperatureConfidence)", symbol: "thermometer", tint: scoreTint(confidence.temperatureConfidence))
                    HeroMetric(title: "Precipitation", value: "\(confidence.precipitationConfidence)", symbol: "cloud.rain.fill", tint: scoreTint(confidence.precipitationConfidence))
                    HeroMetric(title: "Snow", value: "\(confidence.snowConfidence)", symbol: "snowflake", tint: scoreTint(confidence.snowConfidence))
                    HeroMetric(title: "Wind", value: "\(confidence.windConfidence)", symbol: "wind", tint: scoreTint(confidence.windConfidence))
                    HeroMetric(title: "Alerts", value: "\(confidence.alertConfidence)", symbol: "exclamationmark.triangle.fill", tint: scoreTint(confidence.alertConfidence))
                    HeroMetric(title: "Stability", value: "\(confidence.forecastStabilityScore)", symbol: "arrow.triangle.2.circlepath", tint: scoreTint(confidence.forecastStabilityScore))
                }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 330), spacing: 14)], spacing: 14) {
                    IntelligenceCard(title: "Source Agreement", symbol: "antenna.radiowaves.left.and.right", tint: .blue) {
                        VStack(spacing: 10) {
                            ForEach(confidence.sourceAgreement) { item in
                                SourceAgreementRow(item: item)
                            }
                        }
                    }
                    IntelligenceCard(title: "Uncertainty", symbol: "questionmark.circle.fill", tint: .orange) {
                        BulletList(items: confidence.disagreements)
                    }
                }
                IntelligenceCard(title: "Confidence By Time Window", symbol: "clock.fill", tint: .green) {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 180), spacing: 10)], spacing: 10) {
                        ForEach(confidence.timeWindows) { window in
                            VStack(alignment: .leading, spacing: 8) {
                                Text(window.label)
                                    .font(.headline)
                                ScoreBar(score: window.score, tint: scoreTint(window.score))
                                Text(window.confidenceLabel)
                                    .font(.caption.weight(.semibold))
                                Text(window.explanation)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            .padding(12)
                            .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
                        }
                    }
                }
            } else {
                IntelligenceEmptyState(title: "Confidence unavailable", detail: "Load a location and keep confidence scoring enabled to explain forecast reliability.", symbol: "gauge.with.dots.needle.67percent")
            }
        }
    }
}

struct BestTimeTodayPage: View {
    @EnvironmentObject private var store: WeatherStore

    var body: some View {
        IntelligencePageShell(title: "Best Time Today", subtitle: "Activity planning scored from precipitation, feels-like temperature, wind, AQI, UV, visibility, and alerts.", symbol: "figure.walk.motion") {
            if store.planningWindows.isEmpty {
                IntelligenceEmptyState(title: "Planning unavailable", detail: "Hourly forecast data is needed before the app can score outdoor windows.", symbol: "figure.walk.motion")
            } else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 300), spacing: 14)], spacing: 14) {
                    ForEach(store.planningWindows) { window in
                        PlanningWindowCard(window: window)
                    }
                }
                IntelligenceCard(title: "Hourly Planning Scores", symbol: "chart.bar.fill", tint: .blue) {
                    if store.hourlyPlanningScores.isEmpty {
                        Text("Hourly planning scores appear after hourly forecast data loads.")
                            .foregroundStyle(.secondary)
                    } else {
                        VStack(spacing: 10) {
                            ForEach(store.hourlyPlanningScores.prefix(24)) { score in
                                HourlyPlanningScoreRow(score: score)
                            }
                        }
                    }
                }
            }
        }
    }
}

struct WeatherTimelinePage: View {
    @EnvironmentObject private var store: WeatherStore

    var body: some View {
        IntelligencePageShell(title: "Weather Timeline", subtitle: "A visual hour-by-hour story of the next weather day.", symbol: "point.3.connected.trianglepath.dotted") {
            if store.weatherTimelineEvents.isEmpty {
                IntelligenceEmptyState(title: "Timeline unavailable", detail: "Load hourly and daily forecast data to identify sunrise, peaks, rain/snow timing, wind, UV, and planning events.", symbol: "point.3.connected.trianglepath.dotted")
            } else {
                IntelligenceCard(tint: .purple) {
                    VStack(alignment: .leading, spacing: 18) {
                        Text("Today’s Weather Story")
                            .font(.largeTitle.weight(.bold))
                        ForEach(store.weatherTimelineEvents) { event in
                            TimelineEventRow(event: event)
                        }
                    }
                }
            }
        }
    }
}

struct ForecastIntelligenceSettingsSection: View {
    @EnvironmentObject private var store: WeatherStore

    var body: some View {
        IntelligenceCard(title: "Forecast Intelligence", symbol: "brain.head.profile", tint: .blue) {
            Toggle("Enable Weather Briefing", isOn: $store.weatherBriefingEnabled)
            HStack {
                Text("Morning briefing")
                TextField("07:00", text: $store.morningBriefingTime)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 90)
                Text("Evening briefing")
                TextField("18:00", text: $store.eveningBriefingTime)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 90)
            }
            Toggle("Show what changed", isOn: $store.trackForecastChangesEnabled)
            Toggle("Keep forecast snapshots", isOn: $store.keepForecastSnapshotsEnabled)
            Toggle("Enable confidence scoring", isOn: $store.confidenceScoringEnabled)
            Toggle("Enable source comparison", isOn: $store.sourceComparisonEnabled)
            HStack {
                Text("Snapshot retention")
                Spacer()
                Text("7 days detailed, 90 days summarized changes")
                    .foregroundStyle(.secondary)
            }
            Button("Clear Forecast History") { store.clearForecastHistory() }
        }
    }
}

struct PlanningSettingsSection: View {
    @EnvironmentObject private var store: WeatherStore

    var body: some View {
        IntelligenceCard(title: "Planning", symbol: "figure.walk.motion", tint: .green) {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: 10)], spacing: 10) {
                Toggle("Dog walk mode", isOn: $store.dogWalkPlanningEnabled)
                Toggle("Outdoor work mode", isOn: $store.outdoorWorkPlanningEnabled)
                Toggle("Exercise mode", isOn: $store.exercisePlanningEnabled)
                Toggle("Driving mode", isOn: $store.drivingPlanningEnabled)
                Toggle("Custom activity mode", isOn: $store.customActivityPlanningEnabled)
                Toggle("Avoid rain", isOn: $store.avoidRainInPlanning)
                Toggle("Avoid snow", isOn: $store.avoidSnowInPlanning)
                Toggle("Avoid high UV", isOn: $store.avoidHighUVInPlanning)
            }
            SettingSlider(title: "Preferred low", value: $store.preferredOutdoorLowF, range: 20...75, unit: "F")
            SettingSlider(title: "Preferred high", value: $store.preferredOutdoorHighF, range: 60...100, unit: "F")
            SettingSlider(title: "Max heat index", value: $store.maximumComfortableHeatIndexF, range: 80...115, unit: "F")
            SettingSlider(title: "Min wind chill", value: $store.minimumComfortableWindChillF, range: -20...40, unit: "F")
            SettingSlider(title: "Max wind", value: $store.maximumComfortableWindMph, range: 10...60, unit: "mph")
            SettingSlider(title: "Max AQI", value: $store.maximumAcceptableAQI, range: 50...200, unit: "AQI")
        }
    }
}

struct NotificationSettingsSection: View {
    @EnvironmentObject private var store: WeatherStore

    var body: some View {
        IntelligenceCard(title: "Notification Thresholds", symbol: "bell.badge.fill", tint: .pink) {
            HStack {
                Text(store.smartNotificationDeliveryEnabled ? "macOS delivery enabled" : "macOS delivery disabled")
                    .foregroundStyle(.secondary)
                Spacer()
                Button(store.smartNotificationDeliveryEnabled ? "Permission Granted" : "Enable Delivery") {
                    store.requestNotificationPermissionAndEnable()
                }
            }
            Text("Detailed per-rule thresholds live on Smart Notifications. Quiet hours and duplicate suppression are applied by the engine.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}

private struct RainSnowIntelligenceCard: View {
    @EnvironmentObject private var store: WeatherStore
    enum Kind { case rain, snow }
    let kind: Kind

    var body: some View {
        let isRain = kind == .rain
        let events = store.weatherTimelineEvents
        let start = events.first { isRain ? $0.eventType == .rainStart : $0.eventType == .snowStart }
        let stop = events.first { isRain ? $0.eventType == .rainStop : $0.eventType == .snowStop }
        let daily = store.daily.first
        IntelligenceCard(title: isRain ? "Rain Start / Stop" : "Snow Start / Stop", symbol: isRain ? "cloud.rain.fill" : "snowflake", tint: isRain ? .blue : .cyan) {
            MetricPair(label: "Start", value: start.map { WeatherFormatters.shortTime($0.timestamp) } ?? "Not expected")
            MetricPair(label: "Stop", value: stop.map { WeatherFormatters.shortTime($0.timestamp) } ?? "Unavailable")
            MetricPair(label: isRain ? "Expected rain" : "Expected snow", value: WeatherFormatters.inches(isRain ? daily?.rainInches : daily?.snowInches))
            MetricPair(label: "Confidence", value: start.map { "\(Int($0.confidence * 100))%" } ?? "Limited")
        }
    }
}

private struct TemperatureIntelligenceCard: View {
    @EnvironmentObject private var store: WeatherStore

    var body: some View {
        let today = store.daily.first
        let highHour = store.hourly.prefix(24).max { $0.temperatureF < $1.temperatureF }
        let lowHour = store.hourly.prefix(24).min { $0.temperatureF < $1.temperatureF }
        let feelsHigh = store.hourly.prefix(24).map { $0.apparentTemperatureF ?? $0.temperatureF }.max()
        IntelligenceCard(title: "Temperature", symbol: "thermometer.sun.fill", tint: .orange) {
            MetricPair(label: "Current", value: WeatherFormatters.temperature(store.current?.temperatureF))
            MetricPair(label: "High / Low", value: "\(WeatherFormatters.temperature(today?.highF)) / \(WeatherFormatters.temperature(today?.lowF))")
            MetricPair(label: "High time", value: WeatherFormatters.shortTime(highHour?.time))
            MetricPair(label: "Low time", value: WeatherFormatters.shortTime(lowHour?.time))
            MetricPair(label: "Feels-like peak", value: WeatherFormatters.temperature(feelsHigh))
        }
    }
}

private struct HumidityIntelligenceCard: View {
    @EnvironmentObject private var store: WeatherStore

    var body: some View {
        let dewPeak = store.hourly.prefix(24).compactMap { hour -> (Date, Double)? in hour.dewPointF.map { (hour.time, $0) } }.max { $0.1 < $1.1 }
        let muggyHours = store.hourly.prefix(24).filter { ($0.dewPointF ?? 0) >= 65 }
        let comfortable = store.hourly.prefix(24).filter { hour in
            let dew = hour.dewPointF ?? 50
            return dew >= 40 && dew <= 58
        }
        IntelligenceCard(title: "Humidity / Dew Point", symbol: "humidity.fill", tint: .teal) {
            MetricPair(label: "Dew point peak", value: dewPeak.map { "\(WeatherFormatters.temperature($0.1)) at \(WeatherFormatters.shortTime($0.0))" } ?? "Unavailable")
            MetricPair(label: "Muggy hours", value: "\(muggyHours.count)")
            MetricPair(label: "Most comfortable", value: comfortable.first.map { WeatherFormatters.shortTime($0.time) } ?? "Limited")
            Text(dewPeak?.1 ?? 0 >= 65 ? "Humidity becomes a major comfort factor when dew points climb into the mid 60s or higher." : "Humidity is not a major driver in the loaded hourly forecast.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}

private struct WindIntelligenceCard: View {
    @EnvironmentObject private var store: WeatherStore

    var body: some View {
        let peak = store.hourly.prefix(24).compactMap { hour -> (HourlyForecast, Double)? in hour.windGustMph.map { (hour, $0) } }.max { $0.1 < $1.1 }
        let first = store.hourly.first
        let later = store.hourly.dropFirst(6).first
        let increasing = (later?.windGustMph ?? later?.windSpeedMph ?? 0) > (first?.windGustMph ?? first?.windSpeedMph ?? 0) + 5
        IntelligenceCard(title: "Wind", symbol: "wind", tint: .cyan) {
            MetricPair(label: "Current", value: WeatherFormatters.wind(store.current?.windSpeedMph))
            MetricPair(label: "Peak gust", value: peak.map { "\(WeatherFormatters.wind($0.1)) at \(WeatherFormatters.shortTime($0.0.time))" } ?? "Unavailable")
            MetricPair(label: "Direction", value: WeatherFormatters.compass(store.current?.windDirection))
            MetricPair(label: "Trend", value: increasing ? "Increasing" : "Stable or easing")
        }
    }
}

private struct StormIntelligenceCard: View {
    @EnvironmentObject private var store: WeatherStore

    var body: some View {
        let storm = store.hourly.prefix(24).first { WeatherFormatters.weatherCode($0.weatherCode).lowercased().contains("thunder") }
        IntelligenceCard(title: "Storms", symbol: "cloud.bolt.rain.fill", tint: .purple) {
            MetricPair(label: "Thunderstorm risk", value: storm.map { WeatherFormatters.shortTime($0.time) } ?? "Not signaled")
            MetricPair(label: "Severe alerts", value: store.alerts.contains(where: \.isSevere) ? "Active" : "None active")
            MetricPair(label: "Heavy rain risk", value: (store.daily.first?.rainInches ?? 0) >= 0.5 ? "Elevated" : "Low")
            Text("Hail, tornado, lightning, and flash flood wording appears only when official alerts or loaded provider data supports it.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}

private struct IntelligencePageShell<Content: View>: View {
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
            HStack(spacing: 12) {
                Image(systemName: symbol)
                    .font(.title2)
                    .foregroundStyle(Color.accentColor)
                    .frame(width: 38, height: 38)
                    .background(Color.accentColor.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.largeTitle.weight(.bold))
                    Text(subtitle)
                        .foregroundStyle(.secondary)
                }
            }
            content
        }
    }
}

private struct IntelligenceCard<Content: View>: View {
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
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(tint.opacity(0.18)))
    }
}

private struct ScoreRing: View {
    let score: Int
    let tint: Color
    var size: CGFloat

    var body: some View {
        ZStack {
            Circle()
                .stroke(tint.opacity(0.15), lineWidth: 10)
            Circle()
                .trim(from: 0, to: CGFloat(min(max(score, 0), 100)) / 100)
                .stroke(tint, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Text("\(score)")
                .font(.title.weight(.bold).monospacedDigit())
        }
        .frame(width: size, height: size)
    }
}

private struct ScoreBar: View {
    let score: Int
    let tint: Color

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Capsule().fill(tint.opacity(0.15))
                Capsule().fill(tint).frame(width: geometry.size.width * CGFloat(min(max(score, 0), 100)) / 100)
            }
        }
        .frame(height: 8)
    }
}

private struct HeroMetric: View {
    let title: String
    let value: String
    let symbol: String
    let tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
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
                .lineLimit(2)
                .minimumScaleFactor(0.72)
        }
        .padding(14)
        .frame(minHeight: 112, alignment: .topLeading)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(tint.opacity(0.22)))
    }
}

private struct BulletList: View {
    let items: [String]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(items, id: \.self) { item in
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                        .padding(.top, 2)
                    Text(item)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}

private struct IntelligencePill: View {
    let text: String
    let tint: Color

    var body: some View {
        Text(text)
            .font(.caption.weight(.semibold))
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .background(tint.opacity(0.15), in: Capsule())
            .foregroundStyle(tint)
    }
}

private struct MetricPair: View {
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

private struct WindowSummaryLine: View {
    let title: String
    let window: PlanningWindow

    var body: some View {
        HStack {
            Text(title)
                .foregroundStyle(.secondary)
            Spacer()
            Text(windowText(window.startTime, window.endTime))
                .font(.callout.weight(.semibold))
        }
    }
}

private struct TimelineMiniRow: View {
    let event: WeatherTimelineEvent

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: event.icon)
                .foregroundStyle(severityTint(event.severity))
                .frame(width: 20)
            Text(WeatherFormatters.shortTime(event.timestamp))
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
            Text(event.title)
                .font(.callout.weight(.semibold))
                .lineLimit(1)
        }
    }
}

private struct ForecastChangeRow: View {
    let change: ForecastChange

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: change.changeDirection == .increased || change.changeDirection == .issued ? "arrow.up.right" : change.changeDirection == .decreased || change.changeDirection == .cleared ? "arrow.down.right" : "arrow.left.and.right")
                .foregroundStyle(severityTint(change.severity))
                .frame(width: 24)
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(change.metric)
                        .font(.headline)
                    IntelligencePill(text: change.severity.title, tint: severityTint(change.severity))
                }
                Text(change.explanation)
                    .foregroundStyle(.secondary)
                Text("\(WeatherFormatters.shortTime(change.timestamp)) - \(change.source)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding(10)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
    }
}

private struct PlanningWindowCard: View {
    let window: PlanningWindow

    var body: some View {
        IntelligenceCard(title: window.activityType.title, symbol: window.activityType.symbol, tint: scoreTint(window.score)) {
            HStack(spacing: 12) {
                ScoreRing(score: window.score, tint: scoreTint(window.score), size: 68)
                VStack(alignment: .leading, spacing: 6) {
                    Text(window.label)
                        .font(.title3.weight(.bold))
                    Text(windowText(window.startTime, window.endTime))
                        .font(.headline)
                    Text(window.recommendation)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            if !window.reasons.isEmpty {
                BulletList(items: window.reasons)
            }
            if !window.risks.isEmpty {
                Text("Risks: \(window.risks.joined(separator: ", "))")
                    .font(.caption)
                    .foregroundStyle(.orange)
            }
        }
    }
}

private struct HourlyPlanningScoreRow: View {
    let score: HourlyPlanningScore

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                Text(WeatherFormatters.shortTime(score.time))
                    .font(.headline.monospacedDigit())
                    .frame(width: 76, alignment: .leading)
                Text("Feels \(WeatherFormatters.temperature(score.apparentTemperatureF))")
                    .foregroundStyle(.secondary)
                Spacer()
                Text("\(score.overallScore)")
                    .font(.headline.monospacedDigit())
            }
            ScoreBar(score: score.overallScore, tint: scoreTint(score.overallScore))
            HStack(spacing: 8) {
                IntelligencePill(text: "Comfort \(score.comfortScore)", tint: scoreTint(score.comfortScore))
                IntelligencePill(text: "Rain \(score.rainScore)", tint: scoreTint(score.rainScore))
                IntelligencePill(text: "Wind \(score.windScore)", tint: scoreTint(score.windScore))
                if let aqi = score.aqiScore {
                    IntelligencePill(text: "AQI \(aqi)", tint: scoreTint(aqi))
                } else {
                    IntelligencePill(text: "AQI excluded", tint: .orange)
                }
            }
        }
        .padding(10)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
    }
}

private struct TimelineEventRow: View {
    let event: WeatherTimelineEvent

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            VStack(spacing: 0) {
                Circle()
                    .fill(severityTint(event.severity))
                    .frame(width: 14, height: 14)
                Rectangle()
                    .fill(severityTint(event.severity).opacity(0.25))
                    .frame(width: 2, height: 54)
            }
            Image(systemName: event.icon)
                .font(.title3)
                .foregroundStyle(severityTint(event.severity))
                .frame(width: 26)
            VStack(alignment: .leading, spacing: 5) {
                HStack {
                    Text(WeatherFormatters.shortTime(event.timestamp))
                        .font(.headline.monospacedDigit())
                    Text(event.title)
                        .font(.headline)
                }
                Text(event.detail)
                    .foregroundStyle(.secondary)
                Text("\(event.source) - confidence \(Int(event.confidence * 100))%")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
    }
}

private struct SourceAgreementRow: View {
    let item: SourceAgreementItem

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(item.title)
                    .font(.headline)
                Spacer()
                IntelligencePill(text: item.status, tint: item.status.contains("live") || item.status.contains("configured") || item.status.contains("tracking") ? .green : .orange)
            }
            Text(item.detail)
                .foregroundStyle(.secondary)
        }
        .padding(10)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
    }
}

private struct NotificationCandidateRow: View {
    let candidate: SmartNotificationCandidate

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: candidate.shouldDeliver ? "bell.badge.fill" : "bell.slash.fill")
                .foregroundStyle(notificationTint(candidate.severity))
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(candidate.title)
                        .font(.headline)
                    IntelligencePill(text: candidate.severity.title, tint: notificationTint(candidate.severity))
                }
                Text(candidate.message)
                    .foregroundStyle(.secondary)
                if let reason = candidate.suppressionReason {
                    Text(reason)
                        .font(.caption)
                        .foregroundStyle(.orange)
                }
            }
            Spacer()
        }
        .padding(10)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
    }
}

private struct NotificationRuleEditor: View {
    @Binding var rule: SmartNotificationRule

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Toggle(rule.name, isOn: $rule.isEnabled)
                    .font(.headline)
                Spacer()
                Text(rule.severity.title)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(notificationTint(rule.severity))
            }
            HStack {
                Text("Threshold")
                    .foregroundStyle(.secondary)
                TextField("Threshold", value: $rule.thresholdValue, format: .number)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 90)
                Text(rule.thresholdUnit)
                    .foregroundStyle(.secondary)
                Spacer()
                Toggle("Quiet", isOn: $rule.quietHoursEnabled)
                    .labelsHidden()
                Text("\(rule.quietHoursStart)-\(rule.quietHoursEnd)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(10)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
    }
}

private struct NotificationHistoryRow: View {
    let item: SmartNotificationHistoryItem

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(notificationTint(item.severity))
            VStack(alignment: .leading, spacing: 3) {
                Text(item.title)
                    .font(.headline)
                Text(item.message)
                    .foregroundStyle(.secondary)
                Text(WeatherFormatters.age(item.deliveredAt))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding(10)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
    }
}

private struct SettingSlider: View {
    let title: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    let unit: String

    var body: some View {
        HStack {
            Text(title)
                .frame(width: 170, alignment: .leading)
            Slider(value: $value, in: range, step: 1)
            Text("\(Int(value)) \(unit)")
                .frame(width: 78, alignment: .trailing)
                .font(.callout.monospacedDigit())
        }
    }
}

private struct IntelligenceEmptyState: View {
    let title: String
    let detail: String
    let symbol: String

    var body: some View {
        IntelligenceCard(tint: .secondary) {
            VStack(spacing: 12) {
                Image(systemName: symbol)
                    .font(.system(size: 46))
                    .foregroundStyle(.secondary)
                Text(title)
                    .font(.title2.weight(.semibold))
                Text(detail)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 640)
            }
            .frame(maxWidth: .infinity, minHeight: 260)
        }
    }
}

private func windowText(_ start: Date?, _ end: Date?) -> String {
    guard let start, let end else { return "Unavailable" }
    return "\(WeatherFormatters.shortTime(start)) - \(WeatherFormatters.shortTime(end))"
}

private func scoreTint(_ score: Int) -> Color {
    switch score {
    case 80...100: .green
    case 65..<80: .mint
    case 50..<65: .orange
    case 35..<50: .red
    default: .purple
    }
}

private func severityTint(_ severity: ForecastChangeSeverity) -> Color {
    switch severity {
    case .info: .blue
    case .minor: .mint
    case .notable: .orange
    case .major: .red
    }
}

private func notificationTint(_ severity: SmartNotificationSeverity) -> Color {
    switch severity {
    case .advisory: .blue
    case .watch: .orange
    case .warning: .red
    case .critical: .purple
    }
}

private func concernTint(_ concern: String) -> Color {
    let lower = concern.lowercased()
    if lower.contains("no major") { return .green }
    if lower.contains("severe") || lower.contains("tornado") || lower.contains("warning") { return .red }
    if lower.contains("heat") || lower.contains("storm") || lower.contains("wind") { return .orange }
    if lower.contains("snow") || lower.contains("cold") { return .cyan }
    if lower.contains("rain") { return .blue }
    return .purple
}

private func trendTint(_ trend: ForecastTrend) -> Color {
    switch trend {
    case .improving: .green
    case .worsening: .red
    case .stable: .blue
    case .uncertain: .orange
    case .mixed: .purple
    }
}

private func trendSymbol(_ trend: ForecastTrend) -> String {
    switch trend {
    case .improving: "arrow.up.right.circle.fill"
    case .worsening: "arrow.down.right.circle.fill"
    case .stable: "equal.circle.fill"
    case .uncertain: "questionmark.circle.fill"
    case .mixed: "arrow.left.and.right.circle.fill"
    }
}
