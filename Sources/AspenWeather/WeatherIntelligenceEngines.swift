import Foundation

struct ForecastSnapshotStore {
    private static var folderURL: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first ?? FileManager.default.temporaryDirectory
        return base.appendingPathComponent("AspenWeather", isDirectory: true).appendingPathComponent("ForecastIntelligence", isDirectory: true)
    }

    private static var snapshotsURL: URL { folderURL.appendingPathComponent("snapshots", isDirectory: true) }
    private static var changesURL: URL { folderURL.appendingPathComponent("forecast-changes.json") }
    private static var rulesURL: URL { folderURL.appendingPathComponent("notification-rules.json") }
    private static var historyURL: URL { folderURL.appendingPathComponent("notification-history.json") }

    static func saveSnapshot(_ snapshot: WeatherSnapshot) {
        do {
            try FileManager.default.createDirectory(at: snapshotsURL, withIntermediateDirectories: true)
            let file = "\(safe(snapshot.location.id))-\(Int(snapshot.fetchedAt.timeIntervalSince1970)).json"
            let data = try JSONEncoder.withWeatherDates.encode(snapshot)
            try data.write(to: snapshotsURL.appendingPathComponent(file), options: [.atomic])
            pruneSnapshots()
        } catch {
        }
    }

    static func loadRecentSnapshots(locationId: String, limit: Int = 12) -> [WeatherSnapshot] {
        guard let urls = try? FileManager.default.contentsOfDirectory(at: snapshotsURL, includingPropertiesForKeys: nil) else { return [] }
        return urls.compactMap { url -> WeatherSnapshot? in
            guard let data = try? Data(contentsOf: url),
                  let snapshot = try? JSONDecoder.withWeatherDates.decode(WeatherSnapshot.self, from: data),
                  snapshot.location.id == locationId
            else { return nil }
            return snapshot
        }
        .sorted { $0.fetchedAt > $1.fetchedAt }
        .prefix(limit)
        .map { $0 }
    }

    static func saveChanges(_ changes: [ForecastChange], locationId: String) {
        guard !changes.isEmpty else { return }
        var all = loadChanges(locationId: locationId, includeExpired: true)
        all.append(contentsOf: changes)
        let cutoff = Calendar.current.date(byAdding: .day, value: -90, to: Date()) ?? Date()
        all = Array(Dictionary(grouping: all.filter { $0.timestamp >= cutoff }, by: \.id).compactMap { $0.value.first })
            .sorted { $0.timestamp > $1.timestamp }
        do {
            try FileManager.default.createDirectory(at: folderURL, withIntermediateDirectories: true)
            let data = try JSONEncoder.withWeatherDates.encode(all)
            try data.write(to: changesURL, options: [.atomic])
        } catch {
        }
    }

    static func loadChanges(locationId: String, includeExpired: Bool = false) -> [ForecastChange] {
        guard let data = try? Data(contentsOf: changesURL),
              let changes = try? JSONDecoder.withWeatherDates.decode([ForecastChange].self, from: data)
        else { return [] }
        let cutoff = Calendar.current.date(byAdding: .day, value: -90, to: Date()) ?? Date()
        return changes
            .filter { $0.locationId == locationId && (includeExpired || $0.timestamp >= cutoff) }
            .sorted { $0.timestamp > $1.timestamp }
    }

    static func clearForecastHistory(locationId: String?) {
        if let locationId {
            if let urls = try? FileManager.default.contentsOfDirectory(at: snapshotsURL, includingPropertiesForKeys: nil) {
                for url in urls where url.lastPathComponent.hasPrefix(safe(locationId)) {
                    try? FileManager.default.removeItem(at: url)
                }
            }
            let remaining = loadAllChanges().filter { $0.locationId != locationId }
            try? JSONEncoder.withWeatherDates.encode(remaining).write(to: changesURL, options: [.atomic])
        } else {
            try? FileManager.default.removeItem(at: snapshotsURL)
            try? FileManager.default.removeItem(at: changesURL)
        }
    }

    static func loadRules() -> [SmartNotificationRule] {
        guard let data = try? Data(contentsOf: rulesURL),
              let rules = try? JSONDecoder.withWeatherDates.decode([SmartNotificationRule].self, from: data)
        else { return SmartNotificationEngine.defaultRules() }
        let known = Set(rules.map(\.type))
        let missing = SmartNotificationEngine.defaultRules().filter { !known.contains($0.type) }
        return rules + missing
    }

    static func saveRules(_ rules: [SmartNotificationRule]) {
        do {
            try FileManager.default.createDirectory(at: folderURL, withIntermediateDirectories: true)
            let data = try JSONEncoder.withWeatherDates.encode(rules)
            try data.write(to: rulesURL, options: [.atomic])
        } catch {
        }
    }

    static func loadNotificationHistory(locationId: String) -> [SmartNotificationHistoryItem] {
        guard let data = try? Data(contentsOf: historyURL),
              let items = try? JSONDecoder.withWeatherDates.decode([SmartNotificationHistoryItem].self, from: data)
        else { return [] }
        let cutoff = Calendar.current.date(byAdding: .day, value: -90, to: Date()) ?? Date()
        return items.filter { $0.locationId == locationId && $0.deliveredAt >= cutoff }.sorted { $0.deliveredAt > $1.deliveredAt }
    }

    static func saveNotificationHistory(_ items: [SmartNotificationHistoryItem], locationId: String) {
        let existingAll: [SmartNotificationHistoryItem]
        if let data = try? Data(contentsOf: historyURL),
           let decoded = try? JSONDecoder.withWeatherDates.decode([SmartNotificationHistoryItem].self, from: data) {
            existingAll = decoded.filter { $0.locationId != locationId }
        } else {
            existingAll = []
        }
        let cutoff = Calendar.current.date(byAdding: .day, value: -90, to: Date()) ?? Date()
        let merged = (existingAll + items).filter { $0.deliveredAt >= cutoff }.sorted { $0.deliveredAt > $1.deliveredAt }
        do {
            try FileManager.default.createDirectory(at: folderURL, withIntermediateDirectories: true)
            let data = try JSONEncoder.withWeatherDates.encode(merged)
            try data.write(to: historyURL, options: [.atomic])
        } catch {
        }
    }

    private static func pruneSnapshots() {
        let cutoff = Calendar.current.date(byAdding: .day, value: -7, to: Date()) ?? Date()
        guard let urls = try? FileManager.default.contentsOfDirectory(at: snapshotsURL, includingPropertiesForKeys: [.contentModificationDateKey]) else { return }
        for url in urls {
            let date = (try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
            if date < cutoff {
                try? FileManager.default.removeItem(at: url)
            }
        }
    }

    private static func loadAllChanges() -> [ForecastChange] {
        guard let data = try? Data(contentsOf: changesURL),
              let changes = try? JSONDecoder.withWeatherDates.decode([ForecastChange].self, from: data)
        else { return [] }
        return changes
    }

    private static func safe(_ value: String) -> String {
        value.replacingOccurrences(of: "/", with: "-").replacingOccurrences(of: ":", with: "-")
    }
}

struct ForecastChangeTracker {
    static func compare(previous: WeatherSnapshot?, current: WeatherSnapshot) -> [ForecastChange] {
        guard let previous else { return [] }
        var changes: [ForecastChange] = []
        let locationId = current.location.id
        let timestamp = current.fetchedAt

        if let old = today(in: previous), let new = today(in: current) {
            changes.appendIfMeaningful(metric: "High temperature", old: old.highF, new: new.highF, threshold: 2, unit: "F", locationId: locationId, timestamp: timestamp, source: newSource(current))
            changes.appendIfMeaningful(metric: "Rain chance", old: old.precipitationProbability, new: new.precipitationProbability, threshold: 15, unit: "%", locationId: locationId, timestamp: timestamp, source: newSource(current))
            changes.appendIfMeaningful(metric: "Snow amount", old: old.snowInches, new: new.snowInches, threshold: 0.25, unit: "in", locationId: locationId, timestamp: timestamp, source: newSource(current))
        }

        changes.appendIfMeaningful(metric: "Peak wind gust", old: peakGust(previous), new: peakGust(current), threshold: 7, unit: "mph", locationId: locationId, timestamp: timestamp, source: newSource(current))
        changes.appendIfMeaningful(metric: "Feels-like peak", old: peakFeelsLike(previous), new: peakFeelsLike(current), threshold: 3, unit: "F", locationId: locationId, timestamp: timestamp, source: newSource(current))

        let oldAlertKey = alertKey(previous.alerts)
        let newAlertKey = alertKey(current.alerts)
        if oldAlertKey != newAlertKey {
            let direction: ForecastChangeDirection = current.alerts.isEmpty ? .cleared : previous.alerts.isEmpty ? .issued : .changed
            let severity: ForecastChangeSeverity = current.alerts.contains(where: \.isSevere) ? .major : .notable
            changes.append(ForecastChange(
                id: "\(locationId)-alerts-\(Int(timestamp.timeIntervalSince1970))",
                locationId: locationId,
                timestamp: timestamp,
                metric: "Alert status",
                oldValue: previous.alerts.isEmpty ? "No active alerts" : "\(previous.alerts.count) active",
                newValue: current.alerts.isEmpty ? "No active alerts" : "\(current.alerts.count) active",
                changeAmount: nil,
                changeDirection: direction,
                severity: severity,
                explanation: current.alerts.isEmpty ? "Official alert status cleared since the previous forecast snapshot." : "Official alert status changed since the previous forecast snapshot.",
                source: "National Weather Service"
            ))
        }

        return changes.sorted { severityRank($0.severity) > severityRank($1.severity) }
    }

    private static func today(in snapshot: WeatherSnapshot) -> DailyForecast? {
        snapshot.daily.first { Calendar.current.isDateInToday($0.date) } ?? snapshot.daily.first
    }

    private static func peakGust(_ snapshot: WeatherSnapshot) -> Double? {
        let now = Date()
        let horizon = Calendar.current.date(byAdding: .hour, value: 24, to: now) ?? now
        return snapshot.hourly.filter { $0.time >= now && $0.time <= horizon }.compactMap(\.windGustMph).max()
    }

    private static func peakFeelsLike(_ snapshot: WeatherSnapshot) -> Double? {
        let now = Date()
        let horizon = Calendar.current.date(byAdding: .hour, value: 24, to: now) ?? now
        return snapshot.hourly.filter { $0.time >= now && $0.time <= horizon }.map { $0.apparentTemperatureF ?? $0.temperatureF }.max()
    }

    private static func alertKey(_ alerts: [WeatherAlert]) -> String {
        alerts.map { "\($0.event)-\($0.severity)-\($0.endsAt?.timeIntervalSince1970 ?? 0)" }.sorted().joined(separator: "|")
    }

    private static func newSource(_ snapshot: WeatherSnapshot) -> String {
        snapshot.current?.source ?? "Loaded forecast providers"
    }

    private static func severityRank(_ severity: ForecastChangeSeverity) -> Int {
        switch severity {
        case .info: 0
        case .minor: 1
        case .notable: 2
        case .major: 3
        }
    }
}

private extension Array where Element == ForecastChange {
    mutating func appendIfMeaningful(metric: String, old: Double?, new: Double?, threshold: Double, unit: String, locationId: String, timestamp: Date, source: String) {
        guard let old, let new else { return }
        let delta = new - old
        guard abs(delta) >= threshold else { return }
        let direction: ForecastChangeDirection = delta > 0 ? .increased : .decreased
        let severity: ForecastChangeSeverity = abs(delta) >= threshold * 2.5 ? .major : abs(delta) >= threshold * 1.5 ? .notable : .minor
        let oldValue = format(old, unit: unit)
        let newValue = format(new, unit: unit)
        let explanation = "\(metric) \(direction.rawValue) from \(oldValue) to \(newValue) since the previous forecast snapshot."
        append(ForecastChange(
            id: "\(locationId)-\(metric.lowercased().replacingOccurrences(of: " ", with: "-"))-\(Int(timestamp.timeIntervalSince1970))",
            locationId: locationId,
            timestamp: timestamp,
            metric: metric,
            oldValue: oldValue,
            newValue: newValue,
            changeAmount: delta,
            changeDirection: direction,
            severity: severity,
            explanation: explanation,
            source: source
        ))
    }

    private func format(_ value: Double, unit: String) -> String {
        if unit == "in" {
            return String(format: "%.2f %@", value, unit)
        }
        return "\(Int(round(value)))\(unit == "F" ? "F" : " \(unit)")"
    }
}

struct ForecastConfidenceEngine {
    static func confidence(snapshot: WeatherSnapshot?, previousSnapshots: [WeatherSnapshot], changes: [ForecastChange], providerStatuses: [ProviderStatus]) -> ForecastConfidence? {
        guard let snapshot else { return nil }
        let locationId = snapshot.location.id
        let liveProviderCount = providerStatuses.filter { $0.state == .live || $0.state == .configured }.count
        let openMeteoLive = providerStatuses.contains { $0.kind == .openMeteo && $0.state == .live }
        let nwsConfigured = providerStatuses.contains { $0.kind == .nws && ($0.state == .live || $0.state == .configured) }
        let radarLive = providerStatuses.contains { $0.kind == .radarTile && $0.state == .live }

        let stabilityScore = max(20, 100 - changes.reduce(0) { $0 + penalty($1.severity) })
        let sourceAgreementScore = openMeteoLive ? (liveProviderCount > 2 ? 72 : 52) : 35
        let tempConfidence = min(95, max(45, stabilityScore + (openMeteoLive ? 5 : -10)))
        let rainPeak = snapshot.hourly.compactMap(\.precipitationProbability).prefix(24).max() ?? snapshot.daily.first?.precipitationProbability ?? 0
        let precipitationConfidence = precipitationScore(probability: rainPeak, radarLive: radarLive, stabilityScore: stabilityScore)
        let snowConfidence = snowScore(snapshot: snapshot, stabilityScore: stabilityScore)
        let windConfidence = max(35, stabilityScore - (changes.contains { $0.metric == "Peak wind gust" } ? 18 : 0))
        let alertConfidence = nwsConfigured ? 82 : 42
        let overall = Int(round(Double(tempConfidence + precipitationConfidence + snowConfidence + windConfidence + alertConfidence + sourceAgreementScore + stabilityScore) / 7.0))
        let label = label(for: overall)
        var disagreements: [String] = []
        if liveProviderCount <= 2 {
            disagreements.append("Only one forecast model provider is loaded, so source comparison is limited.")
        }
        if rainPeak >= 35 && rainPeak <= 65 {
            disagreements.append("Rain timing has medium uncertainty because probabilities sit in the middle range.")
        }
        if snapshot.daily.contains(where: { $0.snowInches > 0 && $0.lowF <= 34 && $0.highF >= 30 }) {
            disagreements.append("Snow amount confidence is lower because temperatures are close to freezing.")
        }
        if changes.contains(where: { $0.severity == .major || $0.severity == .notable }) {
            disagreements.append("The forecast changed meaningfully since the last stored snapshot.")
        }
        let explanation = explanation(overall: overall, rainPeak: rainPeak, sourceLimited: liveProviderCount <= 2, changes: changes)
        let trend = trend(from: changes)

        return ForecastConfidence(
            id: "\(locationId)-confidence-\(Int(snapshot.fetchedAt.timeIntervalSince1970))",
            locationId: locationId,
            timestamp: snapshot.fetchedAt,
            overallScore: overall,
            overallLabel: label,
            temperatureConfidence: tempConfidence,
            precipitationConfidence: precipitationConfidence,
            snowConfidence: snowConfidence,
            windConfidence: windConfidence,
            alertConfidence: alertConfidence,
            sourceAgreementScore: sourceAgreementScore,
            forecastStabilityScore: stabilityScore,
            explanation: explanation,
            disagreements: disagreements.isEmpty ? ["No major uncertainty drivers were detected in the loaded data."] : disagreements,
            trend: trend,
            timeWindows: timeWindows(overall: overall, rainPeak: rainPeak, snapshot: snapshot),
            sourceAgreement: sourceAgreementItems(providerStatuses: providerStatuses, radarLive: radarLive, nwsConfigured: nwsConfigured, previousSnapshots: previousSnapshots)
        )
    }

    static func label(for score: Int) -> String {
        switch score {
        case 85...100: "Very High"
        case 72..<85: "High"
        case 55..<72: "Medium"
        case 38..<55: "Low"
        default: "Very Low"
        }
    }

    private static func penalty(_ severity: ForecastChangeSeverity) -> Int {
        switch severity {
        case .info: 3
        case .minor: 8
        case .notable: 16
        case .major: 28
        }
    }

    private static func precipitationScore(probability: Double, radarLive: Bool, stabilityScore: Int) -> Int {
        var score = stabilityScore
        if probability >= 35 && probability <= 65 { score -= 18 }
        if probability >= 75 || probability <= 15 { score += 8 }
        if radarLive { score += 5 }
        return min(95, max(25, score))
    }

    private static func snowScore(snapshot: WeatherSnapshot, stabilityScore: Int) -> Int {
        guard snapshot.daily.contains(where: { $0.snowInches > 0.1 }) else { return min(92, stabilityScore + 4) }
        let nearFreezing = snapshot.daily.contains { $0.snowInches > 0.1 && $0.lowF <= 34 && $0.highF >= 30 }
        return max(25, stabilityScore - (nearFreezing ? 28 : 12))
    }

    private static func trend(from changes: [ForecastChange]) -> ForecastTrend {
        guard !changes.isEmpty else { return .stable }
        let worseningMetrics = changes.filter { change in
            let metric = change.metric.lowercased()
            return (metric.contains("rain") || metric.contains("snow") || metric.contains("wind") || metric.contains("feels") || metric.contains("alert")) && (change.changeDirection == .increased || change.changeDirection == .issued || change.changeDirection == .changed)
        }.count
        let improvingMetrics = changes.filter { $0.changeDirection == .decreased || $0.changeDirection == .cleared }.count
        if worseningMetrics > improvingMetrics { return .worsening }
        if improvingMetrics > worseningMetrics { return .improving }
        return .mixed
    }

    private static func explanation(overall: Int, rainPeak: Double, sourceLimited: Bool, changes: [ForecastChange]) -> String {
        var parts: [String] = ["Forecast confidence is \(label(for: overall))."]
        if sourceLimited {
            parts.append("Source agreement is limited because the standalone app currently has one forecast model provider plus NWS alerts and RainViewer radar context.")
        }
        if rainPeak >= 35 && rainPeak <= 65 {
            parts.append("Rain timing has extra uncertainty because precipitation odds are not strongly yes or no.")
        }
        if changes.isEmpty {
            parts.append("Tracking begins now; stability will improve as more local snapshots are saved.")
        } else {
            parts.append("Stability is based on \(changes.count) meaningful change item\(changes.count == 1 ? "" : "s") since the previous stored snapshot.")
        }
        return parts.joined(separator: " ")
    }

    private static func timeWindows(overall: Int, rainPeak: Double, snapshot: WeatherSnapshot) -> [ForecastTimeWindowConfidence] {
        let windows: [(String, Int)] = [
            ("Next 1 hour", min(96, overall + 14)),
            ("Next 3 hours", min(94, overall + 10)),
            ("Today", overall),
            ("Tonight", max(25, overall - (rainPeak >= 35 && rainPeak <= 65 ? 12 : 5))),
            ("Tomorrow", max(25, overall - 10)),
            ("3-5 days", max(20, overall - 24)),
            ("6-10 days", max(15, overall - 38))
        ]
        return windows.map { label, score in
            ForecastTimeWindowConfidence(id: "\(snapshot.location.id)-\(label)", label: label, score: score, confidenceLabel: self.label(for: score), explanation: score >= 72 ? "Near-term guidance is comparatively stable." : "Confidence naturally drops with time horizon or unsettled precipitation timing.")
        }
    }

    private static func sourceAgreementItems(providerStatuses: [ProviderStatus], radarLive: Bool, nwsConfigured: Bool, previousSnapshots: [WeatherSnapshot]) -> [SourceAgreementItem] {
        [
            SourceAgreementItem(id: "forecast-provider", title: "Forecast model", status: providerStatuses.first(where: { $0.kind == .openMeteo })?.state.rawValue ?? "unavailable", detail: "Open-Meteo provides current, hourly, daily, and recent daily precipitation records."),
            SourceAgreementItem(id: "alerts", title: "Official alerts", status: nwsConfigured ? "configured" : "unavailable", detail: nwsConfigured ? "NWS is used for official U.S. alert status when available." : "Alert confidence is limited outside a configured official alert source."),
            SourceAgreementItem(id: "radar", title: "Radar nowcast", status: radarLive ? "live" : "unavailable", detail: radarLive ? "RainViewer frames are available for near-term radar context." : "Radar is not available, so rain is not labeled radar-confirmed."),
            SourceAgreementItem(id: "history", title: "Forecast stability", status: previousSnapshots.count > 1 ? "tracking" : "tracking begins now", detail: previousSnapshots.count > 1 ? "Local snapshots are available for change tracking." : "More confidence history appears after future refreshes.")
        ]
    }
}

struct PlanningRecommendationEngine {
    static func hourlyScores(snapshot: WeatherSnapshot?, alerts: [WeatherAlert], aqi: AQIReading?, preferences: PlanningPreferences = .standard) -> [HourlyPlanningScore] {
        guard let snapshot else { return [] }
        let now = Date()
        let horizon = Calendar.current.date(byAdding: .hour, value: 24, to: now) ?? now
        return snapshot.hourly.filter { $0.time >= now && $0.time <= horizon }.map { hour in
            score(hour: hour, locationId: snapshot.location.id, alerts: alerts, aqi: aqi, preferences: preferences)
        }
    }

    static func recommendations(snapshot: WeatherSnapshot?, alerts: [WeatherAlert], aqi: AQIReading?, preferences: PlanningPreferences = .standard) -> [PlanningWindow] {
        guard let snapshot else { return [] }
        let scores = hourlyScores(snapshot: snapshot, alerts: alerts, aqi: aqi, preferences: preferences)
        guard !scores.isEmpty else { return [] }
        return PlanningActivityType.allCases.map { activity in
            if activity == .worstWeather {
                return worstWindow(locationId: snapshot.location.id, scores: scores)
            }
            return bestWindow(locationId: snapshot.location.id, activity: activity, scores: scores)
        }
    }

    private static func score(hour: HourlyForecast, locationId: String, alerts: [WeatherAlert], aqi: AQIReading?, preferences: PlanningPreferences) -> HourlyPlanningScore {
        let apparent = hour.apparentTemperatureF ?? hour.temperatureF
        var reasons: [String] = []
        var risks: [String] = []
        let target = (preferences.preferredOutdoorLowF + preferences.preferredOutdoorHighF) / 2
        let comfortScore = max(0, 100 - Int(abs(apparent - target) * 2.2))
        if apparent > preferences.maximumComfortableHeatIndexF { risks.append("Heat stress") }
        if apparent < preferences.minimumComfortableWindChillF { risks.append("Cold stress") }

        let rainPenalty = preferences.avoidRain ? Int((hour.precipitationProbability ?? 0) * 0.75) + Int((hour.precipitationInches ?? 0) * 160) : Int((hour.precipitationProbability ?? 0) * 0.25)
        let rainScore = max(0, 100 - rainPenalty)
        if (hour.precipitationProbability ?? 0) >= 50 { risks.append("Rain likely") }
        if preferences.avoidSnow && (WeatherFormatters.weatherCode(hour.weatherCode).lowercased().contains("snow") || ((hour.precipitationProbability ?? 0) >= 35 && apparent <= 34)) {
            risks.append("Snow possible")
        }

        let wind = hour.windGustMph ?? hour.windSpeedMph ?? 0
        let windScore = max(0, 100 - Int(max(0, wind - preferences.maximumComfortableWindMph * 0.45) * 3.2))
        if wind >= preferences.maximumComfortableWindMph { risks.append("Gusty wind") }

        let aqiScore = aqi?.value.map { max(0, 100 - max(0, $0 - Int(preferences.maximumAcceptableAQI * 0.4))) }
        if let value = aqi?.value, Double(value) > preferences.maximumAcceptableAQI { risks.append("Poor AQI") }
        if aqi?.value == nil { reasons.append("AQI unavailable, excluded from score") }

        let alertScore = alerts.contains(where: \.isSevere) ? 35 : alerts.isEmpty ? 100 : 72
        if alerts.contains(where: \.isSevere) { risks.append("Severe alert active") }

        let uvScore = preferences.avoidHighUV ? max(0, 100 - Int(max(0, (hour.uvIndex ?? 0) - 5) * 10)) : 100
        if preferences.avoidHighUV && (hour.uvIndex ?? 0) >= 8 { risks.append("High UV") }

        let visibilityScore = 100
        if comfortScore >= 80 { reasons.append("Comfortable feels-like temperature") }
        if rainScore >= 85 { reasons.append("Low rain impact") }
        if windScore >= 85 { reasons.append("Manageable wind") }

        let components = [comfortScore, rainScore, windScore, alertScore, uvScore, visibilityScore] + (aqiScore.map { [$0] } ?? [])
        let overall = components.reduce(0, +) / max(components.count, 1)
        return HourlyPlanningScore(
            id: "\(locationId)-planning-\(Int(hour.time.timeIntervalSince1970))",
            locationId: locationId,
            time: hour.time,
            temperatureF: hour.temperatureF,
            apparentTemperatureF: apparent,
            rainScore: rainScore,
            windScore: windScore,
            aqiScore: aqiScore,
            alertScore: alertScore,
            comfortScore: comfortScore,
            uvScore: uvScore,
            visibilityScore: visibilityScore,
            overallScore: overall,
            reasons: reasons.isEmpty ? ["No strong positive weather signal"] : Array(reasons.prefix(3)),
            risks: risks
        )
    }

    private static func bestWindow(locationId: String, activity: PlanningActivityType, scores: [HourlyPlanningScore]) -> PlanningWindow {
        let adjusted = scores.map { ($0, activityScore($0, activity: activity)) }
        guard let best = adjusted.max(by: { $0.1 < $1.1 }) else {
            return emptyWindow(locationId: locationId, activity: activity)
        }
        let end = Calendar.current.date(byAdding: .hour, value: 3, to: best.0.time)
        let risks = best.0.risks
        let recommendation = "\(activity.title) window: \(WeatherFormatters.shortTime(best.0.time)) to \(WeatherFormatters.shortTime(end))."
        return PlanningWindow(
            id: "\(locationId)-\(activity.rawValue)-best",
            locationId: locationId,
            activityType: activity,
            startTime: best.0.time,
            endTime: end,
            score: best.1,
            label: scoreLabel(best.1),
            reasons: activityReasons(best.0, activity: activity),
            risks: risks,
            recommendation: recommendation
        )
    }

    private static func worstWindow(locationId: String, scores: [HourlyPlanningScore]) -> PlanningWindow {
        guard let worst = scores.min(by: { $0.overallScore < $1.overallScore }) else {
            return emptyWindow(locationId: locationId, activity: .worstWeather)
        }
        let end = Calendar.current.date(byAdding: .hour, value: 3, to: worst.time)
        return PlanningWindow(
            id: "\(locationId)-worst-weather",
            locationId: locationId,
            activityType: .worstWeather,
            startTime: worst.time,
            endTime: end,
            score: worst.overallScore,
            label: scoreLabel(worst.overallScore),
            reasons: worst.reasons,
            risks: worst.risks.isEmpty ? ["Lowest combined planning score in the next 24 hours"] : worst.risks,
            recommendation: "Avoid \(WeatherFormatters.shortTime(worst.time)) to \(WeatherFormatters.shortTime(end)) if you have flexibility."
        )
    }

    private static func activityScore(_ score: HourlyPlanningScore, activity: PlanningActivityType) -> Int {
        switch activity {
        case .overall:
            return score.overallScore
        case .dogWalk:
            return (score.comfortScore * 2 + score.rainScore + score.windScore + (score.aqiScore ?? 85)) / 5
        case .outdoorWork:
            return (score.comfortScore + score.rainScore + score.windScore * 2 + score.uvScore + (score.aqiScore ?? 85)) / 6
        case .exercise:
            return (score.comfortScore * 2 + score.rainScore + score.windScore + (score.aqiScore ?? 85)) / 5
        case .driving:
            return (score.rainScore * 2 + score.windScore + score.visibilityScore + score.alertScore) / 5
        case .custom:
            return score.overallScore
        case .worstWeather:
            return score.overallScore
        }
    }

    private static func activityReasons(_ score: HourlyPlanningScore, activity: PlanningActivityType) -> [String] {
        var reasons = score.reasons
        switch activity {
        case .dogWalk where score.apparentTemperatureF >= 85:
            reasons.append("Earlier is safer for paws and heat comfort.")
        case .driving where score.rainScore < 70:
            reasons.append("Rain may reduce road comfort in nearby windows.")
        case .exercise where score.aqiScore == nil:
            reasons.append("AQI is unavailable, so exercise scoring excludes air quality.")
        default:
            break
        }
        return Array(reasons.prefix(4))
    }

    private static func scoreLabel(_ score: Int) -> String {
        switch score {
        case 85...100: "Excellent"
        case 70..<85: "Good"
        case 55..<70: "Fair"
        case 40..<55: "Limited"
        default: "Poor"
        }
    }

    private static func emptyWindow(locationId: String, activity: PlanningActivityType) -> PlanningWindow {
        PlanningWindow(id: "\(locationId)-\(activity.rawValue)-empty", locationId: locationId, activityType: activity, startTime: nil, endTime: nil, score: 0, label: "Unavailable", reasons: [], risks: ["Hourly forecast is not loaded."], recommendation: "Load hourly forecast data to score this activity.")
    }
}

struct WeatherTimelineBuilder {
    static func build(snapshot: WeatherSnapshot?, planningWindows: [PlanningWindow], aqi: AQIReading?) -> [WeatherTimelineEvent] {
        guard let snapshot else { return [] }
        let locationId = snapshot.location.id
        let now = Date()
        let horizon = Calendar.current.date(byAdding: .hour, value: 30, to: now) ?? now
        let hours = snapshot.hourly.filter { $0.time >= Calendar.current.startOfDay(for: now) && $0.time <= horizon }
        var events: [WeatherTimelineEvent] = []
        if let today = snapshot.daily.first(where: { Calendar.current.isDateInToday($0.date) }) ?? snapshot.daily.first {
            if let sunrise = today.sunrise { events.append(event(locationId, sunrise, .sunrise, "Sunrise", "Daylight begins.", .info, "sunrise.fill", today.sourceLabel, 0.95)) }
            if let sunset = today.sunset { events.append(event(locationId, sunset, .sunset, "Sunset", "Evening cooling begins.", .info, "sunset.fill", today.sourceLabel, 0.95)) }
            events.append(event(locationId, today.date, .overnightLow, "Overnight low near \(WeatherFormatters.temperature(today.lowF))", "Daily forecast low from the loaded provider.", .info, "moon.stars.fill", today.sourceLabel, 0.75))
        }
        if let peakFeels = hours.max(by: { ($0.apparentTemperatureF ?? $0.temperatureF) < ($1.apparentTemperatureF ?? $1.temperatureF) }) {
            events.append(event(locationId, peakFeels.time, .feelsLikePeak, "Feels-like peak", "Feels like \(WeatherFormatters.temperature(peakFeels.apparentTemperatureF ?? peakFeels.temperatureF)).", .notable, "thermometer.sun.fill", "Open-Meteo hourly forecast", 0.78))
        }
        if let humidityPeak = hours.compactMap({ hour -> (HourlyForecast, Double)? in hour.humidity.map { (hour, $0) } }).max(by: { $0.1 < $1.1 }) {
            events.append(event(locationId, humidityPeak.0.time, .humidityPeak, "Humidity peak", "Humidity near \(WeatherFormatters.percent(humidityPeak.1)).", .info, "humidity.fill", "Open-Meteo hourly forecast", 0.72))
        }
        if let gustPeak = hours.compactMap({ hour -> (HourlyForecast, Double)? in hour.windGustMph.map { (hour, $0) } }).max(by: { $0.1 < $1.1 }) {
            let severity: ForecastChangeSeverity = gustPeak.1 >= 35 ? .major : gustPeak.1 >= 25 ? .notable : .info
            events.append(event(locationId, gustPeak.0.time, .windPeak, "Highest wind gust", "Gusts near \(WeatherFormatters.wind(gustPeak.1)).", severity, "wind", "Open-Meteo hourly forecast", 0.74))
        }
        if let uvPeak = hours.compactMap({ hour -> (HourlyForecast, Double)? in hour.uvIndex.map { (hour, $0) } }).max(by: { $0.1 < $1.1 }), uvPeak.1 >= 3 {
            events.append(event(locationId, uvPeak.0.time, .uvPeak, "UV peak", "UV index near \(String(format: "%.1f", uvPeak.1)).", uvPeak.1 >= 8 ? .notable : .info, "sun.max.trianglebadge.exclamationmark", "Open-Meteo hourly forecast", 0.68))
        }
        appendPrecipEvents(hours: hours, locationId: locationId, into: &events)
        if let storm = hours.first(where: { WeatherFormatters.weatherCode($0.weatherCode).lowercased().contains("thunder") }) {
            events.append(event(locationId, storm.time, .stormRisk, "Storm risk window", "Thunderstorm weather code appears in the hourly forecast.", .notable, "cloud.bolt.rain.fill", "Open-Meteo hourly forecast", 0.55))
        }
        if let best = planningWindows.first(where: { $0.activityType == .overall }), let start = best.startTime {
            events.append(event(locationId, start, .bestWindow, "Best outdoor comfort", best.recommendation, .info, "figure.walk.motion", "Planning score", 0.74))
        }
        if let worst = planningWindows.first(where: { $0.activityType == .worstWeather }), let start = worst.startTime {
            events.append(event(locationId, start, .worstWindow, "Worst weather window", worst.recommendation, .notable, "exclamationmark.triangle.fill", "Planning score", 0.70))
        }
        if let aqiValue = aqi?.value {
            events.append(event(locationId, now, .aqiPeak, "AQI status", "Current AQI is \(aqiValue).", aqiValue >= 101 ? .notable : .info, "aqi.medium", aqi?.source ?? "Air quality provider", 0.65))
        }
        return events.sorted { $0.timestamp < $1.timestamp }
    }

    private static func appendPrecipEvents(hours: [HourlyForecast], locationId: String, into events: inout [WeatherTimelineEvent]) {
        let wetHours = hours.filter { ($0.precipitationProbability ?? 0) >= 45 || ($0.precipitationInches ?? 0) >= 0.01 }
        if let start = wetHours.first {
            events.append(event(locationId, start.time, .rainStart, "Rain may start", "Rain probability reaches \(WeatherFormatters.percent(start.precipitationProbability)).", .notable, "cloud.rain.fill", "Open-Meteo hourly forecast", 0.62))
            if let stop = hours.first(where: { $0.time > start.time && (($0.precipitationProbability ?? 0) < 25 && ($0.precipitationInches ?? 0) < 0.01) }) {
                events.append(event(locationId, stop.time, .rainStop, "Rain may ease", "Rain probability falls below 25%.", .info, "cloud.sun.rain.fill", "Open-Meteo hourly forecast", 0.55))
            }
        }
        let snowHours = hours.filter { WeatherFormatters.weatherCode($0.weatherCode).lowercased().contains("snow") || (($0.precipitationProbability ?? 0) >= 35 && ($0.apparentTemperatureF ?? $0.temperatureF) <= 34) }
        if let snow = snowHours.first {
            events.append(event(locationId, snow.time, .snowStart, "Snow may start", "Snow signal appears in cold hourly conditions.", .notable, "snowflake", "Open-Meteo hourly forecast", 0.52))
            if let stop = hours.first(where: { $0.time > snow.time && !WeatherFormatters.weatherCode($0.weatherCode).lowercased().contains("snow") && ($0.precipitationProbability ?? 0) < 25 }) {
                events.append(event(locationId, stop.time, .snowStop, "Snow may ease", "Snow signal drops out of the hourly forecast.", .info, "cloud.sun.fill", "Open-Meteo hourly forecast", 0.48))
            }
        }
    }

    private static func event(_ locationId: String, _ timestamp: Date, _ type: WeatherTimelineEventType, _ title: String, _ detail: String, _ severity: ForecastChangeSeverity, _ icon: String, _ source: String, _ confidence: Double) -> WeatherTimelineEvent {
        WeatherTimelineEvent(id: "\(locationId)-\(type.rawValue)-\(Int(timestamp.timeIntervalSince1970))", locationId: locationId, timestamp: timestamp, eventType: type, title: title, detail: detail, severity: severity, icon: icon, source: source, confidence: confidence)
    }
}

private extension DailyForecast {
    var sourceLabel: String { "Open-Meteo daily forecast" }
}

struct WeatherBriefingEngine {
    static func briefing(snapshot: WeatherSnapshot?, memory: WeatherMemorySummary?, changes: [ForecastChange], confidence: ForecastConfidence?, planningWindows: [PlanningWindow], timeline: [WeatherTimelineEvent], isCached: Bool) -> WeatherBriefing? {
        guard let snapshot else { return nil }
        let locationId = snapshot.location.id
        let today = snapshot.daily.first(where: { Calendar.current.isDateInToday($0.date) }) ?? snapshot.daily.first
        let tomorrow = snapshot.daily.dropFirst().first
        let current = snapshot.current
        let best = planningWindows.first { $0.activityType == .overall }
        let worst = planningWindows.first { $0.activityType == .worstWeather }
        let mainConcern = mainConcern(snapshot: snapshot, memory: memory, planningWindows: planningWindows)
        let watch = watchItems(snapshot: snapshot, memory: memory, timeline: timeline, planningWindows: planningWindows)
        let summary = daySummary(current: current, today: today, timeline: timeline, best: best, mainConcern: mainConcern)
        let sourceSummary = confidence?.sourceAgreement.first(where: { $0.id == "forecast-provider" })?.detail ?? "Open-Meteo provides the loaded forecast snapshot; NWS and RainViewer add alert/radar context when available."

        return WeatherBriefing(
            id: "\(locationId)-briefing-\(Int(snapshot.fetchedAt.timeIntervalSince1970))",
            locationId: locationId,
            generatedAt: Date(),
            title: "Daily Weather Briefing",
            summary: summary,
            mainConcern: mainConcern,
            bestWindowStart: best?.startTime,
            bestWindowEnd: best?.endTime,
            worstWindowStart: worst?.startTime,
            worstWindowEnd: worst?.endTime,
            whatChanged: changes.prefix(5).map(\.explanation),
            whatToWatch: watch,
            tonightSummary: tonightSummary(snapshot: snapshot),
            tomorrowSummary: tomorrowSummary(today: today, tomorrow: tomorrow),
            confidenceLabel: confidence?.overallLabel ?? "Tracking begins now",
            sourceSummary: sourceSummary,
            isCached: isCached
        )
    }

    private static func daySummary(current: CurrentWeather?, today: DailyForecast?, timeline: [WeatherTimelineEvent], best: PlanningWindow?, mainConcern: String) -> String {
        var parts: [String] = []
        if let current {
            parts.append("Now it is \(WeatherFormatters.temperature(current.temperatureF)) and feels like \(WeatherFormatters.temperature(current.apparentTemperatureF ?? current.temperatureF)).")
        }
        if let today {
            parts.append("Today runs from about \(WeatherFormatters.temperature(today.lowF)) to \(WeatherFormatters.temperature(today.highF)).")
            if (today.precipitationProbability ?? 0) >= 40 {
                parts.append("Rain chances rise as high as \(WeatherFormatters.percent(today.precipitationProbability)).")
            }
            if today.snowInches >= 0.1 {
                parts.append("Snow is possible with \(WeatherFormatters.inches(today.snowInches)) in the loaded daily forecast.")
            }
        }
        if let best, let start = best.startTime, let end = best.endTime {
            parts.append("The best outdoor window is \(WeatherFormatters.shortTime(start)) to \(WeatherFormatters.shortTime(end)).")
        }
        if let rain = timeline.first(where: { $0.eventType == .rainStart }) {
            parts.append("Rain may start around \(WeatherFormatters.shortTime(rain.timestamp)).")
        }
        parts.append("Main concern: \(mainConcern).")
        return parts.joined(separator: " ")
    }

    private static func mainConcern(snapshot: WeatherSnapshot, memory: WeatherMemorySummary?, planningWindows: [PlanningWindow]) -> String {
        if let alert = snapshot.alerts.first(where: \.isSevere) { return alert.event }
        if snapshot.hourly.prefix(24).contains(where: { WeatherFormatters.weatherCode($0.weatherCode).lowercased().contains("thunder") }) { return "Thunderstorm risk" }
        if let peak = snapshot.hourly.prefix(24).map({ $0.apparentTemperatureF ?? $0.temperatureF }).max(), peak >= 95 { return "Heat and feels-like stress" }
        if let low = snapshot.hourly.prefix(24).map({ $0.apparentTemperatureF ?? $0.temperatureF }).min(), low <= 15 { return "Cold and wind chill risk" }
        if let gust = snapshot.hourly.prefix(24).compactMap(\.windGustMph).max(), gust >= 35 { return "Gusty wind" }
        if let rain = snapshot.daily.first?.precipitationProbability, rain >= 55 { return "Rain timing" }
        if let snow = snapshot.daily.first?.snowInches, snow >= 0.5 { return "Snow timing" }
        if let worst = planningWindows.first(where: { $0.activityType == .worstWeather }), worst.score < 50 { return "Limited outdoor comfort" }
        if let days = memory?.daysSinceRain, days >= 14, (snapshot.daily.first?.rainInches ?? 0) > 0 { return "Rain returning after a dry stretch" }
        return "No major weather issue"
    }

    private static func watchItems(snapshot: WeatherSnapshot, memory: WeatherMemorySummary?, timeline: [WeatherTimelineEvent], planningWindows: [PlanningWindow]) -> [String] {
        var items: [String] = []
        if let rain = timeline.first(where: { $0.eventType == .rainStart }) { items.append("Rain may start around \(WeatherFormatters.shortTime(rain.timestamp)).") }
        if let snow = timeline.first(where: { $0.eventType == .snowStart }) { items.append("Snow may start around \(WeatherFormatters.shortTime(snow.timestamp)).") }
        if let peak = snapshot.hourly.prefix(24).map({ $0.apparentTemperatureF ?? $0.temperatureF }).max(), peak >= 90 { items.append("Feels-like temperatures may reach \(WeatherFormatters.temperature(peak)).") }
        if let gust = snapshot.hourly.prefix(24).compactMap(\.windGustMph).max(), gust >= 30 { items.append("Wind gusts may reach \(WeatherFormatters.wind(gust)).") }
        if let alert = snapshot.alerts.first { items.append("Official alert active: \(alert.event).") }
        if let days = memory?.daysSinceRain, days >= 14, (snapshot.daily.first?.rainInches ?? 0) > 0 { items.append("Last measurable rain was \(days) days ago; rain may return in this forecast.") }
        if let worst = planningWindows.first(where: { $0.activityType == .worstWeather }), let start = worst.startTime { items.append("Worst window begins near \(WeatherFormatters.shortTime(start)).") }
        if items.isEmpty { items.append("No major weather risks stand out in the loaded data.") }
        return Array(items.prefix(5))
    }

    private static func tonightSummary(snapshot: WeatherSnapshot) -> String {
        let calendar = Calendar.current
        let eveningHours = snapshot.hourly.filter { hour in
            let hourValue = calendar.component(.hour, from: hour.time)
            return hourValue >= 18 || hourValue <= 5
        }.prefix(12)
        guard !eveningHours.isEmpty else { return "Tonight preview is limited because overnight hourly data is not loaded." }
        let low = eveningHours.map(\.temperatureF).min()
        let rain = eveningHours.compactMap(\.precipitationProbability).max()
        let wind = eveningHours.compactMap(\.windGustMph).max()
        return "Tonight trends toward \(WeatherFormatters.temperature(low)). Peak rain chance is \(WeatherFormatters.percent(rain)), with gusts near \(WeatherFormatters.wind(wind))."
    }

    private static func tomorrowSummary(today: DailyForecast?, tomorrow: DailyForecast?) -> String {
        guard let tomorrow else { return "Tomorrow preview is not loaded yet." }
        var parts = ["Tomorrow looks \(WeatherFormatters.weatherCode(tomorrow.weatherCode).lowercased()), with a high near \(WeatherFormatters.temperature(tomorrow.highF))."]
        if let today {
            let delta = tomorrow.highF - today.highF
            if abs(delta) >= 3 {
                parts.append(delta > 0 ? "That is warmer than today." : "That is cooler than today.")
            }
            if tomorrow.precipitationInches > today.precipitationInches + 0.05 {
                parts.append("It looks wetter than today.")
            } else if tomorrow.precipitationInches + 0.05 < today.precipitationInches {
                parts.append("It looks drier than today.")
            }
        }
        return parts.joined(separator: " ")
    }
}

struct SmartNotificationEngine {
    static func defaultRules() -> [SmartNotificationRule] {
        let now = Date()
        return SmartNotificationType.allCases.map { type in
            SmartNotificationRule(
                id: type.rawValue,
                name: type.title,
                type: type,
                isEnabled: defaultEnabled(type),
                thresholdValue: defaultThreshold(type),
                thresholdUnit: defaultUnit(type),
                severity: defaultSeverity(type),
                locationScope: .selectedLocation,
                quietHoursEnabled: true,
                quietHoursStart: "22:00",
                quietHoursEnd: "07:00",
                createdAt: now,
                updatedAt: now
            )
        }
    }

    static func evaluate(snapshot: WeatherSnapshot?, briefing: WeatherBriefing?, memory: WeatherMemorySummary?, rules: [SmartNotificationRule], history: [SmartNotificationHistoryItem], planningWindows: [PlanningWindow]) -> [SmartNotificationCandidate] {
        guard let snapshot else { return [] }
        let now = Date()
        let hours = snapshot.hourly.filter { $0.time >= now && $0.time <= (Calendar.current.date(byAdding: .hour, value: 24, to: now) ?? now) }
        let historyKeys = Set(history.map(\.dedupeKey))
        return rules.filter(\.isEnabled).compactMap { rule in
            guard let candidate = candidate(for: rule, snapshot: snapshot, hours: hours, briefing: briefing, memory: memory, planningWindows: planningWindows, now: now) else { return nil }
            let duplicate = historyKeys.contains(candidate.dedupeKey)
            let quiet = isQuietHours(rule: rule, date: now) && rule.severity != .critical
            var next = candidate
            if duplicate {
                next.shouldDeliver = false
                next.suppressionReason = "Duplicate suppressed by anti-spam history."
            } else if quiet {
                next.shouldDeliver = false
                next.suppressionReason = "Quiet hours are active."
            }
            return next
        }
    }

    static func historyItems(from candidates: [SmartNotificationCandidate], locationId: String) -> [SmartNotificationHistoryItem] {
        candidates.filter(\.shouldDeliver).map { candidate in
            SmartNotificationHistoryItem(id: "\(candidate.id)-history", ruleId: candidate.ruleId, type: candidate.type, title: candidate.title, message: candidate.message, severity: candidate.severity, copilotPrompt: candidate.copilotPrompt, deepLinkDestination: candidate.deepLinkDestination, deliveredAt: Date(), dedupeKey: candidate.dedupeKey, locationId: locationId)
        }
    }

    static func status(rules: [SmartNotificationRule], history: [SmartNotificationHistoryItem], candidates: [SmartNotificationCandidate], deliveryEnabled: Bool) -> SmartNotificationStatus {
        SmartNotificationStatus(
            activeRuleCount: rules.filter(\.isEnabled).count,
            lastNotification: history.first,
            nextLikelyAlert: candidates.first?.message ?? "No smart notification condition is active right now.",
            quietHoursSummary: rules.first?.quietHoursEnabled == true ? "Quiet hours \(rules.first?.quietHoursStart ?? "22:00")-\(rules.first?.quietHoursEnd ?? "07:00")" : "Quiet hours off",
            deliverySummary: deliveryEnabled ? "Delivery enabled" : "Delivery disabled; rules are evaluated as previews.",
            candidates: candidates
        )
    }

    private static func candidate(for rule: SmartNotificationRule, snapshot: WeatherSnapshot, hours: [HourlyForecast], briefing: WeatherBriefing?, memory: WeatherMemorySummary?, planningWindows: [PlanningWindow], now: Date) -> SmartNotificationCandidate? {
        switch rule.type {
        case .rainStartingSoon:
            guard let hour = hours.first(where: { ($0.precipitationProbability ?? 0) >= max(rule.thresholdValue, 40) }) else { return nil }
            return make(rule, snapshot, "Rain may start soon", "Rain chance reaches \(WeatherFormatters.percent(hour.precipitationProbability)) around \(WeatherFormatters.shortTime(hour.time)).", hour.time)
        case .rainStoppingSoon:
            guard let wet = hours.first(where: { ($0.precipitationProbability ?? 0) >= 45 }),
                  let stop = hours.first(where: { $0.time > wet.time && ($0.precipitationProbability ?? 0) < 25 }) else { return nil }
            return make(rule, snapshot, "Rain may stop soon", "Rain chances fall below 25% around \(WeatherFormatters.shortTime(stop.time)).", stop.time)
        case .heavyRainExpected:
            guard let wettest = snapshot.daily.first(where: { $0.rainInches >= rule.thresholdValue }) else { return nil }
            return make(rule, snapshot, "Heavy rain expected", "Daily rain may reach \(WeatherFormatters.inches(wettest.rainInches)) on \(WeatherFormatters.day(wettest.date)).", wettest.date)
        case .firstRainAfterDryStretch:
            guard let days = memory?.daysSinceRain, days >= 10, (snapshot.daily.first?.rainInches ?? 0) > 0 else { return nil }
            return make(rule, snapshot, "Rain may return", "Last measurable rain was \(days) days ago. Rain may return in the current forecast.", snapshot.fetchedAt)
        case .rainTotalExceeded:
            guard (snapshot.daily.first?.rainInches ?? 0) >= rule.thresholdValue else { return nil }
            return make(rule, snapshot, "Rain threshold met", "Today forecast rain is \(WeatherFormatters.inches(snapshot.daily.first?.rainInches)).", snapshot.fetchedAt)
        case .wettestDayPossible:
            guard let todayRain = snapshot.daily.first?.rainInches, let wettest = memory?.wettestDayThisYear?.rainInches, todayRain > wettest else { return nil }
            return make(rule, snapshot, "Wettest day possible", "Today could exceed the current wettest day in local memory.", snapshot.fetchedAt)
        case .snowStartingSoon:
            guard let hour = hours.first(where: { WeatherFormatters.weatherCode($0.weatherCode).lowercased().contains("snow") || (($0.precipitationProbability ?? 0) >= 35 && ($0.apparentTemperatureF ?? $0.temperatureF) <= 34) }) else { return nil }
            return make(rule, snapshot, "Snow may start", "Snow signal appears around \(WeatherFormatters.shortTime(hour.time)).", hour.time)
        case .snowStoppingSoon:
            guard let snow = hours.first(where: { WeatherFormatters.weatherCode($0.weatherCode).lowercased().contains("snow") }),
                  let stop = hours.first(where: { $0.time > snow.time && !WeatherFormatters.weatherCode($0.weatherCode).lowercased().contains("snow") }) else { return nil }
            return make(rule, snapshot, "Snow may stop", "Snow signal eases around \(WeatherFormatters.shortTime(stop.time)).", stop.time)
        case .heavySnowExpected, .snowTotalExceeded:
            guard let snow = snapshot.daily.first(where: { $0.snowInches >= rule.thresholdValue }) else { return nil }
            return make(rule, snapshot, "Snow threshold met", "Snow may reach \(WeatherFormatters.inches(snow.snowInches)) on \(WeatherFormatters.day(snow.date)).", snow.date)
        case .firstSnowOfSeason:
            guard (memory?.snowThisSeason ?? 0) == 0, (snapshot.daily.first?.snowInches ?? 0) > 0.1 else { return nil }
            return make(rule, snapshot, "First snow of season possible", "Snow appears in the current daily forecast.", snapshot.fetchedAt)
        case .severeAlertIssued, .severeAlertUpgraded:
            guard let alert = snapshot.alerts.first(where: \.isSevere) else { return nil }
            return make(rule, snapshot, alert.event, alert.headline, alert.startsAt ?? snapshot.fetchedAt)
        case .flashFloodWarning:
            return alertCandidate(rule, snapshot, contains: "flash flood")
        case .tornadoWarning:
            return alertCandidate(rule, snapshot, contains: "tornado")
        case .severeThunderstormWarning:
            return alertCandidate(rule, snapshot, contains: "severe thunderstorm")
        case .winterStormWarning:
            return alertCandidate(rule, snapshot, contains: "winter storm")
        case .heatIndexThreshold:
            guard let peak = hours.map({ $0.apparentTemperatureF ?? $0.temperatureF }).max(), peak >= rule.thresholdValue else { return nil }
            return make(rule, snapshot, "Heat index threshold", "Feels-like temperatures may reach \(WeatherFormatters.temperature(peak)).", snapshot.fetchedAt)
        case .windChillThreshold:
            guard let low = hours.map({ $0.apparentTemperatureF ?? $0.temperatureF }).min(), low <= rule.thresholdValue else { return nil }
            return make(rule, snapshot, "Wind chill threshold", "Feels-like temperatures may fall near \(WeatherFormatters.temperature(low)).", snapshot.fetchedAt)
        case .muggyHumidity:
            guard let dew = hours.compactMap(\.dewPointF).max(), dew >= rule.thresholdValue else { return nil }
            return make(rule, snapshot, "Muggy humidity", "Dew point may reach \(WeatherFormatters.temperature(dew)).", snapshot.fetchedAt)
        case .dangerousComfort:
            guard let worst = planningWindows.first(where: { $0.activityType == .worstWeather }), worst.score <= Int(rule.thresholdValue) else { return nil }
            return make(rule, snapshot, "Outdoor comfort risk", worst.recommendation, worst.startTime ?? snapshot.fetchedAt)
        case .comfortImproved:
            guard let best = planningWindows.first(where: { $0.activityType == .overall }), best.score >= Int(rule.thresholdValue) else { return nil }
            return make(rule, snapshot, "Comfort improves", best.recommendation, best.startTime ?? snapshot.fetchedAt)
        case .bestOutdoorWindowStarting:
            guard let best = planningWindows.first(where: { $0.activityType == .overall }), let start = best.startTime, abs(start.timeIntervalSince(now)) < 3600 else { return nil }
            return make(rule, snapshot, "Best outdoor window starting", best.recommendation, start)
        case .highWindExpected, .windGustThreshold:
            guard let peak = hours.compactMap(\.windGustMph).max(), peak >= rule.thresholdValue else { return nil }
            return make(rule, snapshot, "High wind expected", "Wind gusts may reach \(WeatherFormatters.wind(peak)).", snapshot.fetchedAt)
        case .windAdvisoryIssued:
            return alertCandidate(rule, snapshot, contains: "wind advisory")
        case .aqiWorsened, .aqiImproved, .aqiUnhealthy:
            return nil
        case .morningBriefing:
            guard let briefing else { return nil }
            return make(rule, snapshot, "Morning briefing", briefing.summary, snapshot.fetchedAt)
        case .eveningPreview:
            guard let briefing else { return nil }
            return make(rule, snapshot, "Evening preview", briefing.tomorrowSummary, snapshot.fetchedAt)
        case .weekendPreview:
            guard snapshot.daily.count >= 5 else { return nil }
            return make(rule, snapshot, "Weekend weather preview", "The 5-day forecast is loaded. Open Best Time Today for planning windows.", snapshot.fetchedAt)
        case .travelHeadsUp:
            guard let driving = planningWindows.first(where: { $0.activityType == .driving }), driving.score < 55 else { return nil }
            return make(rule, snapshot, "Driving weather heads-up", driving.recommendation, driving.startTime ?? snapshot.fetchedAt)
        case .savedRouteRiskIncreased, .routeWeatherWorsening:
            if let driving = planningWindows.first(where: { $0.activityType == .driving }), driving.score <= Int(max(rule.thresholdValue, 55)) {
                return make(rule, snapshot, "Route weather risk increased", driving.recommendation, driving.startTime ?? snapshot.fetchedAt)
            }
            guard let hour = rainSnowHour(hours, threshold: 40) ?? highWindHour(hours, threshold: 35) else { return nil }
            return make(rule, snapshot, "Route weather may worsen", "Loaded route guidance sees worse weather around \(WeatherFormatters.shortTime(hour.time)). Traffic and closures are not connected.", hour.time)
        case .rainSnowExpectedOnCommute, .rainStartingDuringNormalWalkTime, .rainSnowAddedToTripForecast:
            guard let hour = rainSnowHour(hours, threshold: max(rule.thresholdValue, 35)) else { return nil }
            return make(rule, snapshot, "Rain/snow appears in forecast", "Rain or snow signal appears around \(WeatherFormatters.shortTime(hour.time)) in the loaded hourly forecast.", hour.time)
        case .severeAlertAffectsSavedRoute, .tripDestinationAlertIssued:
            guard let alert = snapshot.alerts.first(where: \.isSevere) ?? snapshot.alerts.first else { return nil }
            return make(rule, snapshot, alert.event, "\(alert.headline) Route and trip impact is based on the selected weather location, not live road closures.", alert.startsAt ?? snapshot.fetchedAt)
        case .betterDepartureWindowStarting:
            guard let driving = planningWindows.first(where: { $0.activityType == .driving }),
                  let start = driving.startTime,
                  driving.score >= Int(max(rule.thresholdValue, 65)),
                  abs(start.timeIntervalSince(now)) <= 7200
            else { return nil }
            return make(rule, snapshot, "Better departure window starting", driving.recommendation, start)
        case .bestDogWalkWindowStarting:
            guard let dogWalk = planningWindows.first(where: { $0.activityType == .dogWalk }),
                  let start = dogWalk.startTime,
                  dogWalk.score >= Int(max(rule.thresholdValue, 70)),
                  abs(start.timeIntervalSince(now)) <= 7200
            else { return nil }
            return make(rule, snapshot, "Best dog walk window starting", dogWalk.recommendation, start)
        case .avoidWalkDueToWeather:
            if let alert = snapshot.alerts.first(where: \.isSevere) {
                return make(rule, snapshot, "Avoid dog walk right now", alert.headline, alert.startsAt ?? snapshot.fetchedAt)
            }
            guard let dogWalk = planningWindows.first(where: { $0.activityType == .dogWalk }), dogWalk.score <= Int(max(rule.thresholdValue, 45)) else { return nil }
            return make(rule, snapshot, "Avoid dog walk due to weather", dogWalk.recommendation, dogWalk.startTime ?? snapshot.fetchedAt)
        case .pavementHeatWarning, .heatIndexExceededActivityThreshold:
            guard let hour = hotHour(hours, threshold: max(rule.thresholdValue, 90)) else { return nil }
            return make(rule, snapshot, "Heat threshold exceeded", "Feels-like temperature may reach \(WeatherFormatters.temperature(hour.apparentTemperatureF ?? hour.temperatureF)). Pavement guidance is estimated from air and feels-like temperature.", hour.time)
        case .drivingRiskIncreased, .leaveEarlierRecommendation:
            if let driving = planningWindows.first(where: { $0.activityType == .driving }), driving.score <= Int(max(rule.thresholdValue, 55)) {
                return make(rule, snapshot, "Driving risk increased", driving.recommendation, driving.startTime ?? snapshot.fetchedAt)
            }
            guard let hour = rainSnowHour(hours, threshold: 45) ?? highWindHour(hours, threshold: 35) else { return nil }
            return make(rule, snapshot, "Leave earlier may help", "Driving weather worsens around \(WeatherFormatters.shortTime(hour.time)) in the loaded forecast.", hour.time)
        case .visibilityRisk:
            if let alert = snapshot.alerts.first(where: { "\($0.event) \($0.headline)".lowercased().contains("fog") }) {
                return make(rule, snapshot, alert.event, alert.headline, alert.startsAt ?? snapshot.fetchedAt)
            }
            guard let hour = fogHour(hours) else { return nil }
            return make(rule, snapshot, "Visibility risk", "Fog or low-visibility weather appears around \(WeatherFormatters.shortTime(hour.time)).", hour.time)
        case .highWindOnRoute:
            guard let hour = highWindHour(hours, threshold: max(rule.thresholdValue, 35)) else { return nil }
            return make(rule, snapshot, "High wind on route", "Gusts may reach \(WeatherFormatters.wind(hour.windGustMph ?? hour.windSpeedMph)) around \(WeatherFormatters.shortTime(hour.time)).", hour.time)
        case .snowIceRiskOnRoute:
            guard let hour = snowIceHour(hours) else { return nil }
            return make(rule, snapshot, "Snow/ice risk on route", "Snow or freezing-weather signal appears around \(WeatherFormatters.shortTime(hour.time)).", hour.time)
        case .tripForecastWorsened:
            guard let day = snapshot.daily.prefix(5).first(where: { $0.rainInches >= 0.25 || $0.snowInches >= 0.5 || ($0.precipitationProbability ?? 0) >= 60 }) else { return nil }
            return make(rule, snapshot, "Trip forecast worsened", "\(WeatherFormatters.day(day.date)) now has a stronger precipitation signal.", day.date)
        case .packingSuggestionChanged:
            if let hour = rainSnowHour(hours, threshold: 40) {
                return make(rule, snapshot, "Packing suggestion changed", "Add rain/snow gear for weather around \(WeatherFormatters.shortTime(hour.time)).", hour.time)
            }
            guard let hour = hotHour(hours, threshold: 90) ?? coldHour(hours, threshold: 35) else { return nil }
            return make(rule, snapshot, "Packing suggestion changed", "Temperature comfort changes around \(WeatherFormatters.shortTime(hour.time)); adjust layers.", hour.time)
        case .forecastConfidenceChanged:
            guard let briefing, briefing.confidenceLabel.lowercased().contains("low") || briefing.confidenceLabel.lowercased().contains("limited") || briefing.confidenceLabel.lowercased().contains("uncertain") else { return nil }
            return make(rule, snapshot, "Forecast confidence changed", briefing.sourceSummary, snapshot.fetchedAt)
        case .outdoorComfortDropped:
            guard let worst = planningWindows.first(where: { $0.activityType == .worstWeather }) ?? planningWindows.first(where: { $0.activityType == .overall }),
                  worst.score <= Int(max(rule.thresholdValue, 45))
            else { return nil }
            return make(rule, snapshot, "Outdoor comfort dropped", worst.recommendation, worst.startTime ?? snapshot.fetchedAt)
        case .aqiExceededActivityThreshold:
            guard let value = snapshot.aqi?.value, Double(value) >= max(rule.thresholdValue, 101) else { return nil }
            return make(rule, snapshot, "AQI threshold exceeded", "AQI is \(value). Outdoor activity guidance includes AQI only when a provider value is available.", snapshot.fetchedAt)
        case .longDryStreak:
            guard let days = memory?.daysSinceRain, days >= Int(rule.thresholdValue) else { return nil }
            return make(rule, snapshot, "Long dry streak", "Last measurable rain was \(days) days ago.", snapshot.fetchedAt)
        case .longWetStreak:
            guard let wet = memory?.longestWetStreak, wet >= Int(rule.thresholdValue) else { return nil }
            return make(rule, snapshot, "Long wet streak", "Wet streak reached \(wet) days in local memory.", snapshot.fetchedAt)
        case .wettestDayThisYear:
            guard let wettest = memory?.wettestDayThisYear else { return nil }
            return make(rule, snapshot, "Wettest day this year", "\(WeatherFormatters.day(wettest.date)) holds \(WeatherFormatters.inches(wettest.rainInches)).", wettest.date)
        case .snowiestDayThisSeason:
            guard let snowiest = memory?.snowiestDayThisSeason else { return nil }
            return make(rule, snapshot, "Snowiest day this season", "\(WeatherFormatters.day(snowiest.date)) holds \(WeatherFormatters.inches(snowiest.snowInches)).", snowiest.date)
        case .rainAboveNormal, .snowBelowNormal:
            return nil
        }
    }

    private static func alertCandidate(_ rule: SmartNotificationRule, _ snapshot: WeatherSnapshot, contains text: String) -> SmartNotificationCandidate? {
        guard let alert = snapshot.alerts.first(where: { "\($0.event) \($0.headline)".lowercased().contains(text) }) else { return nil }
        return make(rule, snapshot, alert.event, alert.headline, alert.startsAt ?? snapshot.fetchedAt)
    }

    private static func rainSnowHour(_ hours: [HourlyForecast], threshold: Double) -> HourlyForecast? {
        hours.first { hour in
            let condition = WeatherFormatters.weatherCode(hour.weatherCode).lowercased()
            return (hour.precipitationProbability ?? 0) >= threshold ||
                (hour.precipitationInches ?? 0) >= 0.02 ||
                condition.contains("rain") ||
                condition.contains("snow") ||
                condition.contains("sleet")
        }
    }

    private static func snowIceHour(_ hours: [HourlyForecast]) -> HourlyForecast? {
        hours.first { hour in
            let apparent = hour.apparentTemperatureF ?? hour.temperatureF
            let condition = WeatherFormatters.weatherCode(hour.weatherCode).lowercased()
            return condition.contains("snow") ||
                condition.contains("sleet") ||
                condition.contains("freezing") ||
                ((hour.precipitationProbability ?? 0) >= 35 && apparent <= 34)
        }
    }

    private static func fogHour(_ hours: [HourlyForecast]) -> HourlyForecast? {
        hours.first { hour in
            let condition = WeatherFormatters.weatherCode(hour.weatherCode).lowercased()
            return condition.contains("fog") || condition.contains("mist") || condition.contains("haze")
        }
    }

    private static func highWindHour(_ hours: [HourlyForecast], threshold: Double) -> HourlyForecast? {
        hours.first { max($0.windGustMph ?? 0, $0.windSpeedMph ?? 0) >= threshold }
    }

    private static func hotHour(_ hours: [HourlyForecast], threshold: Double) -> HourlyForecast? {
        hours.first { ($0.apparentTemperatureF ?? $0.temperatureF) >= threshold }
    }

    private static func coldHour(_ hours: [HourlyForecast], threshold: Double) -> HourlyForecast? {
        hours.first { ($0.apparentTemperatureF ?? $0.temperatureF) <= threshold }
    }

    private static func make(_ rule: SmartNotificationRule, _ snapshot: WeatherSnapshot, _ title: String, _ message: String, _ eventDate: Date) -> SmartNotificationCandidate {
        let dayKey = WeatherFormatters.fullDate(eventDate)
        let dedupe = "\(snapshot.location.id)-\(rule.type.rawValue)-\(dayKey)-\(Int(eventDate.timeIntervalSince1970 / 3600))"
        return SmartNotificationCandidate(id: "\(dedupe)-candidate", ruleId: rule.id, type: rule.type, title: title, message: message, severity: rule.severity, copilotPrompt: rule.type.weatherCopilotPrompt, deepLinkDestination: .weatherCopilot, generatedAt: Date(), dedupeKey: dedupe, shouldDeliver: true, suppressionReason: nil)
    }

    private static func isQuietHours(rule: SmartNotificationRule, date: Date) -> Bool {
        guard rule.quietHoursEnabled,
              let start = minutes(rule.quietHoursStart),
              let end = minutes(rule.quietHoursEnd)
        else { return false }
        let components = Calendar.current.dateComponents([.hour, .minute], from: date)
        let minute = (components.hour ?? 0) * 60 + (components.minute ?? 0)
        if start < end {
            return minute >= start && minute <= end
        }
        return minute >= start || minute <= end
    }

    private static func minutes(_ value: String) -> Int? {
        let parts = value.split(separator: ":").compactMap { Int($0) }
        guard parts.count == 2 else { return nil }
        return parts[0] * 60 + parts[1]
    }

    private static func defaultEnabled(_ type: SmartNotificationType) -> Bool {
        switch type {
        case .rainAboveNormal, .snowBelowNormal, .aqiImproved, .aqiWorsened:
            false
        default:
            true
        }
    }

    private static func defaultThreshold(_ type: SmartNotificationType) -> Double {
        switch type {
        case .heavyRainExpected, .rainTotalExceeded: 0.50
        case .heavySnowExpected, .snowTotalExceeded: 1.0
        case .heatIndexThreshold: 95
        case .windChillThreshold: 10
        case .muggyHumidity: 65
        case .dangerousComfort: 40
        case .comfortImproved: 75
        case .savedRouteRiskIncreased, .routeWeatherWorsening, .drivingRiskIncreased, .leaveEarlierRecommendation: 55
        case .betterDepartureWindowStarting, .bestDogWalkWindowStarting: 70
        case .avoidWalkDueToWeather, .outdoorComfortDropped: 45
        case .rainSnowExpectedOnCommute, .rainStartingDuringNormalWalkTime, .rainSnowAddedToTripForecast: 40
        case .pavementHeatWarning, .heatIndexExceededActivityThreshold: 90
        case .highWindExpected, .windGustThreshold: 35
        case .highWindOnRoute: 35
        case .aqiUnhealthy: 101
        case .aqiExceededActivityThreshold: 101
        case .longDryStreak: 14
        case .longWetStreak: 5
        default: 1
        }
    }

    private static func defaultUnit(_ type: SmartNotificationType) -> String {
        switch type {
        case .heavyRainExpected, .rainTotalExceeded, .heavySnowExpected, .snowTotalExceeded: "in"
        case .heatIndexThreshold, .windChillThreshold, .muggyHumidity, .pavementHeatWarning, .heatIndexExceededActivityThreshold: "F"
        case .highWindExpected, .windGustThreshold, .highWindOnRoute: "mph"
        case .aqiUnhealthy, .aqiExceededActivityThreshold: "AQI"
        case .savedRouteRiskIncreased, .routeWeatherWorsening, .drivingRiskIncreased, .leaveEarlierRecommendation, .betterDepartureWindowStarting, .bestDogWalkWindowStarting, .avoidWalkDueToWeather, .outdoorComfortDropped: "score"
        case .rainSnowExpectedOnCommute, .rainStartingDuringNormalWalkTime, .rainSnowAddedToTripForecast: "%"
        case .longDryStreak, .longWetStreak: "days"
        default: "event"
        }
    }

    private static func defaultSeverity(_ type: SmartNotificationType) -> SmartNotificationSeverity {
        switch type {
        case .tornadoWarning, .flashFloodWarning, .severeThunderstormWarning, .winterStormWarning, .severeAlertIssued, .severeAlertUpgraded, .severeAlertAffectsSavedRoute, .tripDestinationAlertIssued:
            .critical
        case .heavyRainExpected, .heavySnowExpected, .heatIndexThreshold, .windChillThreshold, .highWindExpected, .aqiUnhealthy, .snowIceRiskOnRoute, .highWindOnRoute, .pavementHeatWarning, .heatIndexExceededActivityThreshold, .aqiExceededActivityThreshold, .avoidWalkDueToWeather, .drivingRiskIncreased, .routeWeatherWorsening:
            .warning
        case .rainStartingSoon, .snowStartingSoon, .windGustThreshold, .travelHeadsUp, .rainSnowExpectedOnCommute, .visibilityRisk, .leaveEarlierRecommendation, .tripForecastWorsened, .rainSnowAddedToTripForecast, .savedRouteRiskIncreased, .outdoorComfortDropped:
            .watch
        default:
            .advisory
        }
    }
}
