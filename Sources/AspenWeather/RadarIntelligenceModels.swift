import Foundation

enum RadarLayerType: String, Codable, CaseIterable, Identifiable {
    case radar
    case alerts
    case savedLocations
    case currentLocation
    case temperature
    case wind
    case precipitationForecast
    case snow
    case aqi
    case satelliteCloud
    case roads
    case terrain

    var id: String { rawValue }

    var title: String {
        switch self {
        case .radar: "Radar"
        case .alerts: "Alerts"
        case .savedLocations: "Saved locations"
        case .currentLocation: "Current location"
        case .temperature: "Temperature"
        case .wind: "Wind"
        case .precipitationForecast: "Precip forecast"
        case .snow: "Snow"
        case .aqi: "AQI"
        case .satelliteCloud: "Satellite/cloud"
        case .roads: "Roads"
        case .terrain: "Terrain"
        }
    }
}

struct RadarLayer: Identifiable, Codable, Equatable {
    var id: String
    var name: String
    var type: RadarLayerType
    var provider: String
    var isEnabled: Bool
    var opacity: Double
    var lastUpdated: Date?
    var isSupported: Bool
    var errorMessage: String?
}

enum RadarLoopSpeed: String, Codable, CaseIterable, Identifiable {
    case slow
    case normal
    case fast

    var id: String { rawValue }
    var title: String { rawValue.capitalized }
    var interval: TimeInterval {
        switch self {
        case .slow: 1.25
        case .normal: 0.75
        case .fast: 0.35
        }
    }
}

enum RadarLoopRange: String, Codable, CaseIterable, Identifiable {
    case last30Minutes
    case last1Hour
    case last2Hours
    case all

    var id: String { rawValue }
    var title: String {
        switch self {
        case .last30Minutes: "Last 30 minutes"
        case .last1Hour: "Last 1 hour"
        case .last2Hours: "Last 2 hours"
        case .all: "All frames"
        }
    }

    var duration: TimeInterval? {
        switch self {
        case .last30Minutes: 30 * 60
        case .last1Hour: 60 * 60
        case .last2Hours: 2 * 60 * 60
        case .all: nil
        }
    }
}

struct RadarSettings: Codable, Equatable {
    var defaultRadarOpacity: Double
    var defaultAnimationSpeed: RadarLoopSpeed
    var defaultLoopDuration: RadarLoopRange
    var autoPlayRadarOnOpen: Bool
    var showSavedLocationsOnRadar: Bool
    var showAlertPolygons: Bool
    var showCurrentLocation: Bool
    var showSourceLabels: Bool
    var useEstimatedStormMotion: Bool
    var showConfidenceLabels: Bool
    var cacheRadarFrames: Bool
    var radarCacheSizeLimitMB: Double
    var refreshIntervalMinutes: Double
    var preferredRadarProvider: String
    var reduceMotionMode: Bool
    var lowPowerMode: Bool

    static let standard = RadarSettings(
        defaultRadarOpacity: 0.68,
        defaultAnimationSpeed: .normal,
        defaultLoopDuration: .last1Hour,
        autoPlayRadarOnOpen: true,
        showSavedLocationsOnRadar: true,
        showAlertPolygons: true,
        showCurrentLocation: true,
        showSourceLabels: true,
        useEstimatedStormMotion: true,
        showConfidenceLabels: true,
        cacheRadarFrames: true,
        radarCacheSizeLimitMB: 30,
        refreshIntervalMinutes: 10,
        preferredRadarProvider: "RainViewer",
        reduceMotionMode: false,
        lowPowerMode: false
    )
}

struct RadarCoordinate: Codable, Equatable, Hashable {
    var latitude: Double
    var longitude: Double
}

struct RadarMotionEstimate: Identifiable, Codable, Equatable {
    var id: String
    var locationId: String
    var generatedAt: Date
    var movementDirection: String
    var estimatedSpeedMph: Double?
    var approachingLocation: Bool
    var movingAwayFromLocation: Bool
    var estimatedArrivalStart: Date?
    var estimatedArrivalEnd: Date?
    var confidence: String
    var explanation: String
    var source: String
    var isEstimated: Bool
}

struct MapAlertPolygon: Identifiable, Codable, Equatable {
    var id: String
    var alertId: String
    var type: String
    var severity: String
    var coordinates: [[RadarCoordinate]]
    var startTime: Date?
    var endTime: Date?
    var issuingAgency: String
    var title: String
    var description: String
    var instruction: String?
    var affectedLocations: [String]
}

struct SavedLocationRisk: Identifiable, Codable, Equatable {
    var id: String
    var locationId: String
    var timestamp: Date
    var weatherThreatScore: Int?
    var comfortScore: Int?
    var alertCount: Int
    var highestAlertSeverity: String?
    var radarConcern: String
    var precipitationNearby: Bool
    var rainExpectedSoon: Bool
    var snowExpectedSoon: Bool
    var aqiConcern: String?
    var riskLabel: String
    var explanation: String
}

enum RadarTimelineEventType: String, Codable, CaseIterable {
    case frameLoaded
    case radarUpdated
    case motionEstimated
    case alertChanged
    case locationRiskChanged
    case unavailable
}

struct RadarTimelineEvent: Identifiable, Codable, Equatable {
    var id: String
    var timestamp: Date
    var eventType: RadarTimelineEventType
    var title: String
    var detail: String
    var affectedLocations: [String]
    var source: String
    var confidence: String
    var isEstimated: Bool
}
