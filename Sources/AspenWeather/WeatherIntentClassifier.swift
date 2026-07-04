import Foundation

struct WeatherIntentClassifier {
    static func classify(_ text: String) -> WeatherCopilotIntent {
        let query = text.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return .unsupportedNonWeather }

        let weatherWords = [
            "weather", "forecast", "rain", "snow", "storm", "radar", "alert", "temperature", "temp",
            "hot", "cold", "wind", "gust", "humid", "humidity", "dew", "muggy", "feels", "heat",
            "chill", "aqi", "air quality", "route", "drive", "dog", "walk", "outside", "outdoor",
            "climate", "wettest", "snowiest", "today", "tomorrow", "hourly", "daily", "bring"
        ]
        let explicitNonWeather = [
            "stock", "finance", "crm", "task", "todo", "spreadsheet", "security camera", "smart home",
            "lights", "thermostat", "email", "calendar", "password", "bank", "invoice", "sales"
        ]
        if explicitNonWeather.contains(where: { query.contains($0) }) && !weatherWords.contains(where: { query.contains($0) }) {
            return .unsupportedNonWeather
        }

        if query.contains("last rain") || query.contains("when did it rain") || query.contains("last measurable rain") { return .lastRain }
        if query.contains("last snow") || query.contains("when did it snow") || query.contains("last measurable snow") { return .lastSnow }
        if query.contains("rain total") || query.contains("how much rain") || query.contains("rain this") || query.contains("rain have") { return .rainTotals }
        if query.contains("snow total") || query.contains("how much snow") || query.contains("snow this") || query.contains("snow season") { return .snowTotals }
        if query.contains("wettest") { return .wettestDay }
        if query.contains("snowiest") { return .snowiestDay }
        if query.contains("feels like") || query.contains("feel like") || query.contains("feels hotter") || query.contains("feels colder") { return .feelsLikeExplanation }
        if query.contains("heat index") || query.contains("heat risk") { return .heatIndex }
        if query.contains("wind chill") { return .windChill }
        if query.contains("muggy") || query.contains("humidity") || query.contains("humid") { return .humidityComfort }
        if query.contains("dew point") { return .dewPoint }
        if query.contains("alert") || query.contains("warning") || query.contains("watch") || query.contains("advisory") { return .severeAlerts }
        if query.contains("radar") { return .radarStatus }
        if query.contains("coming toward") || query.contains("storm approaching") || query.contains("rain coming") { return .stormApproaching }
        if query.contains("changed") || query.contains("what changed") || query.contains("worsened") || query.contains("improved") { return .forecastChanges }
        if query.contains("confidence") || query.contains("confident") || query.contains("uncertain") { return .forecastConfidence }
        if query.contains("best time") || query.contains("best window") || query.contains("watch today") || query.contains("main concern") || query.contains("bring today") { return .bestTimeToday }
        if query.contains("dog") || query.contains("walk the dogs") || query.contains("dog walk") { return .dogWalkPlanner }
        if query.contains("drive") || query.contains("driving") || query.contains("commute") || query.contains("leave now") || query.contains("wait") { return .drivingWeather }
        if query.contains("route") { return .routeWeather }
        if query.contains("trip") || query.contains("travel") { return .tripWeather }
        if query.contains("aqi") || query.contains("air quality") || query.contains("smoke") { return .airQuality }
        if query.contains("climate") || query.contains("normal") || query.contains("wetter than") { return .climateComparison }
        if query.contains("journal") || query.contains("log") { return .weatherJournal }
        if query.contains("replay") { return .weatherReplay }
        if query.contains("hour") { return .hourlyForecast }
        if query.contains("daily") || query.contains("week") || query.contains("tomorrow") { return .dailyForecast }
        if query.contains("setting") || query.contains("api") || query.contains("provider") { return .settingsHelp }
        if query.contains("memory") || query.contains("history") { return .weatherMemory }
        if weatherWords.contains(where: { query.contains($0) }) { return .currentWeather }
        return .unsupportedNonWeather
    }
}
