import Foundation

struct WeatherCopilotSuggestion: Identifiable, Codable, Equatable {
    var id: String
    var title: String
    var prompt: String
    var intent: WeatherCopilotIntent
    var pageDestination: WeatherDeepLinkDestination?
    var priority: Int
}
