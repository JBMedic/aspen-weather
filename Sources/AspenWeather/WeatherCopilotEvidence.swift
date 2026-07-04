import Foundation

enum WeatherCopilotEvidenceSourceType: String, Codable, CaseIterable, Identifiable {
    case currentWeather
    case hourlyForecast
    case dailyForecast
    case weatherMemory
    case rainHistory
    case snowHistory
    case radar
    case alerts
    case airQuality
    case routeWeather
    case forecastSnapshots
    case climateNormals
    case feelsLike
    case planner
    case journal
    case replay
    case guardrail

    var id: String { rawValue }

    var title: String {
        switch self {
        case .currentWeather: "Current Weather"
        case .hourlyForecast: "Hourly Forecast"
        case .dailyForecast: "Daily Forecast"
        case .weatherMemory: "Weather Memory"
        case .rainHistory: "Rain History"
        case .snowHistory: "Snow History"
        case .radar: "Radar"
        case .alerts: "Alerts"
        case .airQuality: "Air Quality"
        case .routeWeather: "Route Weather"
        case .forecastSnapshots: "Forecast Snapshots"
        case .climateNormals: "Climate Normals"
        case .feelsLike: "Feels Like"
        case .planner: "Planner"
        case .journal: "Weather Journal"
        case .replay: "Weather Replay"
        case .guardrail: "Weather-Only Guardrail"
        }
    }
}

struct WeatherCopilotEvidence: Identifiable, Codable, Equatable {
    var id: String
    var answerId: String
    var sourceType: WeatherCopilotEvidenceSourceType
    var sourceName: String
    var timestamp: Date?
    var valueSummary: String
    var confidence: String
    var isEstimated: Bool
    var isCached: Bool
}
