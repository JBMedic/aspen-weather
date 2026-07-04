import SwiftUI

struct WeatherCopilotPage: View {
    @EnvironmentObject private var store: WeatherStore

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 12) {
                Image(systemName: "text.bubble.fill")
                    .font(.title2)
                    .foregroundStyle(.blue)
                    .frame(width: 38, height: 38)
                    .background(.blue.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
                VStack(alignment: .leading, spacing: 3) {
                    Text("Weather Copilot")
                        .font(.largeTitle.weight(.bold))
                    Text(store.primaryLocationName)
                        .foregroundStyle(.secondary)
                }
            }

            WeatherQuestionInput(text: $store.weatherCopilotQuestionText) {
                store.askWeatherCopilot()
            }
            WeatherSuggestedQuestionChips(suggestions: store.weatherCopilotSuggestions) { suggestion in
                store.askWeatherCopilot(suggestion)
            }

            if let message = store.weatherCopilotErrorMessage {
                WeatherCopilotErrorState(message: message)
            }

            if let answer = store.weatherCopilotCurrentAnswer {
                WeatherAnswerCard(question: store.weatherCopilotCurrentQuestion, answer: answer)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 330), spacing: 14)], spacing: 14) {
                    WeatherEvidencePanel(evidence: store.weatherCopilotEvidence)
                    WeatherRelatedActionsView(actions: answer.relatedActions) { action in
                        store.openCopilotAction(action)
                    }
                }
            } else {
                WeatherCopilotEmptyState()
            }

            WeatherCopilotHistoryView(items: store.weatherCopilotHistory, onSelect: { item in
                store.restoreWeatherCopilotHistory(item)
            }, onClear: {
                store.clearWeatherCopilotHistory()
            })
        }
    }
}

struct WeatherQuestionInput: View {
    @Binding var text: String
    var onSubmit: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
            TextField("Ask about forecasts, radar, alerts, rain/snow history, AQI, route weather, or outdoor planning", text: $text)
                .textFieldStyle(.plain)
                .onSubmit(onSubmit)
            Button {
                onSubmit()
            } label: {
                Label("Ask", systemImage: "arrow.up.circle.fill")
            }
            .buttonStyle(.borderedProminent)
            .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
        .padding(12)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Color.blue.opacity(0.18)))
    }
}

struct WeatherSuggestedQuestionChips: View {
    let suggestions: [WeatherCopilotSuggestion]
    var onSelect: (WeatherCopilotSuggestion) -> Void

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(suggestions) { suggestion in
                    Button {
                        onSelect(suggestion)
                    } label: {
                        Text(suggestion.title)
                            .lineLimit(1)
                    }
                    .buttonStyle(.bordered)
                    .help(suggestion.prompt)
                }
            }
            .padding(.vertical, 2)
        }
    }
}

struct WeatherAnswerCard: View {
    let question: WeatherCopilotQuestion?
    let answer: WeatherCopilotAnswer

    var body: some View {
        CopilotPanel(tint: answer.isPartial ? .orange : .blue) {
            VStack(alignment: .leading, spacing: 12) {
                if let question {
                    HStack {
                        Label(question.detectedIntent.title, systemImage: question.status == .rejected ? "hand.raised.fill" : "checkmark.seal.fill")
                            .foregroundStyle(answer.isPartial ? .orange : .blue)
                        Spacer()
                        CopilotBadge(text: answer.confidenceLabel, tint: answer.isPartial ? .orange : .blue)
                    }
                    Text(question.text)
                        .font(.headline)
                }
                Text(answer.shortAnswer)
                    .font(.title2.weight(.bold))
                Text(answer.answerText)
                    .font(.body)
                    .foregroundStyle(.primary)
                HStack(spacing: 8) {
                    if answer.isCached {
                        CopilotBadge(text: "Cached", tint: .blue)
                    }
                    if answer.isPartial {
                        CopilotBadge(text: "Partial", tint: .orange)
                    }
                    Text("Generated \(WeatherFormatters.age(answer.generatedAt))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }
}

struct WeatherEvidencePanel: View {
    let evidence: [WeatherCopilotEvidence]

    var body: some View {
        CopilotPanel(title: "Evidence", symbol: "list.bullet.clipboard.fill", tint: .green) {
            if evidence.isEmpty {
                Text("No evidence attached.")
                    .foregroundStyle(.secondary)
            } else {
                VStack(spacing: 8) {
                    ForEach(evidence) { item in
                        VStack(alignment: .leading, spacing: 5) {
                            HStack {
                                Text(item.sourceType.title)
                                    .font(.headline)
                                Spacer()
                                CopilotBadge(text: item.confidence, tint: item.isEstimated ? .orange : .green)
                            }
                            Text(item.valueSummary)
                                .foregroundStyle(.secondary)
                            HStack {
                                Text(item.sourceName)
                                Text(WeatherFormatters.age(item.timestamp))
                                if item.isEstimated { Text("Estimated") }
                                if item.isCached { Text("Cached") }
                            }
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        }
                        .padding(10)
                        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
                    }
                }
            }
        }
    }
}

struct WeatherRelatedActionsView: View {
    let actions: [WeatherCopilotRelatedAction]
    var onOpen: (WeatherCopilotRelatedAction) -> Void

    var body: some View {
        CopilotPanel(title: "Related Actions", symbol: "arrowshape.turn.up.right.fill", tint: .purple) {
            if actions.isEmpty {
                Text("No related weather page for this answer.")
                    .foregroundStyle(.secondary)
            } else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 8)], spacing: 8) {
                    ForEach(actions) { action in
                        Button(action.title) {
                            onOpen(action)
                        }
                        .buttonStyle(.bordered)
                    }
                }
            }
        }
    }
}

struct WeatherCopilotHistoryView: View {
    let items: [WeatherCopilotHistoryItem]
    var onSelect: (WeatherCopilotHistoryItem) -> Void
    var onClear: () -> Void

    var body: some View {
        CopilotPanel(title: "Recent Weather Questions", symbol: "clock.arrow.circlepath", tint: .indigo) {
            if items.isEmpty {
                Text("No local Copilot history yet.")
                    .foregroundStyle(.secondary)
            } else {
                HStack {
                    Text("\(items.count) saved locally")
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("Clear") { onClear() }
                }
                LazyVStack(spacing: 8) {
                    ForEach(items.prefix(8)) { item in
                        Button {
                            onSelect(item)
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(item.question.text)
                                        .font(.headline)
                                        .lineLimit(1)
                                    Text(item.answer.shortAnswer)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                }
                                Spacer()
                                Text(WeatherFormatters.age(item.question.createdAt))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            .padding(10)
                            .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }
}

struct WeatherCopilotEmptyState: View {
    var body: some View {
        CopilotPanel(tint: .blue) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Ask a weather question")
                    .font(.title2.weight(.bold))
                Text("Try rain history, snow totals, feels-like comfort, radar, alerts, route weather, dog walks, driving weather, AQI, or forecast confidence.")
                    .foregroundStyle(.secondary)
            }
        }
    }
}

struct WeatherCopilotErrorState: View {
    let message: String

    var body: some View {
        CopilotPanel(tint: .orange) {
            Label(message, systemImage: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
        }
    }
}

struct WeatherCopilotTodayCard: View {
    @EnvironmentObject private var store: WeatherStore
    @State private var todayQuestion = ""

    var body: some View {
        CopilotPanel(title: "Weather Copilot", symbol: "text.bubble.fill", tint: .blue) {
            WeatherQuestionInput(text: $todayQuestion) {
                store.weatherCopilotQuestionText = todayQuestion
                store.selectedSection = .weatherCopilot
                store.askWeatherCopilot()
                todayQuestion = ""
            }
            WeatherSuggestedQuestionChips(suggestions: Array(store.weatherCopilotSuggestions.prefix(3))) { suggestion in
                store.askWeatherCopilot(suggestion)
            }
            if let insight = featuredInsight {
                Divider()
                Text(insight)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var featuredInsight: String? {
        if let briefing = store.weatherBriefing {
            return briefing.mainConcern == "None" ? briefing.summary : "Main concern: \(briefing.mainConcern)."
        }
        if let memory = store.weatherMemorySummary {
            return "Rain this month: \(WeatherFormatters.inches(memory.rainThisMonth)). Last rain: \(WeatherFormatters.day(memory.lastRainDate))."
        }
        return store.cacheStatusText
    }
}

private struct CopilotPanel<Content: View>: View {
    var title: String?
    var symbol: String?
    var tint: Color
    let content: Content

    init(title: String? = nil, symbol: String? = nil, tint: Color = .blue, @ViewBuilder content: () -> Content) {
        self.title = title
        self.symbol = symbol
        self.tint = tint
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let title {
                HStack {
                    if let symbol {
                        Image(systemName: symbol)
                            .foregroundStyle(tint)
                    }
                    Text(title)
                        .font(.headline)
                    Spacer()
                }
            }
            content
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(tint.opacity(0.16)))
    }
}

private struct CopilotBadge: View {
    let text: String
    let tint: Color

    var body: some View {
        Text(text)
            .font(.caption.weight(.semibold))
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(tint.opacity(0.14), in: Capsule())
            .foregroundStyle(tint)
    }
}
