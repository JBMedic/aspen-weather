import Foundation

@MainActor
final class WeatherCopilotSuggestionsViewModel: ObservableObject {
    @Published var suggestions: [WeatherCopilotSuggestion] = WeatherCopilotEngine.defaultSuggestions()

    func suggestions(for intent: WeatherCopilotIntent? = nil) -> [WeatherCopilotSuggestion] {
        guard let intent else { return suggestions }
        return suggestions.filter { $0.intent == intent || $0.priority >= 80 }
    }
}
