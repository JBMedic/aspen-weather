import Foundation

struct WeatherEvidenceBuilder {
    static func evidence(for intent: WeatherCopilotIntent, answerId: String, context: WeatherCopilotContext) -> [WeatherCopilotEvidence] {
        var items: [WeatherCopilotEvidence] = []
        func add(_ type: WeatherCopilotEvidenceSourceType, _ name: String, _ timestamp: Date?, _ summary: String, _ confidence: String, estimated: Bool = false, cached: Bool = false) {
            items.append(WeatherCopilotEvidence(
                id: "\(answerId)-evidence-\(items.count)",
                answerId: answerId,
                sourceType: type,
                sourceName: name,
                timestamp: timestamp,
                valueSummary: summary,
                confidence: confidence,
                isEstimated: estimated,
                isCached: cached
            ))
        }

        if intent == .unsupportedNonWeather {
            add(.guardrail, "Weather-only guardrail", Date(), WeatherCopilotEngine.nonWeatherMessage, "High")
            return items
        }

        let snapshot = context.snapshot
        let cached = snapshot?.isCached ?? false
        switch intent {
        case .currentWeather:
            if let current = snapshot?.current {
                add(.currentWeather, current.source, current.time, "\(WeatherFormatters.temperature(current.temperatureF)), \(WeatherFormatters.weatherCode(current.weatherCode))", current.quality.title, cached: cached)
            }
        case .hourlyForecast, .stormApproaching:
            add(.hourlyForecast, "Open-Meteo hourly", snapshot?.fetchedAt, "\(snapshot?.hourly.count ?? 0) loaded hourly forecast points", cached ? "Cached" : "Live", cached: cached)
            if let motion = context.radarMotion {
                add(.radar, motion.source, motion.generatedAt, motion.explanation, motion.confidence, estimated: motion.isEstimated, cached: cached)
            }
        case .dailyForecast:
            add(.dailyForecast, "Open-Meteo daily", snapshot?.fetchedAt, "\(snapshot?.daily.count ?? 0) loaded daily forecast points", cached ? "Cached" : "Live", cached: cached)
        case .feelsLikeExplanation, .heatIndex, .windChill, .humidityComfort, .dewPoint:
            if let feelsLike = context.feelsLike {
                add(.feelsLike, feelsLike.source, feelsLike.timestamp, feelsLike.explanation, "\(Int(feelsLike.confidence * 100))%", estimated: feelsLike.isEstimated, cached: cached)
            }
        case .lastRain, .rainTotals, .wettestDay, .weatherMemory:
            if let memory = context.memory {
                add(.weatherMemory, memory.source, snapshot?.fetchedAt, "Rain memory: today \(WeatherFormatters.inches(memory.rainToday)), month \(WeatherFormatters.inches(memory.rainThisMonth))", memory.quality.title, cached: cached)
                add(.rainHistory, memory.source, memory.lastRainDate, "Last rain \(WeatherFormatters.day(memory.lastRainDate)), \(WeatherFormatters.inches(memory.lastRainAmount))", memory.quality.title, cached: cached)
            }
        case .lastSnow, .snowTotals, .snowiestDay:
            if let memory = context.memory {
                add(.weatherMemory, memory.source, snapshot?.fetchedAt, "Snow memory: season \(WeatherFormatters.inches(memory.snowThisSeason))", memory.quality.title, cached: cached)
                add(.snowHistory, memory.source, memory.lastSnowDate, "Last snow \(WeatherFormatters.day(memory.lastSnowDate)), \(WeatherFormatters.inches(memory.lastSnowAmount))", memory.quality.title, cached: cached)
            }
        case .severeAlerts:
            add(.alerts, "NWS alerts", snapshot?.fetchedAt, "\(snapshot?.alerts.count ?? 0) active alert\(snapshot?.alerts.count == 1 ? "" : "s") loaded", cached ? "Cached" : "Official when available", cached: cached)
        case .radarStatus:
            add(.radar, "RainViewer radar", snapshot?.fetchedAt, "\(snapshot?.radarFrames.count ?? 0) radar frame\(snapshot?.radarFrames.count == 1 ? "" : "s") loaded", cached ? "Cached" : "Live/catalog", cached: cached)
            if let motion = context.radarMotion {
                add(.radar, motion.source, motion.generatedAt, motion.explanation, motion.confidence, estimated: motion.isEstimated, cached: cached)
            }
        case .forecastChanges:
            add(.forecastSnapshots, "Local forecast snapshots", snapshot?.fetchedAt, "\(context.forecastChanges.count) tracked forecast change\(context.forecastChanges.count == 1 ? "" : "s")", cached ? "Cached" : "Local comparison", cached: cached)
        case .forecastConfidence:
            if let confidence = context.forecastConfidence {
                add(.forecastSnapshots, "Forecast confidence engine", confidence.timestamp, "\(confidence.overallLabel), score \(confidence.overallScore)", confidence.overallLabel, cached: cached)
            }
        case .bestTimeToday:
            add(.planner, "Best Time Today", snapshot?.fetchedAt, "\(context.planningWindows.count) planning window\(context.planningWindows.count == 1 ? "" : "s")", cached ? "Cached" : "Rule-based", cached: cached)
        case .dogWalkPlanner:
            if let dog = context.dogWalk {
                add(.planner, "Dog Walk Planner", dog.date, "\(dog.bestWindow). \(dog.pavementRisk)", "Rule-based", estimated: true, cached: cached)
            }
        case .drivingWeather:
            if let driving = context.drivingRisk {
                add(.planner, "Driving Weather", driving.timestamp, "\(driving.riskLabel), \(driving.mainConcern)", "Rule-based", estimated: true, cached: cached)
            }
        case .routeWeather:
            if let route = context.routePlan {
                add(.routeWeather, route.source, route.updatedAt, "\(route.riskLabel), \(route.checkpoints.count) estimated checkpoints", "Estimated", estimated: true, cached: cached)
            }
        case .tripWeather:
            if let trip = context.tripPlan {
                add(.dailyForecast, "Trip Weather", trip.updatedAt, "\(trip.tripName). \(trip.travelDayRisk)", trip.confidenceLabel, cached: cached)
            }
        case .airQuality:
            let aqi = snapshot?.aqi
            add(.airQuality, aqi?.source ?? "AirNow", snapshot?.fetchedAt, aqi?.value.map { "AQI \($0), \(aqi?.category ?? "Unknown")" } ?? "AQI unavailable; no value invented", aqi?.quality.title ?? "Unavailable", cached: cached)
        case .climateComparison:
            add(.climateNormals, context.climateComparison.source, snapshot?.fetchedAt, context.climateComparison.detail, context.climateComparison.quality.title, cached: cached)
        case .weatherJournal:
            add(.journal, "Local Weather Journal", context.journalEntries.first?.updatedAt, "\(context.journalEntries.count) local journal entr\(context.journalEntries.count == 1 ? "y" : "ies")", "Local", cached: cached)
        case .weatherReplay:
            add(.replay, "Local Weather Replay", context.replayEvents.first?.peakTime, "\(context.replayEvents.count) replay event\(context.replayEvents.count == 1 ? "" : "s")", "Local/estimated when labeled", cached: cached)
        case .settingsHelp:
            add(.currentWeather, "Provider status", Date(), "\(context.providerStatuses.count) weather provider status record\(context.providerStatuses.count == 1 ? "" : "s")", "Local status")
        case .unsupportedNonWeather:
            break
        }

        if items.isEmpty {
            add(.guardrail, "Available weather data check", Date(), "The app does not have enough loaded weather data for this answer.", "Unavailable")
        }
        return items
    }
}
