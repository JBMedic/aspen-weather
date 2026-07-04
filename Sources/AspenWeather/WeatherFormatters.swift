import Foundation

enum WeatherFormatters {
    private static let shortTimeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        formatter.dateStyle = .none
        return formatter
    }()

    private static let dayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "EEE, MMM d"
        return formatter
    }()

    private static let monthFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMMM yyyy"
        return formatter
    }()

    private static let fullDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        return formatter
    }()

    static func temperature(_ value: Double?) -> String {
        guard let value else { return "Unavailable" }
        return "\(Int(round(value)))F"
    }

    static func inches(_ value: Double?) -> String {
        guard let value else { return "Unavailable" }
        if value < 0.005 { return "0.00 in" }
        return String(format: "%.2f in", value)
    }

    static func percent(_ value: Double?) -> String {
        guard let value else { return "Unavailable" }
        return "\(Int(round(value)))%"
    }

    static func wind(_ value: Double?) -> String {
        guard let value else { return "Unavailable" }
        return "\(Int(round(value))) mph"
    }

    static func pressure(_ value: Double?) -> String {
        guard let value else { return "Unavailable" }
        return String(format: "%.2f inHg", value)
    }

    static func miles(_ value: Double?) -> String {
        guard let value else { return "Unavailable" }
        return String(format: "%.1f mi", value)
    }

    static func shortTime(_ date: Date?) -> String {
        guard let date else { return "Unavailable" }
        return shortTimeFormatter.string(from: date)
    }

    static func day(_ date: Date?) -> String {
        guard let date else { return "Unavailable" }
        return dayFormatter.string(from: date)
    }

    static func month(_ date: Date) -> String {
        monthFormatter.string(from: date)
    }

    static func fullDate(_ date: Date?) -> String {
        guard let date else { return "Unavailable" }
        return fullDateFormatter.string(from: date)
    }

    static func age(_ date: Date?) -> String {
        guard let date else { return "Never" }
        let seconds = max(0, Int(Date().timeIntervalSince(date)))
        if seconds < 60 { return "Just now" }
        let minutes = seconds / 60
        if minutes < 60 { return "\(minutes)m ago" }
        let hours = minutes / 60
        if hours < 48 { return "\(hours)h ago" }
        return fullDateFormatter.string(from: date)
    }

    static func compass(_ degrees: Double?) -> String {
        guard let degrees else { return "Unavailable" }
        let directions = ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]
        let index = Int((degrees + 22.5) / 45.0) & 7
        return directions[index]
    }

    static func weatherCode(_ code: Int?) -> String {
        guard let code else { return "Unknown" }
        switch code {
        case 0: return "Clear"
        case 1, 2: return "Mostly clear"
        case 3: return "Overcast"
        case 45, 48: return "Fog"
        case 51, 53, 55: return "Drizzle"
        case 56, 57: return "Freezing drizzle"
        case 61, 63, 65: return "Rain"
        case 66, 67: return "Freezing rain"
        case 71, 73, 75, 77: return "Snow"
        case 80, 81, 82: return "Rain showers"
        case 85, 86: return "Snow showers"
        case 95, 96, 99: return "Thunderstorm"
        default: return "Code \(code)"
        }
    }
}
