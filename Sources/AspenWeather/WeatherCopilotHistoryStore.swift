import Foundation

struct WeatherCopilotHistoryStore {
    static var folderURL: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first ?? FileManager.default.temporaryDirectory
        return base.appendingPathComponent("AspenWeather", isDirectory: true).appendingPathComponent("WeatherCopilot", isDirectory: true)
    }

    static var historyURL: URL {
        folderURL.appendingPathComponent("history.json")
    }

    static func load() -> [WeatherCopilotHistoryItem] {
        guard let data = try? Data(contentsOf: historyURL),
              let items = try? JSONDecoder.withWeatherDates.decode([WeatherCopilotHistoryItem].self, from: data)
        else { return [] }
        return items.sorted { $0.question.createdAt > $1.question.createdAt }
    }

    static func save(_ items: [WeatherCopilotHistoryItem]) {
        do {
            try FileManager.default.createDirectory(at: folderURL, withIntermediateDirectories: true)
            let data = try JSONEncoder.withWeatherDates.encode(Array(items.prefix(80)))
            try data.write(to: historyURL, options: [.atomic])
        } catch {
        }
    }

    static func clear() {
        try? FileManager.default.removeItem(at: historyURL)
    }
}
