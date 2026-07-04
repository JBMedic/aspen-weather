import Foundation
import SwiftUI

enum WeatherSection: String, CaseIterable, Identifiable, Hashable {
    case today
    case weatherCopilot
    case weatherBriefing
    case forecastIntelligence
    case smartNotifications
    case forecastConfidence
    case bestTimeToday
    case weatherTimeline
    case feelsLike
    case hourly
    case daily
    case radar
    case stormMap
    case alertMap
    case savedLocationRiskMap
    case radarTimeline
    case weatherReplay
    case mapLayers
    case radarSettings
    case routeWeather
    case tripWeather
    case outdoorPlanner
    case dogWalkPlanner
    case drivingWeather
    case exerciseWeather
    case errandPlanner
    case savedRoutes
    case weatherReadiness
    case severeAlerts
    case stormTracker
    case airQuality
    case weatherMemory
    case weatherJournal
    case rainHistory
    case snowHistory
    case precipitationCalendar
    case climateComparison
    case savedLocations
    case settings
    case dataSources

    var id: String { rawValue }

    var title: String {
        switch self {
        case .today: "Today"
        case .weatherCopilot: "Weather Copilot"
        case .weatherBriefing: "Weather Briefing"
        case .forecastIntelligence: "Forecast Intelligence"
        case .smartNotifications: "Smart Notifications"
        case .forecastConfidence: "Forecast Confidence"
        case .bestTimeToday: "Best Time Today"
        case .weatherTimeline: "Weather Timeline"
        case .feelsLike: "Feels Like"
        case .hourly: "Hourly"
        case .daily: "Daily Forecast"
        case .radar: "Radar"
        case .stormMap: "Storm Map"
        case .alertMap: "Alert Map"
        case .savedLocationRiskMap: "Location Risk Map"
        case .radarTimeline: "Radar Timeline"
        case .weatherReplay: "Weather Replay"
        case .mapLayers: "Map Layers"
        case .radarSettings: "Radar Settings"
        case .routeWeather: "Route Weather"
        case .tripWeather: "Trip Weather"
        case .outdoorPlanner: "Outdoor Planner"
        case .dogWalkPlanner: "Dog Walk Planner"
        case .drivingWeather: "Driving Weather"
        case .exerciseWeather: "Exercise Weather"
        case .errandPlanner: "Errand Planner"
        case .savedRoutes: "Saved Routes"
        case .weatherReadiness: "Weather Readiness"
        case .severeAlerts: "Severe Alerts"
        case .stormTracker: "Storm Tracker"
        case .airQuality: "Air Quality"
        case .weatherMemory: "Weather Memory"
        case .weatherJournal: "Weather Journal"
        case .rainHistory: "Rain History"
        case .snowHistory: "Snow History"
        case .precipitationCalendar: "Precipitation Calendar"
        case .climateComparison: "Climate Comparison"
        case .savedLocations: "Saved Locations"
        case .settings: "Settings"
        case .dataSources: "Data Sources"
        }
    }

    var symbol: String {
        switch self {
        case .today: "sun.max.fill"
        case .weatherCopilot: "text.bubble.fill"
        case .weatherBriefing: "doc.text.image.fill"
        case .forecastIntelligence: "brain.head.profile"
        case .smartNotifications: "bell.badge.fill"
        case .forecastConfidence: "gauge.with.dots.needle.67percent"
        case .bestTimeToday: "figure.walk.motion"
        case .weatherTimeline: "point.3.connected.trianglepath.dotted"
        case .feelsLike: "thermometer.sun.fill"
        case .hourly: "clock.fill"
        case .daily: "calendar"
        case .radar: "map.fill"
        case .stormMap: "cloud.bolt.rain.fill"
        case .alertMap: "exclamationmark.octagon.fill"
        case .savedLocationRiskMap: "mappin.and.ellipse.circle.fill"
        case .radarTimeline: "film.stack.fill"
        case .weatherReplay: "play.rectangle.fill"
        case .mapLayers: "square.3.layers.3d.down.right"
        case .radarSettings: "slider.horizontal.3"
        case .routeWeather: "point.topleft.down.curvedto.point.bottomright.up"
        case .tripWeather: "suitcase.rolling.fill"
        case .outdoorPlanner: "figure.walk.motion"
        case .dogWalkPlanner: "pawprint.fill"
        case .drivingWeather: "car.fill"
        case .exerciseWeather: "figure.run"
        case .errandPlanner: "bag.fill"
        case .savedRoutes: "bookmark.fill"
        case .weatherReadiness: "checklist.checked"
        case .severeAlerts: "exclamationmark.triangle.fill"
        case .stormTracker: "cloud.bolt.rain.fill"
        case .airQuality: "aqi.medium"
        case .weatherMemory: "clock.arrow.circlepath"
        case .weatherJournal: "book.pages.fill"
        case .rainHistory: "drop.fill"
        case .snowHistory: "snowflake"
        case .precipitationCalendar: "calendar.badge.clock"
        case .climateComparison: "chart.line.uptrend.xyaxis"
        case .savedLocations: "mappin.and.ellipse"
        case .settings: "gearshape.fill"
        case .dataSources: "antenna.radiowaves.left.and.right"
        }
    }
}

enum WeatherDataQuality: String, Codable {
    case official
    case estimated
    case preliminary
    case cached
    case mixed
    case unavailable

    var title: String { rawValue.capitalized }
}

enum WeatherProviderKind: String, CaseIterable, Identifiable, Codable {
    case weatherKit = "WeatherKit"
    case nws = "NWS"
    case openMeteo = "Open-Meteo"
    case noaaClimate = "NOAA Climate"
    case airNow = "AirNow"
    case radarTile = "Radar Tiles"
    case meteostat = "Meteostat"

    var id: String { rawValue }
}

enum ProviderState: String, Codable {
    case live
    case configured
    case missingKey
    case unavailable
    case cached
    case error

    var tint: Color {
        switch self {
        case .live, .configured: .green
        case .cached: .blue
        case .missingKey, .unavailable: .orange
        case .error: .red
        }
    }
}

struct ProviderStatus: Identifiable, Codable, Equatable {
    let id: String
    var kind: WeatherProviderKind
    var state: ProviderState
    var title: String
    var detail: String
    var lastSuccess: Date?
    var lastFailure: Date?
    var cacheAgeSeconds: TimeInterval?
}

struct WeatherLocation: Identifiable, Codable, Hashable {
    var id: String
    var name: String
    var region: String
    var country: String
    var latitude: Double
    var longitude: Double
    var isHome: Bool

    var displayName: String {
        [name, region].filter { !$0.isEmpty }.joined(separator: ", ")
    }
}

struct CurrentWeather: Codable, Equatable {
    var time: Date
    var temperatureF: Double
    var apparentTemperatureF: Double?
    var humidity: Double?
    var dewPointF: Double?
    var windSpeedMph: Double?
    var windGustMph: Double?
    var windDirection: Double?
    var pressureInHg: Double?
    var visibilityMiles: Double?
    var uvIndex: Double?
    var cloudCover: Double?
    var precipitationInches: Double?
    var weatherCode: Int?
    var quality: WeatherDataQuality
    var source: String
}

struct HourlyForecast: Identifiable, Codable, Equatable {
    var id: String
    var time: Date
    var temperatureF: Double
    var apparentTemperatureF: Double?
    var precipitationProbability: Double?
    var precipitationInches: Double?
    var humidity: Double?
    var dewPointF: Double?
    var windSpeedMph: Double?
    var windGustMph: Double?
    var uvIndex: Double?
    var weatherCode: Int?
}

struct DailyForecast: Identifiable, Codable, Equatable {
    var id: String
    var date: Date
    var highF: Double
    var lowF: Double
    var precipitationInches: Double
    var rainInches: Double
    var snowInches: Double
    var precipitationProbability: Double?
    var weatherCode: Int?
    var sunrise: Date?
    var sunset: Date?
}

struct WeatherAlert: Identifiable, Codable, Equatable {
    var id: String
    var event: String
    var headline: String
    var severity: String
    var urgency: String
    var area: String
    var instruction: String?
    var description: String
    var startsAt: Date?
    var endsAt: Date?
    var source: String

    var isSevere: Bool {
        let text = "\(event) \(severity)".lowercased()
        return text.contains("warning") || text.contains("severe") || text.contains("extreme") || text.contains("tornado") || text.contains("flash flood")
    }
}

struct AQIReading: Codable, Equatable {
    var value: Int?
    var category: String
    var pm25: Double?
    var pm10: Double?
    var ozone: Double?
    var recommendation: String
    var source: String
    var quality: WeatherDataQuality
}

enum RadarFrameType: String, Codable, CaseIterable {
    case past
    case current
    case nowcast
}

struct RadarFrame: Identifiable, Codable, Equatable {
    var id: String
    var provider: String
    var timestamp: Date
    var frameType: RadarFrameType
    var tileURLTemplate: String
    var attribution: String
    var isNowcast: Bool
    var isCached: Bool
    var createdAt: Date

    var time: Date { timestamp }
    var tileTemplate: String { tileURLTemplate }
    var source: String { provider }

    init(
        id: String,
        provider: String,
        timestamp: Date,
        frameType: RadarFrameType,
        tileURLTemplate: String,
        attribution: String,
        isNowcast: Bool,
        isCached: Bool,
        createdAt: Date
    ) {
        self.id = id
        self.provider = provider
        self.timestamp = timestamp
        self.frameType = frameType
        self.tileURLTemplate = tileURLTemplate
        self.attribution = attribution
        self.isNowcast = isNowcast
        self.isCached = isCached
        self.createdAt = createdAt
    }

    init(id: String, time: Date, tileTemplate: String, source: String) {
        self.init(
            id: id,
            provider: source,
            timestamp: time,
            frameType: .past,
            tileURLTemplate: tileTemplate,
            attribution: source,
            isNowcast: false,
            isCached: false,
            createdAt: Date()
        )
    }

    enum CodingKeys: String, CodingKey {
        case id
        case provider
        case timestamp
        case frameType
        case tileURLTemplate
        case attribution
        case isNowcast
        case isCached
        case createdAt
        case time
        case tileTemplate
        case source
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        provider = try container.decodeIfPresent(String.self, forKey: .provider) ?? (try container.decodeIfPresent(String.self, forKey: .source) ?? "Radar provider")
        timestamp = try container.decodeIfPresent(Date.self, forKey: .timestamp) ?? (try container.decode(Date.self, forKey: .time))
        frameType = try container.decodeIfPresent(RadarFrameType.self, forKey: .frameType) ?? .past
        tileURLTemplate = try container.decodeIfPresent(String.self, forKey: .tileURLTemplate) ?? (try container.decode(String.self, forKey: .tileTemplate))
        attribution = try container.decodeIfPresent(String.self, forKey: .attribution) ?? provider
        isNowcast = try container.decodeIfPresent(Bool.self, forKey: .isNowcast) ?? (frameType == .nowcast)
        isCached = try container.decodeIfPresent(Bool.self, forKey: .isCached) ?? false
        createdAt = try container.decodeIfPresent(Date.self, forKey: .createdAt) ?? Date()
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(provider, forKey: .provider)
        try container.encode(timestamp, forKey: .timestamp)
        try container.encode(frameType, forKey: .frameType)
        try container.encode(tileURLTemplate, forKey: .tileURLTemplate)
        try container.encode(attribution, forKey: .attribution)
        try container.encode(isNowcast, forKey: .isNowcast)
        try container.encode(isCached, forKey: .isCached)
        try container.encode(createdAt, forKey: .createdAt)
    }
}

enum WeatherRiskLevel: String, Codable {
    case none
    case low
    case moderate
    case high
    case extreme

    var title: String { rawValue.capitalized }

    var tint: Color {
        switch self {
        case .none: .green
        case .low: .mint
        case .moderate: .orange
        case .high: .red
        case .extreme: .purple
        }
    }
}

struct HeatIndexResult: Codable, Equatable {
    var temperatureF: Double
    var humidityPercent: Double
    var heatIndexF: Double?
    var riskLevel: WeatherRiskLevel
    var explanation: String
}

struct WindChillResult: Codable, Equatable {
    var temperatureF: Double
    var windSpeedMph: Double
    var windChillF: Double?
    var frostbiteRisk: String
    var riskLevel: WeatherRiskLevel
    var explanation: String
}

struct HumidityComfortResult: Codable, Equatable {
    var relativeHumidity: Double?
    var dewPointF: Double?
    var label: String
    var explanation: String
    var comfortImpact: Int
}

struct WeatherComfortScore: Codable, Equatable {
    var score: Int
    var label: String
    var heatComponent: Int
    var coldComponent: Int
    var humidityComponent: Int
    var windComponent: Int
    var uvComponent: Int
    var aqiComponent: Int
    var precipitationComponent: Int
    var alertComponent: Int
    var explanation: String
}

struct FeelsLikeBreakdown: Identifiable, Codable, Equatable {
    var id: String
    var locationId: String
    var timestamp: Date
    var actualTemperatureF: Double
    var apparentTemperatureF: Double
    var heatIndex: HeatIndexResult
    var windChill: WindChillResult
    var humidity: HumidityComfortResult
    var windSpeedMph: Double?
    var windGustMph: Double?
    var uvIndex: Double?
    var cloudCover: Double?
    var comfortScore: WeatherComfortScore
    var heatRiskLevel: WeatherRiskLevel
    var coldRiskLevel: WeatherRiskLevel
    var mainReason: String
    var explanation: String
    var recommendations: [String]
    var source: String
    var confidence: Double
    var isEstimated: Bool
}

struct FeelsLikeTimelinePoint: Identifiable, Codable, Equatable {
    var id: String
    var time: Date
    var actualTemperatureF: Double
    var apparentTemperatureF: Double
    var humidity: Double?
    var dewPointF: Double?
    var windSpeedMph: Double?
    var comfortLabel: String
}

enum PrecipitationType: String, Codable {
    case dry
    case rain
    case snow
    case mixed
}

struct PrecipitationRecord: Identifiable, Codable, Equatable {
    var id: String
    var locationId: String
    var date: Date
    var rainInches: Double
    var snowInches: Double
    var totalPrecipitationInches: Double
    var precipitationType: PrecipitationType
    var source: String
    var stationId: String?
    var confidence: Double
    var isEstimated: Bool
    var createdAt: Date
    var updatedAt: Date
}

struct PrecipitationEvent: Identifiable, Codable, Equatable {
    var id: String
    var locationId: String
    var eventType: PrecipitationType
    var startDate: Date
    var endDate: Date
    var totalRainInches: Double
    var totalSnowInches: Double
    var peakDay: Date
    var peakDayAmount: Double
    var durationHours: Double?
    var source: String
    var confidence: Double
}

struct WeatherMemorySummary: Codable, Equatable {
    var locationId: String
    var lastRainDate: Date?
    var daysSinceRain: Int?
    var lastRainAmount: Double
    var lastSnowDate: Date?
    var daysSinceSnow: Int?
    var lastSnowAmount: Double
    var rainToday: Double
    var rainYesterday: Double
    var rainThisWeek: Double
    var rainThisMonth: Double
    var rainThisYear: Double
    var rainLast7Days: Double
    var rainLast30Days: Double
    var rainLast90Days: Double
    var snowToday: Double
    var snowThisWeek: Double
    var snowThisMonth: Double
    var snowThisSeason: Double
    var wettestDayThisYear: PrecipitationRecord?
    var wettestMonthThisYear: String?
    var snowiestDayThisSeason: PrecipitationRecord?
    var longestDryStreak: Int
    var longestWetStreak: Int
    var rainyDaysThisMonth: Int
    var snowyDaysThisSeason: Int
    var quality: WeatherDataQuality
    var source: String
}

struct ClimateComparison: Codable, Equatable {
    var title: String
    var detail: String
    var quality: WeatherDataQuality
    var source: String
}

struct WeatherThreatScore: Codable, Equatable {
    var score: Int
    var level: String
    var explanation: String
    var drivers: [String]
}

struct WeatherSnapshot: Codable, Equatable {
    var location: WeatherLocation
    var current: CurrentWeather?
    var hourly: [HourlyForecast]
    var daily: [DailyForecast]
    var alerts: [WeatherAlert]
    var aqi: AQIReading?
    var radarFrames: [RadarFrame]
    var precipitationRecords: [PrecipitationRecord]
    var fetchedAt: Date
    var isCached: Bool
}

struct LocationSearchResult: Identifiable, Codable, Hashable {
    var id: String
    var name: String
    var admin1: String?
    var country: String
    var latitude: Double
    var longitude: Double

    var location: WeatherLocation {
        WeatherLocation(
            id: id,
            name: name,
            region: admin1 ?? "",
            country: country,
            latitude: latitude,
            longitude: longitude,
            isHome: false
        )
    }
}

enum LoadPhase: Equatable {
    case idle
    case loading
    case loaded
    case empty(String)
    case offlineCached(String)
    case failed(String)

    var title: String {
        switch self {
        case .idle: "Ready"
        case .loading: "Loading"
        case .loaded: "Loaded"
        case .empty: "Empty"
        case .offlineCached: "Cached"
        case .failed: "Error"
        }
    }
}
