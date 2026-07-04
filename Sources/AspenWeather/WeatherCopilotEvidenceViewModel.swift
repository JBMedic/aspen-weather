import Foundation

@MainActor
final class WeatherCopilotEvidenceViewModel: ObservableObject {
    @Published var evidence: [WeatherCopilotEvidence] = []

    var sourceSummary: String {
        guard !evidence.isEmpty else { return "No evidence attached yet." }
        return evidence.map(\.sourceType.title).joined(separator: ", ")
    }
}
