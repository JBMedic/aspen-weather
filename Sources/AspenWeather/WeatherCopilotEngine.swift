import Foundation

struct WeatherCopilotContext {
    var snapshot: WeatherSnapshot?
    var selectedLocation: WeatherLocation?
    var memory: WeatherMemorySummary?
    var feelsLike: FeelsLikeBreakdown?
    var briefing: WeatherBriefing?
    var forecastConfidence: ForecastConfidence?
    var forecastChanges: [ForecastChange]
    var planningWindows: [PlanningWindow]
    var radarMotion: RadarMotionEstimate?
    var providerStatuses: [ProviderStatus]
    var climateComparison: ClimateComparison
    var routePlan: RouteWeatherPlan?
    var drivingRisk: DrivingWeatherRisk?
    var dogWalk: DogWalkRecommendation?
    var tripPlan: TripWeatherPlan?
    var readiness: [WeatherReadinessChecklist]
    var replayEvents: [WeatherReplayEvent]
    var journalEntries: [WeatherJournalEntry]
}

struct WeatherCopilotResult: Equatable {
    var question: WeatherCopilotQuestion
    var answer: WeatherCopilotAnswer
    var evidence: [WeatherCopilotEvidence]
}

struct WeatherCopilotHistoryItem: Identifiable, Codable, Equatable {
    var id: String
    var question: WeatherCopilotQuestion
    var answer: WeatherCopilotAnswer
    var evidence: [WeatherCopilotEvidence]
}

struct WeatherCopilotEngine {
    static let nonWeatherMessage = "This app is weather-only. I can help with forecasts, radar, alerts, rain/snow history, feels-like comfort, AQI, route weather, and outdoor planning."

    static func answer(question text: String, context: WeatherCopilotContext) -> WeatherCopilotResult {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let intent = WeatherIntentClassifier.classify(trimmed)
        let questionId = "weather-copilot-question-\(UUID().uuidString)"
        let answerId = "weather-copilot-answer-\(UUID().uuidString)"
        let initialStatus: WeatherCopilotQuestionStatus = intent == .unsupportedNonWeather ? .rejected : .pending
        var question = WeatherCopilotQuestion(
            id: questionId,
            text: trimmed,
            locationId: (context.selectedLocation ?? context.snapshot?.location)?.id,
            createdAt: Date(),
            detectedIntent: intent,
            status: initialStatus
        )
        let evidence = WeatherEvidenceBuilder.evidence(for: intent, answerId: answerId, context: context)
        let answer = WeatherAnswerBuilder.answer(
            id: answerId,
            question: question,
            evidence: evidence,
            context: context
        )
        question.status = intent == .unsupportedNonWeather ? .rejected : answer.isPartial ? .partial : .answered
        return WeatherCopilotResult(question: question, answer: answer, evidence: evidence)
    }

    static func defaultSuggestions() -> [WeatherCopilotSuggestion] {
        [
            WeatherCopilotSuggestion(id: "last-rain", title: "Last rain", prompt: "When did it last rain?", intent: .lastRain, pageDestination: .weatherMemory, priority: 100),
            WeatherCopilotSuggestion(id: "feels-like", title: "Feels like", prompt: "Why does it feel like this?", intent: .feelsLikeExplanation, pageDestination: .feelsLike, priority: 95),
            WeatherCopilotSuggestion(id: "dog-walk", title: "Dog walk", prompt: "Best time to walk dogs?", intent: .dogWalkPlanner, pageDestination: .dogWalkPlanner, priority: 90),
            WeatherCopilotSuggestion(id: "rain-coming", title: "Rain coming?", prompt: "Is rain coming toward me?", intent: .stormApproaching, pageDestination: .radar, priority: 85),
            WeatherCopilotSuggestion(id: "changed", title: "Changed today", prompt: "What changed today?", intent: .forecastChanges, pageDestination: .briefing, priority: 80),
            WeatherCopilotSuggestion(id: "route-risk", title: "Route risk", prompt: "Show route risk.", intent: .routeWeather, pageDestination: .routeWeather, priority: 75),
            WeatherCopilotSuggestion(id: "alerts", title: "Alerts", prompt: "Any alerts near me?", intent: .severeAlerts, pageDestination: .alerts, priority: 70),
            WeatherCopilotSuggestion(id: "rain-month", title: "Rain month", prompt: "How much rain this month?", intent: .rainTotals, pageDestination: .weatherMemory, priority: 65)
        ].sorted { $0.priority > $1.priority }
    }
}
