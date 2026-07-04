import Foundation

@MainActor
final class WeatherCopilotQuestionViewModel: ObservableObject {
    @Published var text = ""
    @Published var detectedIntent: WeatherCopilotIntent = .currentWeather
    @Published var status: WeatherCopilotQuestionStatus = .pending

    func updateIntent() {
        detectedIntent = WeatherIntentClassifier.classify(text)
        status = detectedIntent == .unsupportedNonWeather ? .rejected : .pending
    }
}
