import Foundation

struct RoutePlannerStorage {
    static var folderURL: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first ?? FileManager.default.temporaryDirectory
        return base.appendingPathComponent("AspenWeather", isDirectory: true).appendingPathComponent("RouteOutdoorPlanner", isDirectory: true)
    }

    static func ensureFolder() throws {
        try FileManager.default.createDirectory(at: folderURL, withIntermediateDirectories: true)
    }
}

struct RoutePlannerSettingsStore {
    static func load() -> RouteOutdoorPlannerSettings {
        let url = RoutePlannerStorage.folderURL.appendingPathComponent("settings.json")
        guard let data = try? Data(contentsOf: url),
              let settings = try? JSONDecoder.withWeatherDates.decode(RouteOutdoorPlannerSettings.self, from: data)
        else { return .standard }
        return settings
    }

    static func save(_ settings: RouteOutdoorPlannerSettings) {
        do {
            try RoutePlannerStorage.ensureFolder()
            let data = try JSONEncoder.withWeatherDates.encode(settings)
            try data.write(to: RoutePlannerStorage.folderURL.appendingPathComponent("settings.json"), options: [.atomic])
        } catch {
        }
    }
}

struct SavedRouteStore {
    static func loadRoutes() -> [RouteWeatherPlan] {
        let url = RoutePlannerStorage.folderURL.appendingPathComponent("saved-routes.json")
        guard let data = try? Data(contentsOf: url),
              let routes = try? JSONDecoder.withWeatherDates.decode([RouteWeatherPlan].self, from: data)
        else { return [] }
        return routes
    }

    static func saveRoutes(_ routes: [RouteWeatherPlan]) {
        do {
            try RoutePlannerStorage.ensureFolder()
            let data = try JSONEncoder.withWeatherDates.encode(routes)
            try data.write(to: RoutePlannerStorage.folderURL.appendingPathComponent("saved-routes.json"), options: [.atomic])
        } catch {
        }
    }
}

struct RouteCheckpointBuilder {
    static func build(routeId: String, start: WeatherLocation, destination: WeatherLocation, stops: [WeatherLocation], departure: Date, duration: TimeInterval, snapshot: WeatherSnapshot?, alerts: [WeatherAlert], aqi: AQIReading?, maxCheckpoints: Int = 8) -> [RouteWeatherCheckpoint] {
        let points = [start] + stops + [destination]
        let totalSegments = max(points.count - 1, 1)
        let totalCheckpoints = min(maxCheckpoints, max(3, totalSegments * 3))
        return (0..<totalCheckpoints).map { index in
            let progress = totalCheckpoints == 1 ? 0 : Double(index) / Double(totalCheckpoints - 1)
            let segmentProgress = progress * Double(totalSegments)
            let segmentIndex = min(Int(segmentProgress), totalSegments - 1)
            let localProgress = segmentProgress - Double(segmentIndex)
            let a = points[segmentIndex]
            let b = points[segmentIndex + 1]
            let lat = a.latitude + (b.latitude - a.latitude) * localProgress
            let lon = a.longitude + (b.longitude - a.longitude) * localProgress
            let eta = departure.addingTimeInterval(duration * progress)
            let hour = nearestHour(to: eta, in: snapshot?.hourly ?? [])
            let risk = riskScore(hour: hour, alerts: alerts, aqi: aqi)
            let type = precipitationType(hour: hour)
            let name: String
            if index == 0 {
                name = "Start: \(start.displayName)"
            } else if index == totalCheckpoints - 1 {
                name = "Arrive: \(destination.displayName)"
            } else {
                name = "Checkpoint \(index + 1)"
            }
            return RouteWeatherCheckpoint(
                id: "\(routeId)-checkpoint-\(index)",
                routeId: routeId,
                sequence: index,
                coordinate: RadarCoordinate(latitude: lat, longitude: lon),
                displayName: name,
                eta: eta,
                temperature: hour?.temperatureF,
                feelsLike: hour.map { $0.apparentTemperatureF ?? $0.temperatureF },
                condition: WeatherFormatters.weatherCode(hour?.weatherCode),
                precipitationProbability: hour?.precipitationProbability,
                precipitationType: type,
                windSpeed: hour?.windSpeedMph,
                windGust: hour?.windGustMph,
                visibility: nil,
                aqi: aqi?.value,
                activeAlertCount: alerts.count,
                riskScore: risk,
                riskLabel: RouteWeatherRiskLabel.label(for: risk).rawValue,
                explanation: explanation(hour: hour, alerts: alerts, aqi: aqi)
            )
        }
    }

    static func nearestHour(to date: Date, in hours: [HourlyForecast]) -> HourlyForecast? {
        hours.min { abs($0.time.timeIntervalSince(date)) < abs($1.time.timeIntervalSince(date)) }
    }

    static func precipitationType(hour: HourlyForecast?) -> PrecipitationType {
        guard let hour else { return .dry }
        let condition = WeatherFormatters.weatherCode(hour.weatherCode).lowercased()
        if condition.contains("snow") { return .snow }
        if (hour.precipitationInches ?? 0) > 0 || (hour.precipitationProbability ?? 0) >= 45 { return .rain }
        return .dry
    }

    static func riskScore(hour: HourlyForecast?, alerts: [WeatherAlert], aqi: AQIReading?) -> Int {
        guard let hour else { return alerts.isEmpty ? 25 : 45 }
        var score = 0
        let apparent = hour.apparentTemperatureF ?? hour.temperatureF
        let precip = hour.precipitationProbability ?? 0
        let rainAmount = hour.precipitationInches ?? 0
        let condition = WeatherFormatters.weatherCode(hour.weatherCode).lowercased()
        score += min(30, Int(precip * 0.25) + Int(rainAmount * 120))
        if condition.contains("snow") || (precip >= 35 && apparent <= 34) { score += 24 }
        if apparent <= 32 && precip >= 25 { score += 16 }
        if (hour.windGustMph ?? hour.windSpeedMph ?? 0) >= 35 { score += 16 }
        if condition.contains("fog") { score += 18 }
        if condition.contains("thunder") { score += 18 }
        if alerts.contains(where: \.isSevere) { score += 28 } else if !alerts.isEmpty { score += 12 }
        if let value = aqi?.value, value >= 151 { score += 10 }
        if apparent >= 100 || apparent <= 5 { score += 10 }
        let hourValue = Calendar.current.component(.hour, from: hour.time)
        if hourValue < 6 || hourValue >= 21 { score += 6 }
        return min(100, score)
    }

    private static func explanation(hour: HourlyForecast?, alerts: [WeatherAlert], aqi: AQIReading?) -> String {
        guard let hour else { return "Checkpoint weather is unavailable from the loaded hourly forecast." }
        var parts: [String] = []
        if (hour.precipitationProbability ?? 0) >= 45 { parts.append("Precipitation chances increase near this ETA.") }
        if WeatherFormatters.weatherCode(hour.weatherCode).lowercased().contains("snow") { parts.append("Snow signal appears in the loaded hourly forecast.") }
        if (hour.windGustMph ?? 0) >= 35 { parts.append("Wind gusts may affect travel comfort.") }
        if alerts.contains(where: \.isSevere) { parts.append("A severe alert is active for the loaded location.") }
        if let value = aqi?.value, value >= 101 { parts.append("AQI may affect outdoor comfort.") }
        return parts.isEmpty ? "No major route weather concern at this checkpoint." : parts.joined(separator: " ")
    }
}

struct RouteWeatherService {
    static func defaultPlan(savedLocations: [WeatherLocation], selectedLocation: WeatherLocation?, snapshot: WeatherSnapshot?, alerts: [WeatherAlert], aqi: AQIReading?, settings: RouteOutdoorPlannerSettings) -> RouteWeatherPlan? {
        guard settings.routeWeatherEnabled else { return nil }
        let start = selectedLocation ?? snapshot?.location ?? savedLocations.first
        let destination = savedLocations.first { $0.id != start?.id } ?? start
        guard let start, let destination else { return nil }
        let departure = Calendar.current.date(bySettingHour: settings.defaultDepartureHour, minute: 0, second: 0, of: Date()) ?? Date()
        return buildPlan(routeName: "\(start.name) to \(destination.name)", start: start, destination: destination, stops: [], departure: max(departure, Date()), snapshot: snapshot, alerts: alerts, aqi: aqi, settings: settings, isFavorite: false)
    }

    static func buildPlan(routeName: String, start: WeatherLocation, destination: WeatherLocation, stops: [WeatherLocation], departure: Date, snapshot: WeatherSnapshot?, alerts: [WeatherAlert], aqi: AQIReading?, settings: RouteOutdoorPlannerSettings, isFavorite: Bool = false) -> RouteWeatherPlan {
        let distance = distanceMiles(from: start, to: destination)
        let duration = max(20 * 60, distance / 45.0 * 3600)
        let routeId = "route-\(start.id)-\(destination.id)"
        let checkpointLimit = min(12, max(3, Int(ceil(distance / max(settings.checkpointIntervalMiles, 1))) + 1))
        let checkpoints = RouteCheckpointBuilder.build(routeId: routeId, start: start, destination: destination, stops: stops, departure: departure, duration: duration, snapshot: snapshot, alerts: alerts, aqi: aqi, maxCheckpoints: checkpointLimit)
        let risk = checkpoints.map(\.riskScore).max() ?? 0
        let label = RouteWeatherRiskLabel.label(for: risk).rawValue
        let concern = mainConcern(from: checkpoints)
        let best = DrivingRiskEngine.bestDepartureWindow(hours: snapshot?.hourly ?? [], alerts: alerts, aqi: aqi).best
        let worst = DrivingRiskEngine.bestDepartureWindow(hours: snapshot?.hourly ?? [], alerts: alerts, aqi: aqi).worst
        let summary = risk >= 61
            ? "Route Weather: \(label). \(concern)"
            : "Route Weather: \(label). \(concern)"
        return RouteWeatherPlan(
            id: routeId,
            routeName: routeName,
            startLocation: start,
            destinationLocation: destination,
            stops: stops,
            departureTime: departure,
            estimatedArrivalTime: departure.addingTimeInterval(duration),
            routeDistance: distance,
            routeDuration: duration,
            checkpoints: checkpoints,
            riskScore: risk,
            riskLabel: label,
            mainConcern: concern,
            bestDepartureWindow: best,
            worstDepartureWindow: worst,
            summary: summary,
            source: "Estimated straight-line route checkpoints + loaded Open-Meteo hourly forecast. No traffic or road-closure provider is connected.",
            createdAt: Date(),
            updatedAt: Date(),
            isFavorite: isFavorite,
            lastCheckedAt: Date()
        )
    }

    static func refresh(route: RouteWeatherPlan, snapshot: WeatherSnapshot?, alerts: [WeatherAlert], aqi: AQIReading?, settings: RouteOutdoorPlannerSettings) -> RouteWeatherPlan {
        buildPlan(routeName: route.routeName, start: route.startLocation, destination: route.destinationLocation, stops: route.stops, departure: route.departureTime, snapshot: snapshot, alerts: alerts, aqi: aqi, settings: settings, isFavorite: route.isFavorite)
    }

    static func distanceMiles(from start: WeatherLocation, to destination: WeatherLocation) -> Double {
        let earthRadius = 3958.8
        let lat1 = start.latitude * .pi / 180
        let lat2 = destination.latitude * .pi / 180
        let dLat = (destination.latitude - start.latitude) * .pi / 180
        let dLon = (destination.longitude - start.longitude) * .pi / 180
        let a = sin(dLat / 2) * sin(dLat / 2) + cos(lat1) * cos(lat2) * sin(dLon / 2) * sin(dLon / 2)
        return earthRadius * 2 * atan2(sqrt(a), sqrt(1 - a))
    }

    private static func mainConcern(from checkpoints: [RouteWeatherCheckpoint]) -> String {
        let worst = checkpoints.max { $0.riskScore < $1.riskScore }
        guard let worst else { return "Route weather unavailable." }
        if worst.riskScore <= 20 { return "No major weather concern on the estimated route." }
        return "\(worst.displayName): \(worst.explanation)"
    }
}

struct DrivingRiskEngine {
    static func risk(snapshot: WeatherSnapshot?, alerts: [WeatherAlert], aqi: AQIReading?, route: RouteWeatherPlan?, settings: RouteOutdoorPlannerSettings = .standard) -> DrivingWeatherRisk {
        let locationId = snapshot?.location.id ?? "none"
        let hours = Array((snapshot?.hourly ?? []).prefix(12))
        let routeRisk = route?.riskScore ?? 0
        let rainProbabilityWeight = settings.avoidHeavyRainDriving ? 0.8 : 0.35
        let rainAmountWeight = settings.avoidHeavyRainDriving ? 180.0 : 90.0
        let rainScores = hours.map { hour -> Int in
            let probability = hour.precipitationProbability ?? 0
            let amount = hour.precipitationInches ?? 0
            return min(100, Int(probability * rainProbabilityWeight + amount * rainAmountWeight))
        }
        let rain = rainScores.max() ?? 0
        let hasSnow = hours.contains { hour in
            let condition = WeatherFormatters.weatherCode(hour.weatherCode).lowercased()
            let apparent = hour.apparentTemperatureF ?? hour.temperatureF
            return condition.contains("snow") || ((hour.precipitationProbability ?? 0) >= 35 && apparent <= 34)
        }
        let hasIce = hours.contains { hour in
            let apparent = hour.apparentTemperatureF ?? hour.temperatureF
            return apparent <= 32 && (hour.precipitationProbability ?? 0) >= 25
        }
        let snow = settings.avoidSnowIceDriving && hasSnow ? 55 : 0
        let ice = settings.avoidSnowIceDriving && hasIce ? 60 : 0
        let windScores = hours.map { hour -> Int in
            let windValue = hour.windGustMph ?? hour.windSpeedMph ?? 0
            return Int(max(0, (windValue - 20) * 3))
        }
        let wind = windScores.max() ?? 0
        let hasFog = hours.contains { WeatherFormatters.weatherCode($0.weatherCode).lowercased().contains("fog") }
        let visibility = settings.avoidLowVisibilityDriving && hasFog ? 55 : 0
        let alert = alerts.contains(where: \.isSevere) ? 75 : alerts.isEmpty ? 0 : 30
        let night = hours.contains { hour in
            let h = Calendar.current.component(.hour, from: hour.time)
            return h < 6 || h >= 21
        } ? 15 : 0
        let rawScore = max(routeRisk, (rain + snow + ice + wind + visibility + alert + night) / 3)
        let score = min(100, Int(Double(rawScore) * settings.drivingRiskSensitivity))
        let label = RouteWeatherRiskLabel.label(for: score).rawValue
        let factors = [
            (rain, "rain"),
            (snow, "snow"),
            (ice, "ice/freezing risk"),
            (wind, "wind gusts"),
            (visibility, "fog/visibility"),
            (alert, "official alerts")
        ].sorted { $0.0 > $1.0 }
        let concern = factors.first(where: { $0.0 > 0 })?.1 ?? "no major road weather factor"
        let windows = bestDepartureWindow(hours: snapshot?.hourly ?? [], alerts: alerts, aqi: aqi)
        return DrivingWeatherRisk(
            id: "\(locationId)-driving-\(Int(Date().timeIntervalSince1970))",
            locationId: locationId,
            routeId: route?.id,
            timestamp: Date(),
            riskScore: score,
            riskLabel: label,
            rainRisk: rain,
            snowRisk: snow,
            iceRisk: ice,
            windRisk: wind,
            visibilityRisk: visibility,
            alertRisk: alert,
            nightDrivingRisk: night,
            mainConcern: concern,
            recommendation: score >= 61 ? "Delay or leave earlier if you can; \(concern) is the main road-weather concern." : "Driving weather is manageable in the loaded forecast. Keep an eye on hourly changes.",
            bestDepartureWindow: windows.best,
            worstDepartureWindow: windows.worst
        )
    }

    static func bestDepartureWindow(hours: [HourlyForecast], alerts: [WeatherAlert], aqi: AQIReading?) -> (best: String, worst: String) {
        let upcoming = hours.filter { $0.time >= Date() }.prefix(18)
        guard !upcoming.isEmpty else { return ("Unavailable", "Unavailable") }
        let scored = upcoming.map { hour -> (HourlyForecast, Int) in
            let risk = RouteCheckpointBuilder.riskScore(hour: hour, alerts: alerts, aqi: aqi)
            return (hour, risk)
        }
        let best = scored.min { $0.1 < $1.1 }?.0
        let worst = scored.max { $0.1 < $1.1 }?.0
        return (windowText(best?.time), windowText(worst?.time))
    }

    private static func windowText(_ start: Date?) -> String {
        guard let start else { return "Unavailable" }
        let end = Calendar.current.date(byAdding: .hour, value: 2, to: start)
        return "\(WeatherFormatters.shortTime(start))-\(WeatherFormatters.shortTime(end))"
    }
}

struct OutdoorPlanningEngine {
    static func plans(snapshot: WeatherSnapshot?, alerts: [WeatherAlert], aqi: AQIReading?, settings: RouteOutdoorPlannerSettings) -> [OutdoorActivityPlan] {
        OutdoorActivityKind.allCases.map { plan(activity: $0, snapshot: snapshot, alerts: alerts, aqi: aqi, settings: settings) }.compactMap { $0 }
    }

    static func plan(activity: OutdoorActivityKind, snapshot: WeatherSnapshot?, alerts: [WeatherAlert], aqi: AQIReading?, settings: RouteOutdoorPlannerSettings) -> OutdoorActivityPlan? {
        guard let snapshot else { return nil }
        let now = Date()
        let planId = "\(snapshot.location.id)-\(activity.rawValue)-\(Int(Calendar.current.startOfDay(for: now).timeIntervalSince1970))"
        let scores = snapshot.hourly.filter { $0.time >= now && $0.time <= (Calendar.current.date(byAdding: .hour, value: 30, to: now) ?? now) }.map {
            score(hour: $0, planId: planId, activity: activity, alerts: alerts, aqi: aqi, settings: settings)
        }
        guard !scores.isEmpty else { return nil }
        let best = scores.max { $0.overallScore < $1.overallScore }
        let worst = scores.min { $0.overallScore < $1.overallScore }
        let concern = worst?.explanation ?? "Hourly activity weather is unavailable."
        return OutdoorActivityPlan(
            id: planId,
            activityType: activity,
            locationId: snapshot.location.id,
            date: now,
            preferredWindowStart: Calendar.current.date(bySettingHour: settings.preferredOutdoorStartHour, minute: 0, second: 0, of: now),
            preferredWindowEnd: Calendar.current.date(bySettingHour: settings.preferredOutdoorEndHour, minute: 0, second: 0, of: now),
            bestWindowStart: best?.hour,
            bestWindowEnd: best.flatMap { Calendar.current.date(byAdding: .hour, value: activity == .errands ? 2 : 3, to: $0.hour) },
            worstWindowStart: worst?.hour,
            worstWindowEnd: worst.flatMap { Calendar.current.date(byAdding: .hour, value: 2, to: $0.hour) },
            hourlyScores: scores,
            mainConcern: concern,
            recommendation: recommendation(activity: activity, best: best, worst: worst),
            createdAt: Date(),
            updatedAt: Date()
        )
    }

    static func score(hour: HourlyForecast, planId: String, activity: OutdoorActivityKind, alerts: [WeatherAlert], aqi: AQIReading?, settings: RouteOutdoorPlannerSettings) -> ActivityHourlyScore {
        let apparent = hour.apparentTemperatureF ?? hour.temperatureF
        let tempTarget = activity == .exercise ? 62.0 : activity == .dogWalk ? 64.0 : 70.0
        let tempScore = max(0, 100 - Int(abs(hour.temperatureF - tempTarget) * 2.1))
        let feelsScore = max(0, 100 - Int(abs(apparent - tempTarget) * 2.4))
        let precipPenalty = Int((hour.precipitationProbability ?? 0) * (settings.avoidRain ? 0.8 : 0.35)) + Int((hour.precipitationInches ?? 0) * 150)
        let precipScore = max(0, 100 - precipPenalty)
        let wind = hour.windGustMph ?? hour.windSpeedMph ?? 0
        let windLimit = settings.avoidHighWind ? (activity == .biking ? 18.0 : 24.0) : 34.0
        let windScore = max(0, 100 - Int(max(0, wind - windLimit) * 4))
        let aqiScore = settings.avoidPoorAQI ? aqi?.value.map { max(0, 100 - max(0, $0 - 60)) } : nil
        let uvScore = settings.avoidHighUV ? max(0, 100 - Int(max(0, (hour.uvIndex ?? 0) - 5) * 12)) : 100
        let visibilityScore = WeatherFormatters.weatherCode(hour.weatherCode).lowercased().contains("fog") ? 45 : 100
        let alertScore = alerts.contains(where: \.isSevere) ? 30 : alerts.isEmpty ? 100 : 75
        let activityBias: Int
        let condition = WeatherFormatters.weatherCode(hour.weatherCode).lowercased()
        switch activity {
        case .dogWalk:
            activityBias = apparent >= 85 || apparent <= 20 ? -18 : 0
        case .exercise:
            activityBias = apparent >= 88 || (aqi?.value ?? 0) >= 101 ? -20 : 0
        case .yardWork:
            activityBias = (hour.uvIndex ?? 0) >= 8 || apparent >= 90 ? -16 : 0
        case .driving:
            activityBias = settings.avoidSnow && condition.contains("snow") ? -18 : 0
        default:
            activityBias = settings.avoidSnow && condition.contains("snow") ? -10 : 0
        }
        let components = [tempScore, feelsScore, precipScore, windScore, uvScore, visibilityScore, alertScore] + (aqiScore.map { [$0] } ?? [])
        let overall = min(100, max(0, components.reduce(0, +) / max(components.count, 1) + activityBias))
        return ActivityHourlyScore(
            id: "\(planId)-\(Int(hour.time.timeIntervalSince1970))",
            activityPlanId: planId,
            hour: hour.time,
            overallScore: overall,
            temperatureScore: tempScore,
            feelsLikeScore: feelsScore,
            precipitationScore: precipScore,
            windScore: windScore,
            aqiScore: aqiScore,
            uvScore: uvScore,
            visibilityScore: visibilityScore,
            alertScore: alertScore,
            label: scoreLabel(overall),
            explanation: explanation(hour: hour, score: overall, activity: activity, alerts: alerts, aqi: aqi)
        )
    }

    private static func recommendation(activity: OutdoorActivityKind, best: ActivityHourlyScore?, worst: ActivityHourlyScore?) -> String {
        guard let best else { return "Hourly forecast is unavailable, so activity planning cannot be scored." }
        let end = Calendar.current.date(byAdding: .hour, value: 3, to: best.hour)
        let avoid = worst.map { " Avoid \(WeatherFormatters.shortTime($0.hour)) if possible: \($0.explanation)" } ?? ""
        return "Best \(activity.title.lowercased()) window: \(WeatherFormatters.shortTime(best.hour))-\(WeatherFormatters.shortTime(end)).\(avoid)"
    }

    private static func explanation(hour: HourlyForecast, score: Int, activity: OutdoorActivityKind, alerts: [WeatherAlert], aqi: AQIReading?) -> String {
        var parts: [String] = []
        let apparent = hour.apparentTemperatureF ?? hour.temperatureF
        if apparent >= 90 { parts.append("heat and humidity rise") }
        if apparent <= 25 { parts.append("cold stress is possible") }
        if (hour.precipitationProbability ?? 0) >= 45 { parts.append("rain/snow chance increases") }
        if (hour.windGustMph ?? 0) >= 30 { parts.append("gusty wind may matter") }
        if (hour.uvIndex ?? 0) >= 8 { parts.append("UV is high") }
        if let value = aqi?.value, value >= 101 { parts.append("AQI may affect comfort") }
        if alerts.contains(where: \.isSevere) { parts.append("an official severe alert is active") }
        if parts.isEmpty { return score >= 75 ? "Weather is favorable for \(activity.title.lowercased())." : "No single strong issue, but combined comfort is limited." }
        return parts.joined(separator: ", ").capitalized + "."
    }

    static func scoreLabel(_ score: Int) -> String {
        switch score {
        case 85...100: "Excellent"
        case 70..<85: "Good"
        case 55..<70: "Fair"
        case 40..<55: "Limited"
        default: "Avoid"
        }
    }
}

struct DogWalkWeatherEngine {
    static func recommendation(profile: DogWalkProfile, snapshot: WeatherSnapshot?, alerts: [WeatherAlert], aqi: AQIReading?, settings: RouteOutdoorPlannerSettings) -> DogWalkRecommendation? {
        guard let plan = OutdoorPlanningEngine.plan(activity: .dogWalk, snapshot: snapshot, alerts: alerts, aqi: aqi, settings: settings),
              let snapshot
        else { return nil }
        let best = plan.bestWindowStart.map { "\(WeatherFormatters.shortTime($0))-\(WeatherFormatters.shortTime(plan.bestWindowEnd))" } ?? "Unavailable"
        let short = plan.hourlyScores.first(where: { $0.overallScore >= 55 }).map { "\(WeatherFormatters.shortTime($0.hour)) for a shorter walk" } ?? "No safe short walk window found"
        let avoid = plan.worstWindowStart.map { "\(WeatherFormatters.shortTime($0))-\(WeatherFormatters.shortTime(plan.worstWindowEnd))" } ?? "Unavailable"
        let hottest = plan.hourlyScores.max { $0.feelsLikeScore < $1.feelsLikeScore }
        let apparentMax = snapshot.hourly.map { $0.apparentTemperatureF ?? $0.temperatureF }.max()
        let apparentMin = snapshot.hourly.map { $0.apparentTemperatureF ?? $0.temperatureF }.min()
        var heatThreshold = profile.heatSensitivity == .high ? 78.0 : profile.heatSensitivity == .normal ? 85.0 : 92.0
        var coldThreshold = profile.coldSensitivity == .high ? 35.0 : profile.coldSensitivity == .normal ? 25.0 : 15.0
        if profile.dogAge == .puppy || profile.dogAge == .senior {
            heatThreshold -= 4
            coldThreshold += 4
        }
        if profile.coatType == .thick {
            heatThreshold -= 3
        } else if profile.coatType == .short {
            coldThreshold += 3
        }
        if profile.dogSize == .small {
            coldThreshold += 3
        }
        let pavement = profile.pavementHeatWarningEnabled && (apparentMax ?? 0) >= heatThreshold ? "Estimated pavement heat risk; check pavement by touch before walking." : "No strong pavement heat signal in loaded weather."
        let heat = (apparentMax ?? 0) >= heatThreshold ? "Heat stress risk for this profile." : "Heat risk manageable."
        let cold = (apparentMin ?? 999) <= coldThreshold ? "Cold stress risk for this profile." : "Cold risk manageable."
        let storm = alerts.contains(where: \.isSevere) ? "Avoid walks during active severe alerts." : "No severe alert walk blocker loaded."
        let aqiRisk = (aqi?.value ?? 0) >= 101 ? "AQI may be uncomfortable for sensitive dogs." : "AQI unavailable or not elevated."
        return DogWalkRecommendation(
            id: "\(snapshot.location.id)-dogwalk-\(profile.id)",
            profileId: profile.id,
            locationId: snapshot.location.id,
            date: Date(),
            bestWindow: best,
            safeShortWindow: short,
            avoidWindow: avoid,
            heatRisk: heat,
            coldRisk: cold,
            pavementRisk: pavement,
            stormRisk: storm,
            aqiRisk: aqiRisk,
            recommendation: "Best dog walk: \(best). \(pavement)",
            explanation: hottest?.explanation ?? "Dog walk guidance uses practical weather comfort only, not veterinary diagnosis.",
            hourlyScores: plan.hourlyScores
        )
    }
}

struct ExerciseWeatherEngine {
    static func recommendation(snapshot: WeatherSnapshot?, alerts: [WeatherAlert], aqi: AQIReading?, settings: RouteOutdoorPlannerSettings) -> OutdoorActivityPlan? {
        OutdoorPlanningEngine.plan(activity: .exercise, snapshot: snapshot, alerts: alerts, aqi: aqi, settings: settings)
    }
}

struct TripWeatherPlanner {
    static func plan(destination: WeatherLocation?, snapshot: WeatherSnapshot?, route: RouteWeatherPlan?, confidence: ForecastConfidence?) -> TripWeatherPlan? {
        guard let snapshot else { return nil }
        let destination = destination ?? snapshot.location
        let start = Date()
        let end = Calendar.current.date(byAdding: .day, value: min(6, max(1, snapshot.daily.count - 1)), to: start) ?? start
        let summaries = snapshot.daily.prefix(7).map { day in
            TripDailyWeatherSummary(
                id: "\(destination.id)-trip-\(Int(day.date.timeIntervalSince1970))",
                date: day.date,
                condition: WeatherFormatters.weatherCode(day.weatherCode),
                highTemperature: day.highF,
                lowTemperature: day.lowF,
                rainProbability: day.precipitationProbability,
                rainTotal: day.rainInches,
                snowTotal: day.snowInches,
                heatRisk: day.highF >= 90 ? "Heat risk" : "Low heat risk",
                coldRisk: day.lowF <= 25 ? "Cold risk" : "Low cold risk",
                aqiRisk: "AQI unavailable unless provider is configured",
                summary: "\(WeatherFormatters.day(day.date)): \(WeatherFormatters.weatherCode(day.weatherCode)), high \(WeatherFormatters.temperature(day.highF)), rain \(WeatherFormatters.inches(day.rainInches))."
            )
        }
        let packing = packingSuggestions(days: Array(snapshot.daily.prefix(7)))
        let watch = whatToWatch(days: Array(snapshot.daily.prefix(7)), alerts: snapshot.alerts)
        return TripWeatherPlan(
            id: "\(destination.id)-trip-plan",
            tripName: "Trip to \(destination.displayName)",
            destination: destination,
            startDate: start,
            endDate: end,
            routeId: route?.id,
            dailySummaries: summaries,
            travelDayRisk: route?.riskLabel ?? "Route not selected",
            packingSuggestions: packing,
            alertSummary: snapshot.alerts.isEmpty ? "No active destination alerts loaded." : "\(snapshot.alerts.count) active alert\(snapshot.alerts.count == 1 ? "" : "s").",
            confidenceLabel: confidence?.overallLabel ?? "Confidence unavailable",
            whatToWatch: watch,
            createdAt: Date(),
            updatedAt: Date()
        )
    }

    private static func packingSuggestions(days: [DailyForecast]) -> [String] {
        var items: [String] = []
        if days.contains(where: { $0.rainInches >= 0.05 || ($0.precipitationProbability ?? 0) >= 45 }) { items.append("Pack rain gear or an umbrella.") }
        if days.contains(where: { $0.snowInches >= 0.1 }) { items.append("Pack winter footwear and warm layers.") }
        if days.contains(where: { $0.highF >= 88 }) { items.append("Pack heat-friendly clothing and plan hydration.") }
        if days.contains(where: { $0.lowF <= 35 }) { items.append("Pack cold-weather layers.") }
        if items.isEmpty { items.append("No specific weather packing item stands out in the loaded forecast.") }
        return items
    }

    private static func whatToWatch(days: [DailyForecast], alerts: [WeatherAlert]) -> [String] {
        var items = alerts.prefix(2).map { $0.event }
        if let wet = days.max(by: { $0.rainInches < $1.rainInches }), wet.rainInches >= 0.05 { items.append("Rain signal on \(WeatherFormatters.day(wet.date)).") }
        if let hot = days.max(by: { $0.highF < $1.highF }), hot.highF >= 88 { items.append("Heat risk on \(WeatherFormatters.day(hot.date)).") }
        if items.isEmpty { items.append("Forecast confidence naturally drops after the near-term window.") }
        return items
    }
}

struct WeatherReadinessEngine {
    static func checklists(snapshot: WeatherSnapshot?, driving: DrivingWeatherRisk?, dog: DogWalkRecommendation?, outdoorPlans: [OutdoorActivityPlan], route: RouteWeatherPlan?, aqi: AQIReading?) -> [WeatherReadinessChecklist] {
        guard let snapshot else { return [] }
        return WeatherReadinessMode.allCases.map { mode in
            checklist(mode: mode, snapshot: snapshot, driving: driving, dog: dog, outdoorPlans: outdoorPlans, route: route, aqi: aqi)
        }
    }

    private static func checklist(mode: WeatherReadinessMode, snapshot: WeatherSnapshot, driving: DrivingWeatherRisk?, dog: DogWalkRecommendation?, outdoorPlans: [OutdoorActivityPlan], route: RouteWeatherPlan?, aqi: AQIReading?) -> WeatherReadinessChecklist {
        var bring: [String] = []
        var avoid: [String] = []
        let current = snapshot.current
        if (snapshot.daily.first?.rainInches ?? 0) >= 0.05 || snapshot.hourly.prefix(8).contains(where: { ($0.precipitationProbability ?? 0) >= 45 }) { bring.append("Umbrella or rain jacket") }
        if (snapshot.daily.first?.snowInches ?? 0) >= 0.1 { bring.append("Winter footwear") }
        if (current?.apparentTemperatureF ?? current?.temperatureF ?? 70) >= 90 { bring.append("Water and heat breaks") }
        if (current?.apparentTemperatureF ?? current?.temperatureF ?? 70) <= 35 { bring.append("Warm layers") }
        if (current?.uvIndex ?? 0) >= 7 { bring.append("Sunscreen or shade plan") }
        if snapshot.alerts.contains(where: \.isSevere) { avoid.append("Unnecessary outdoor exposure during active severe alerts") }
        if (aqi?.value ?? 0) >= 101 { avoid.append("Long strenuous outdoor activity if sensitive to AQI") }
        let riskScore = max(driving?.riskScore ?? 0, route?.riskScore ?? 0, snapshot.alerts.contains(where: \.isSevere) ? 70 : 0)
        let label = RouteWeatherRiskLabel.label(for: riskScore).rawValue
        let concern: String
        switch mode {
        case .driving:
            concern = driving?.mainConcern ?? "Driving forecast unavailable"
        case .dogWalk:
            concern = dog?.heatRisk ?? dog?.stormRisk ?? "Dog walk profile guidance unavailable"
        case .outdoorWork:
            concern = outdoorPlans.first(where: { $0.activityType == .yardWork })?.mainConcern ?? "Outdoor work scoring unavailable"
        case .storm:
            concern = snapshot.alerts.first?.headline ?? "No active storm alert loaded"
        case .winter:
            concern = (snapshot.daily.first?.snowInches ?? 0) >= 0.1 ? "Snow is in the loaded forecast" : "No winter weather signal loaded"
        case .heat:
            concern = (current?.apparentTemperatureF ?? current?.temperatureF ?? 0) >= 90 ? "Feels-like heat may affect outdoor plans" : "Heat risk is not elevated"
        case .cold:
            concern = (current?.apparentTemperatureF ?? current?.temperatureF ?? 100) <= 35 ? "Cold may affect outdoor comfort" : "Cold risk is not elevated"
        case .poorAQI:
            if let value = aqi?.value {
                concern = value >= 101 ? "AQI is elevated" : "AQI is not elevated"
            } else {
                concern = "AQI unavailable"
            }
        case .today:
            concern = snapshot.alerts.first?.event ?? route?.mainConcern ?? "No major readiness concern loaded"
        }
        let timing = mode == .driving ? (driving?.bestDepartureWindow ?? "Unavailable") : outdoorPlans.first?.bestWindowStart.map { WeatherFormatters.shortTime($0) } ?? "Unavailable"
        return WeatherReadinessChecklist(
            id: "\(snapshot.location.id)-readiness-\(mode.rawValue)",
            mode: mode,
            locationId: snapshot.location.id,
            date: Date(),
            riskLabel: label,
            mainConcern: concern,
            items: bring.isEmpty ? ["No specific weather item required from loaded data"] : bring,
            avoidItems: avoid.isEmpty ? ["No specific avoid item from loaded data"] : avoid,
            timingRecommendation: timing == "Unavailable" ? "Timing recommendation unavailable." : "Best timing signal: \(timing).",
            summary: "\(mode.title): \(label). \(concern)",
            source: "Open-Meteo hourly/daily forecast + NWS alerts + local planner scoring"
        )
    }
}
