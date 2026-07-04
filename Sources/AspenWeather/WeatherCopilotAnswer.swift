import Foundation

enum WeatherCopilotRelatedAction: String, Codable, CaseIterable, Identifiable {
    case openRadar
    case openRainHistory
    case openSnowHistory
    case openFeelsLike
    case openAlerts
    case openRouteWeather
    case openWeatherMemory
    case openForecastConfidence
    case openDogWalkPlanner
    case openDrivingWeather
    case openBestTimeToday
    case openAirQuality
    case openWeatherJournal
    case openWeatherReplay

    var id: String { rawValue }

    var title: String {
        switch self {
        case .openRadar: "Open Radar"
        case .openRainHistory: "Open Rain History"
        case .openSnowHistory: "Open Snow History"
        case .openFeelsLike: "Open Feels Like"
        case .openAlerts: "Open Alerts"
        case .openRouteWeather: "Open Route Weather"
        case .openWeatherMemory: "Open Weather Memory"
        case .openForecastConfidence: "Open Forecast Confidence"
        case .openDogWalkPlanner: "Open Dog Walk Planner"
        case .openDrivingWeather: "Open Driving Weather"
        case .openBestTimeToday: "Open Best Time Today"
        case .openAirQuality: "Open Air Quality"
        case .openWeatherJournal: "Open Weather Journal"
        case .openWeatherReplay: "Open Weather Replay"
        }
    }

    var destination: WeatherDeepLinkDestination {
        switch self {
        case .openRadar: .radar
        case .openRainHistory: .weatherMemory
        case .openSnowHistory: .weatherMemory
        case .openFeelsLike: .feelsLike
        case .openAlerts: .alerts
        case .openRouteWeather: .routeWeather
        case .openWeatherMemory: .weatherMemory
        case .openForecastConfidence: .forecastConfidence
        case .openDogWalkPlanner: .dogWalkPlanner
        case .openDrivingWeather: .drivingWeather
        case .openBestTimeToday: .bestTime
        case .openAirQuality: .airQuality
        case .openWeatherJournal: .journal
        case .openWeatherReplay: .replay
        }
    }
}

struct WeatherCopilotAnswer: Identifiable, Codable, Equatable {
    var id: String
    var questionId: String
    var answerText: String
    var shortAnswer: String
    var dataUsed: [String]
    var confidenceLabel: String
    var sourceLabels: [String]
    var relatedActions: [WeatherCopilotRelatedAction]
    var generatedAt: Date
    var isCached: Bool
    var isPartial: Bool
}
