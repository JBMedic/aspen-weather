import Foundation

struct WeatherAnswerBuilder {
    static func answer(id: String, question: WeatherCopilotQuestion, evidence: [WeatherCopilotEvidence], context: WeatherCopilotContext) -> WeatherCopilotAnswer {
        if question.detectedIntent == .unsupportedNonWeather {
            return make(
                id: id,
                questionId: question.id,
                short: "Weather-only question needed.",
                text: WeatherCopilotEngine.nonWeatherMessage,
                evidence: evidence,
                actions: [],
                cached: false,
                partial: false,
                confidence: "High"
            )
        }

        if context.snapshot == nil && question.detectedIntent != .settingsHelp {
            return make(
                id: id,
                questionId: question.id,
                short: "No weather data loaded.",
                text: "I need a saved location and loaded weather snapshot before I can answer that from real weather data.",
                evidence: evidence,
                actions: [.openWeatherMemory],
                cached: false,
                partial: true,
                confidence: "Unavailable"
            )
        }

        let built = buildText(intent: question.detectedIntent, context: context)
        return make(
            id: id,
            questionId: question.id,
            short: built.short,
            text: built.text,
            evidence: evidence,
            actions: built.actions,
            cached: context.snapshot?.isCached ?? false,
            partial: built.partial,
            confidence: built.confidence ?? confidenceLabel(intent: question.detectedIntent, evidence: evidence, context: context)
        )
    }

    private static func buildText(intent: WeatherCopilotIntent, context: WeatherCopilotContext) -> (short: String, text: String, actions: [WeatherCopilotRelatedAction], partial: Bool, confidence: String?) {
        let snapshot = context.snapshot
        let memory = context.memory
        switch intent {
        case .currentWeather:
            guard let current = snapshot?.current else { return unavailable("Current weather is not loaded yet.", [.openWeatherMemory]) }
            let text = "Right now in \(snapshot?.location.displayName ?? "the selected location"), it is \(WeatherFormatters.temperature(current.temperatureF)) and \(WeatherFormatters.weatherCode(current.weatherCode).lowercased()). It feels like \(WeatherFormatters.temperature(current.apparentTemperatureF ?? current.temperatureF)), wind is \(WeatherFormatters.wind(current.windSpeedMph)), and humidity is \(WeatherFormatters.percent(current.humidity))."
            return ("\(WeatherFormatters.temperature(current.temperatureF)), \(WeatherFormatters.weatherCode(current.weatherCode))", text, [.openFeelsLike, .openRadar], false, current.quality.title)
        case .hourlyForecast:
            let hours = Array(snapshot?.hourly.prefix(8) ?? [])
            guard !hours.isEmpty else { return unavailable("Hourly forecast data is not loaded.", [.openWeatherMemory]) }
            let wettest = hours.max { ($0.precipitationProbability ?? 0) < ($1.precipitationProbability ?? 0) }
            let warmest = hours.max { $0.temperatureF < $1.temperatureF }
            let text = "The next loaded hours range from \(WeatherFormatters.temperature(hours.map(\.temperatureF).min())) to \(WeatherFormatters.temperature(warmest?.temperatureF)). The highest rain/snow chance is \(WeatherFormatters.percent(wettest?.precipitationProbability)) around \(WeatherFormatters.shortTime(wettest?.time))."
            return ("Hourly peak rain \(WeatherFormatters.percent(wettest?.precipitationProbability))", text, [.openRadar], false, nil)
        case .dailyForecast:
            let days = Array(snapshot?.daily.prefix(5) ?? [])
            guard !days.isEmpty else { return unavailable("Daily forecast data is not loaded.", [.openWeatherMemory]) }
            let wettest = days.max { $0.rainInches < $1.rainInches }
            let text = "The next \(days.count) days are loaded. The warmest high is \(WeatherFormatters.temperature(days.map(\.highF).max())), the coolest low is \(WeatherFormatters.temperature(days.map(\.lowF).min())), and the wettest day signal is \(WeatherFormatters.day(wettest?.date)) with \(WeatherFormatters.inches(wettest?.rainInches))."
            return ("\(days.count)-day forecast loaded", text, [.openForecastConfidence], false, nil)
        case .lastRain:
            guard let memory else { return unavailable("Rain memory is unavailable until precipitation history loads.", [.openRainHistory]) }
            let text = memory.lastRainDate.map { "Last measurable rain was \(memory.daysSinceRain.map { "\($0) day\($0 == 1 ? "" : "s") ago" } ?? "on \(WeatherFormatters.day($0))"). The last rain record shows \(WeatherFormatters.inches(memory.lastRainAmount)) on \(WeatherFormatters.day($0))." } ?? "No measurable rain record is loaded for this location yet."
            return ("Last rain \(WeatherFormatters.day(memory.lastRainDate))", text, [.openRainHistory, .openWeatherMemory], memory.lastRainDate == nil, memory.quality.title)
        case .lastSnow:
            guard let memory else { return unavailable("Snow memory is unavailable until precipitation history loads.", [.openSnowHistory]) }
            let text = memory.lastSnowDate.map { "Last measurable snow was \(memory.daysSinceSnow.map { "\($0) day\($0 == 1 ? "" : "s") ago" } ?? "on \(WeatherFormatters.day($0))"). The last snow record shows \(WeatherFormatters.inches(memory.lastSnowAmount)) on \(WeatherFormatters.day($0))." } ?? "No measurable snow record is loaded for this location yet."
            return ("Last snow \(WeatherFormatters.day(memory.lastSnowDate))", text, [.openSnowHistory, .openWeatherMemory], memory.lastSnowDate == nil, memory.quality.title)
        case .rainTotals:
            guard let memory else { return unavailable("Rain totals are unavailable until precipitation history loads.", [.openRainHistory]) }
            let text = "Rain totals for the loaded location: today \(WeatherFormatters.inches(memory.rainToday)), yesterday \(WeatherFormatters.inches(memory.rainYesterday)), this week \(WeatherFormatters.inches(memory.rainThisWeek)), this month \(WeatherFormatters.inches(memory.rainThisMonth)), and this year \(WeatherFormatters.inches(memory.rainThisYear))."
            return ("This month \(WeatherFormatters.inches(memory.rainThisMonth))", text, [.openRainHistory, .openWeatherMemory], false, memory.quality.title)
        case .snowTotals:
            guard let memory else { return unavailable("Snow totals are unavailable until precipitation history loads.", [.openSnowHistory]) }
            let text = "Snow totals for the loaded location: today \(WeatherFormatters.inches(memory.snowToday)), this week \(WeatherFormatters.inches(memory.snowThisWeek)), this month \(WeatherFormatters.inches(memory.snowThisMonth)), and this snow season \(WeatherFormatters.inches(memory.snowThisSeason))."
            return ("Season snow \(WeatherFormatters.inches(memory.snowThisSeason))", text, [.openSnowHistory, .openWeatherMemory], false, memory.quality.title)
        case .wettestDay:
            guard let record = memory?.wettestDayThisYear else { return unavailable("Wettest day is not available from loaded history yet.", [.openRainHistory]) }
            return ("Wettest day \(WeatherFormatters.day(record.date))", "\(WeatherFormatters.day(record.date)) is the wettest loaded day this year with \(WeatherFormatters.inches(record.rainInches)) of rain. Source: \(record.source).", [.openRainHistory], record.isEstimated, record.isEstimated ? "Estimated" : "Local history")
        case .snowiestDay:
            guard let record = memory?.snowiestDayThisSeason else { return unavailable("Snowiest day is not available from loaded history yet.", [.openSnowHistory]) }
            return ("Snowiest day \(WeatherFormatters.day(record.date))", "\(WeatherFormatters.day(record.date)) is the snowiest loaded day this season with \(WeatherFormatters.inches(record.snowInches)) of snow. Source: \(record.source).", [.openSnowHistory], record.isEstimated, record.isEstimated ? "Estimated" : "Local history")
        case .weatherMemory:
            guard let memory else { return unavailable("Weather memory is not loaded yet.", [.openWeatherMemory]) }
            let text = "Weather memory says rain this month is \(WeatherFormatters.inches(memory.rainThisMonth)), rain in the last 30 days is \(WeatherFormatters.inches(memory.rainLast30Days)), snow this season is \(WeatherFormatters.inches(memory.snowThisSeason)), longest dry streak is \(memory.longestDryStreak) days, and longest wet streak is \(memory.longestWetStreak) days."
            return ("Weather memory loaded", text, [.openWeatherMemory], false, memory.quality.title)
        case .feelsLikeExplanation:
            guard let feels = context.feelsLike else { return unavailable("Feels-like analysis is unavailable until current weather loads.", [.openFeelsLike]) }
            let text = "Actual temperature is \(WeatherFormatters.temperature(feels.actualTemperatureF)), but it feels like \(WeatherFormatters.temperature(feels.apparentTemperatureF)). \(feels.explanation) Main reason: \(feels.mainReason). Comfort is \(feels.comfortScore.label) with score \(feels.comfortScore.score)."
            return ("Feels \(WeatherFormatters.temperature(feels.apparentTemperatureF))", text, [.openFeelsLike, .openBestTimeToday], feels.isEstimated, "\(Int(feels.confidence * 100))%")
        case .heatIndex:
            guard let feels = context.feelsLike else { return unavailable("Heat index is unavailable until current weather loads.", [.openFeelsLike]) }
            let text = "Heat index is \(feels.heatIndex.heatIndexF.map(WeatherFormatters.temperature) ?? "not active"). Risk is \(feels.heatIndex.riskLevel.title). \(feels.heatIndex.explanation)"
            return ("Heat \(feels.heatIndex.riskLevel.title)", text, [.openFeelsLike], feels.isEstimated, "\(Int(feels.confidence * 100))%")
        case .windChill:
            guard let feels = context.feelsLike else { return unavailable("Wind chill is unavailable until current weather loads.", [.openFeelsLike]) }
            let text = "Wind chill is \(feels.windChill.windChillF.map(WeatherFormatters.temperature) ?? "not active"). Risk is \(feels.windChill.riskLevel.title). \(feels.windChill.explanation)"
            return ("Wind chill \(feels.windChill.riskLevel.title)", text, [.openFeelsLike], feels.isEstimated, "\(Int(feels.confidence * 100))%")
        case .humidityComfort:
            guard let feels = context.feelsLike else { return unavailable("Humidity comfort is unavailable until current weather loads.", [.openFeelsLike]) }
            let text = "Humidity comfort is \(feels.humidity.label). Relative humidity is \(WeatherFormatters.percent(feels.humidity.relativeHumidity)), dew point is \(WeatherFormatters.temperature(feels.humidity.dewPointF)). \(feels.humidity.explanation)"
            return ("Humidity \(feels.humidity.label)", text, [.openFeelsLike], feels.isEstimated, "\(Int(feels.confidence * 100))%")
        case .dewPoint:
            guard let feels = context.feelsLike else { return unavailable("Dew point is unavailable until current weather loads.", [.openFeelsLike]) }
            let text = "Dew point is \(WeatherFormatters.temperature(feels.humidity.dewPointF)). \(feels.humidity.explanation)"
            return ("Dew point \(WeatherFormatters.temperature(feels.humidity.dewPointF))", text, [.openFeelsLike], feels.isEstimated, "\(Int(feels.confidence * 100))%")
        case .severeAlerts:
            let alerts = snapshot?.alerts ?? []
            let text = alerts.isEmpty ? "No active NWS alerts are loaded for the selected location. That can mean no alerts, or that official alert data is unavailable for this location." : alerts.prefix(3).map { "\($0.event): \($0.headline)" }.joined(separator: " ")
            return (alerts.isEmpty ? "No active alerts loaded" : "\(alerts.count) alert\(alerts.count == 1 ? "" : "s") loaded", text, [.openAlerts, .openRadar], false, "Official when available")
        case .radarStatus:
            let count = snapshot?.radarFrames.count ?? 0
            let motion = context.radarMotion?.explanation ?? "Radar motion estimate is unavailable until enough radar frames are loaded."
            return ("\(count) radar frames", "Radar has \(count) loaded RainViewer frame\(count == 1 ? "" : "s"). \(motion)", [.openRadar], context.radarMotion?.isEstimated ?? false, context.radarMotion?.confidence)
        case .stormApproaching:
            guard let motion = context.radarMotion else { return unavailable("Storm/rain approach cannot be answered until radar motion is estimated from loaded frames.", [.openRadar]) }
            let arrival = motion.estimatedArrivalStart.map { " Estimated arrival window starts around \(WeatherFormatters.shortTime($0))." } ?? ""
            return (motion.approachingLocation ? "Precipitation may approach" : "No approach signal", "\(motion.explanation)\(arrival) This is labeled estimated because it is derived from radar frames.", [.openRadar], motion.isEstimated, motion.confidence)
        case .forecastChanges:
            if context.forecastChanges.isEmpty {
                return ("No changes yet", "Forecast change tracking has started, but there are no meaningful stored changes yet. The next refresh can compare against the current forecast.", [.openForecastConfidence], true, "Local tracking")
            }
            let text = context.forecastChanges.prefix(4).map(\.explanation).joined(separator: " ")
            return ("\(context.forecastChanges.count) changes tracked", text, [.openForecastConfidence], false, "Local tracking")
        case .forecastConfidence:
            guard let confidence = context.forecastConfidence else { return unavailable("Forecast confidence is unavailable until confidence scoring and enough provider context load.", [.openForecastConfidence]) }
            return ("\(confidence.overallLabel) confidence", "\(confidence.overallLabel) confidence, score \(confidence.overallScore). \(confidence.explanation)", [.openForecastConfidence], false, confidence.overallLabel)
        case .bestTimeToday:
            guard let best = context.planningWindows.first(where: { $0.activityType == .overall }) else { return unavailable("Best-time guidance is unavailable until hourly planning scores load.", [.openBestTimeToday]) }
            let worst = context.planningWindows.first(where: { $0.activityType == .worstWeather })
            let text = "\(best.recommendation) \(worst?.recommendation ?? "") Main weather concern: \(context.briefing?.mainConcern ?? "not loaded")."
            return ("Best \(WeatherFormatters.shortTime(best.startTime))", text, [.openBestTimeToday, .openWeatherMemory], false, best.label)
        case .dogWalkPlanner:
            guard let dog = context.dogWalk else { return unavailable("Dog walk guidance is unavailable until hourly weather and dog profile settings load.", [.openDogWalkPlanner]) }
            let text = "Best dog walk window is \(dog.bestWindow). Safe short walk: \(dog.safeShortWindow). Avoid: \(dog.avoidWindow). \(dog.pavementRisk) \(dog.stormRisk) \(dog.aqiRisk)"
            return ("Best walk \(dog.bestWindow)", text, [.openDogWalkPlanner], true, "Rule-based")
        case .drivingWeather:
            guard let driving = context.drivingRisk else { return unavailable("Driving weather is unavailable until hourly weather loads.", [.openDrivingWeather]) }
            let text = "Driving risk is \(driving.riskLabel) with score \(driving.riskScore). Main concern: \(driving.mainConcern). Best departure window: \(driving.bestDepartureWindow). \(driving.recommendation)"
            return ("Driving \(driving.riskLabel)", text, [.openDrivingWeather, .openRouteWeather], true, "Rule-based")
        case .routeWeather:
            guard let route = context.routePlan else { return unavailable("Route weather is unavailable until a route can be built from saved locations.", [.openRouteWeather]) }
            let text = "\(route.routeName) is \(route.riskLabel), score \(route.riskScore). \(route.summary) Best departure: \(route.bestDepartureWindow). The route uses \(route.checkpoints.count) estimated checkpoints; no traffic, closures, or exact road-condition provider is connected."
            return ("Route \(route.riskLabel)", text, [.openRouteWeather], true, "Estimated")
        case .tripWeather:
            guard let trip = context.tripPlan else { return unavailable("Trip weather is unavailable until daily forecast data loads.", [.openRouteWeather]) }
            let text = "\(trip.tripName): travel-day risk is \(trip.travelDayRisk), confidence \(trip.confidenceLabel). Packing: \(trip.packingSuggestions.prefix(3).joined(separator: " "))"
            return ("Trip \(trip.travelDayRisk)", text, [.openRouteWeather], false, trip.confidenceLabel)
        case .airQuality:
            let aqi = snapshot?.aqi
            let text = aqi?.value.map { "AQI is \($0), category \(aqi?.category ?? "unknown"). \(aqi?.recommendation ?? "")" } ?? "AQI is unavailable because no provider value is loaded. The app does not invent air-quality values."
            return (aqi?.value.map { "AQI \($0)" } ?? "AQI unavailable", text, [.openAirQuality], aqi == nil, aqi?.quality.title ?? "Unavailable")
        case .climateComparison:
            return (context.climateComparison.title, context.climateComparison.detail, [.openWeatherMemory], context.climateComparison.quality != .official, context.climateComparison.quality.title)
        case .weatherJournal:
            guard let entry = context.journalEntries.first else { return unavailable("Weather journal has no local entries yet.", [.openWeatherJournal]) }
            return ("Latest journal \(WeatherFormatters.day(entry.date))", "\(WeatherFormatters.day(entry.date)): \(entry.summary) Main concern: \(entry.mainConcern). Rain \(WeatherFormatters.inches(entry.rainTotal)), snow \(WeatherFormatters.inches(entry.snowTotal)).", [.openWeatherJournal], entry.isPreliminary || entry.isCached, entry.isCached ? "Cached" : "Local")
        case .weatherReplay:
            guard let replay = context.replayEvents.first else { return unavailable("Weather replay has no local event yet.", [.openWeatherReplay]) }
            return (replay.title, "\(replay.title): \(replay.summary) Confidence: \(replay.confidence).", [.openWeatherReplay], replay.confidence.lowercased().contains("estimate"), replay.confidence)
        case .settingsHelp:
            let missing = context.providerStatuses.filter { $0.state == .missingKey || $0.state == .unavailable }
            let text = missing.isEmpty ? "Weather providers are configured or cached according to the current status list." : "Provider status needs attention for: \(missing.map(\.title).joined(separator: ", ")). Open API Health/Data Sources for exact states."
            return ("Provider status", text, [.openWeatherMemory], false, "Local status")
        case .unsupportedNonWeather:
            return ("Weather-only question needed", WeatherCopilotEngine.nonWeatherMessage, [], false, "High")
        }
    }

    private static func make(id: String, questionId: String, short: String, text: String, evidence: [WeatherCopilotEvidence], actions: [WeatherCopilotRelatedAction], cached: Bool, partial: Bool, confidence: String) -> WeatherCopilotAnswer {
        WeatherCopilotAnswer(
            id: id,
            questionId: questionId,
            answerText: text,
            shortAnswer: short,
            dataUsed: unique(evidence.map { $0.sourceType.title }),
            confidenceLabel: confidence,
            sourceLabels: unique(evidence.map(\.sourceName)),
            relatedActions: actions,
            generatedAt: Date(),
            isCached: cached,
            isPartial: partial
        )
    }

    private static func unavailable(_ text: String, _ actions: [WeatherCopilotRelatedAction]) -> (short: String, text: String, actions: [WeatherCopilotRelatedAction], partial: Bool, confidence: String?) {
        ("Unavailable", text, actions, true, "Unavailable")
    }

    private static func confidenceLabel(intent: WeatherCopilotIntent, evidence: [WeatherCopilotEvidence], context: WeatherCopilotContext) -> String {
        if intent == .forecastConfidence, let confidence = context.forecastConfidence { return confidence.overallLabel }
        if evidence.contains(where: \.isCached) { return "Cached" }
        if evidence.contains(where: \.isEstimated) { return "Estimated" }
        return evidence.first?.confidence ?? "Available"
    }

    private static func unique(_ values: [String]) -> [String] {
        var seen = Set<String>()
        var result: [String] = []
        for value in values where !seen.contains(value) {
            seen.insert(value)
            result.append(value)
        }
        return result
    }
}
