import Foundation

enum WeatherCopilotIntent: String, Codable, CaseIterable, Identifiable {
    case currentWeather
    case hourlyForecast
    case dailyForecast
    case feelsLikeExplanation
    case heatIndex
    case windChill
    case humidityComfort
    case dewPoint
    case lastRain
    case lastSnow
    case rainTotals
    case snowTotals
    case wettestDay
    case snowiestDay
    case weatherMemory
    case severeAlerts
    case radarStatus
    case stormApproaching
    case forecastChanges
    case forecastConfidence
    case bestTimeToday
    case dogWalkPlanner
    case drivingWeather
    case routeWeather
    case tripWeather
    case airQuality
    case climateComparison
    case weatherJournal
    case weatherReplay
    case settingsHelp
    case unsupportedNonWeather

    var id: String { rawValue }

    var title: String {
        switch self {
        case .currentWeather: "Current Weather"
        case .hourlyForecast: "Hourly Forecast"
        case .dailyForecast: "Daily Forecast"
        case .feelsLikeExplanation: "Feels Like"
        case .heatIndex: "Heat Index"
        case .windChill: "Wind Chill"
        case .humidityComfort: "Humidity Comfort"
        case .dewPoint: "Dew Point"
        case .lastRain: "Last Rain"
        case .lastSnow: "Last Snow"
        case .rainTotals: "Rain Totals"
        case .snowTotals: "Snow Totals"
        case .wettestDay: "Wettest Day"
        case .snowiestDay: "Snowiest Day"
        case .weatherMemory: "Weather Memory"
        case .severeAlerts: "Severe Alerts"
        case .radarStatus: "Radar Status"
        case .stormApproaching: "Storm Approaching"
        case .forecastChanges: "Forecast Changes"
        case .forecastConfidence: "Forecast Confidence"
        case .bestTimeToday: "Best Time Today"
        case .dogWalkPlanner: "Dog Walk Planner"
        case .drivingWeather: "Driving Weather"
        case .routeWeather: "Route Weather"
        case .tripWeather: "Trip Weather"
        case .airQuality: "Air Quality"
        case .climateComparison: "Climate Comparison"
        case .weatherJournal: "Weather Journal"
        case .weatherReplay: "Weather Replay"
        case .settingsHelp: "Weather Settings"
        case .unsupportedNonWeather: "Unsupported"
        }
    }
}

enum WeatherCopilotQuestionStatus: String, Codable, CaseIterable {
    case pending
    case answered
    case rejected
    case needsWeatherData
    case partial
    case failed

    var title: String { rawValue.capitalized }
}

struct WeatherCopilotQuestion: Identifiable, Codable, Equatable {
    var id: String
    var text: String
    var locationId: String?
    var createdAt: Date
    var detectedIntent: WeatherCopilotIntent
    var status: WeatherCopilotQuestionStatus
}
