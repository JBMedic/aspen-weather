import Foundation

@MainActor
final class WeatherCopilotViewModel: ObservableObject {
    @Published var questionText = ""
    @Published var currentQuestion: WeatherCopilotQuestion?
    @Published var currentAnswer: WeatherCopilotAnswer?
    @Published var evidence: [WeatherCopilotEvidence] = []
    @Published var history: [WeatherCopilotHistoryItem] = []

    func ask(_ text: String, context: WeatherCopilotContext) {
        let result = WeatherCopilotEngine.answer(question: text, context: context)
        currentQuestion = result.question
        currentAnswer = result.answer
        evidence = result.evidence
        let item = WeatherCopilotHistoryItem(id: result.answer.id, question: result.question, answer: result.answer, evidence: result.evidence)
        history = [item] + history
    }
}
