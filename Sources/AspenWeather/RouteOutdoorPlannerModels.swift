import Foundation

enum RouteWeatherRiskLabel: String, Codable, CaseIterable, Identifiable {
    case clear = "Clear"
    case watch = "Watch"
    case caution = "Caution"
    case highRisk = "High Risk"
    case dangerous = "Dangerous"

    var id: String { rawValue }

    static func label(for score: Int) -> RouteWeatherRiskLabel {
        switch score {
        case 0...20: .clear
        case 21...40: .watch
        case 41...60: .caution
        case 61...80: .highRisk
        default: .dangerous
        }
    }
}

enum OutdoorActivityKind: String, Codable, CaseIterable, Identifiable {
    case dogWalk
    case exercise
    case yardWork
    case errands
    case driving
    case hiking
    case biking
    case photography
    case outdoorEvent
    case custom

    var id: String { rawValue }

    var title: String {
        switch self {
        case .dogWalk: "Dog Walk"
        case .exercise: "Exercise"
        case .yardWork: "Yard Work"
        case .errands: "Errands"
        case .driving: "Driving"
        case .hiking: "Hiking"
        case .biking: "Biking"
        case .photography: "Photography"
        case .outdoorEvent: "Outdoor Event"
        case .custom: "Custom"
        }
    }

    var symbol: String {
        switch self {
        case .dogWalk: "pawprint.fill"
        case .exercise: "figure.run"
        case .yardWork: "leaf.fill"
        case .errands: "bag.fill"
        case .driving: "car.fill"
        case .hiking: "figure.hiking"
        case .biking: "bicycle"
        case .photography: "camera.fill"
        case .outdoorEvent: "person.3.fill"
        case .custom: "slider.horizontal.3"
        }
    }
}

enum DogSize: String, Codable, CaseIterable, Identifiable {
    case small
    case medium
    case large

    var id: String { rawValue }
    var title: String { rawValue.capitalized }
}

enum DogAge: String, Codable, CaseIterable, Identifiable {
    case puppy
    case adult
    case senior

    var id: String { rawValue }
    var title: String { rawValue.capitalized }
}

enum DogCoatType: String, Codable, CaseIterable, Identifiable {
    case short
    case medium
    case thick

    var id: String { rawValue }
    var title: String { rawValue.capitalized }
}

enum WeatherSensitivity: String, Codable, CaseIterable, Identifiable {
    case low
    case normal
    case high

    var id: String { rawValue }
    var title: String { rawValue.capitalized }
}

enum WeatherReadinessMode: String, Codable, CaseIterable, Identifiable {
    case today
    case driving
    case storm
    case winter
    case heat
    case cold
    case poorAQI
    case dogWalk
    case outdoorWork

    var id: String { rawValue }

    var title: String {
        switch self {
        case .today: "Today Readiness"
        case .driving: "Driving Readiness"
        case .storm: "Storm Readiness"
        case .winter: "Winter Readiness"
        case .heat: "Heat Readiness"
        case .cold: "Cold Readiness"
        case .poorAQI: "Poor AQI Readiness"
        case .dogWalk: "Dog Walk Readiness"
        case .outdoorWork: "Outdoor Work Readiness"
        }
    }

    var symbol: String {
        switch self {
        case .today: "checklist"
        case .driving: "car.fill"
        case .storm: "cloud.bolt.rain.fill"
        case .winter: "snowflake"
        case .heat: "thermometer.sun.fill"
        case .cold: "thermometer.snowflake"
        case .poorAQI: "aqi.medium"
        case .dogWalk: "pawprint.fill"
        case .outdoorWork: "hammer.fill"
        }
    }
}

struct RouteWeatherPlan: Identifiable, Codable, Equatable {
    var id: String
    var routeName: String
    var startLocation: WeatherLocation
    var destinationLocation: WeatherLocation
    var stops: [WeatherLocation]
    var departureTime: Date
    var estimatedArrivalTime: Date
    var routeDistance: Double
    var routeDuration: TimeInterval
    var checkpoints: [RouteWeatherCheckpoint]
    var riskScore: Int
    var riskLabel: String
    var mainConcern: String
    var bestDepartureWindow: String
    var worstDepartureWindow: String
    var summary: String
    var source: String
    var createdAt: Date
    var updatedAt: Date
    var isFavorite: Bool
    var lastCheckedAt: Date?
}

struct RouteWeatherCheckpoint: Identifiable, Codable, Equatable {
    var id: String
    var routeId: String
    var sequence: Int
    var coordinate: RadarCoordinate
    var displayName: String
    var eta: Date
    var temperature: Double?
    var feelsLike: Double?
    var condition: String
    var precipitationProbability: Double?
    var precipitationType: PrecipitationType
    var windSpeed: Double?
    var windGust: Double?
    var visibility: Double?
    var aqi: Int?
    var activeAlertCount: Int
    var riskScore: Int
    var riskLabel: String
    var explanation: String
}

struct DrivingWeatherRisk: Identifiable, Codable, Equatable {
    var id: String
    var locationId: String
    var routeId: String?
    var timestamp: Date
    var riskScore: Int
    var riskLabel: String
    var rainRisk: Int
    var snowRisk: Int
    var iceRisk: Int
    var windRisk: Int
    var visibilityRisk: Int
    var alertRisk: Int
    var nightDrivingRisk: Int
    var mainConcern: String
    var recommendation: String
    var bestDepartureWindow: String
    var worstDepartureWindow: String
}

struct OutdoorActivityPlan: Identifiable, Codable, Equatable {
    var id: String
    var activityType: OutdoorActivityKind
    var locationId: String
    var date: Date
    var preferredWindowStart: Date?
    var preferredWindowEnd: Date?
    var bestWindowStart: Date?
    var bestWindowEnd: Date?
    var worstWindowStart: Date?
    var worstWindowEnd: Date?
    var hourlyScores: [ActivityHourlyScore]
    var mainConcern: String
    var recommendation: String
    var createdAt: Date
    var updatedAt: Date
}

struct ActivityHourlyScore: Identifiable, Codable, Equatable {
    var id: String
    var activityPlanId: String
    var hour: Date
    var overallScore: Int
    var temperatureScore: Int
    var feelsLikeScore: Int
    var precipitationScore: Int
    var windScore: Int
    var aqiScore: Int?
    var uvScore: Int
    var visibilityScore: Int
    var alertScore: Int
    var label: String
    var explanation: String
}

struct DogWalkProfile: Identifiable, Codable, Equatable {
    var id: String
    var name: String
    var dogSize: DogSize
    var dogAge: DogAge
    var coatType: DogCoatType
    var heatSensitivity: WeatherSensitivity
    var coldSensitivity: WeatherSensitivity
    var maxWalkMinutes: Int
    var pavementHeatWarningEnabled: Bool
    var preferredWalkStart: String
    var preferredWalkEnd: String
    var createdAt: Date
    var updatedAt: Date

    static let standard = DogWalkProfile(
        id: "default-dog-profile",
        name: "Default Dog",
        dogSize: .medium,
        dogAge: .adult,
        coatType: .medium,
        heatSensitivity: .normal,
        coldSensitivity: .normal,
        maxWalkMinutes: 30,
        pavementHeatWarningEnabled: true,
        preferredWalkStart: "07:00",
        preferredWalkEnd: "20:00",
        createdAt: Date(),
        updatedAt: Date()
    )
}

struct DogWalkRecommendation: Identifiable, Codable, Equatable {
    var id: String
    var profileId: String
    var locationId: String
    var date: Date
    var bestWindow: String
    var safeShortWindow: String
    var avoidWindow: String
    var heatRisk: String
    var coldRisk: String
    var pavementRisk: String
    var stormRisk: String
    var aqiRisk: String
    var recommendation: String
    var explanation: String
    var hourlyScores: [ActivityHourlyScore]
}

struct TripDailyWeatherSummary: Identifiable, Codable, Equatable {
    var id: String
    var date: Date
    var condition: String
    var highTemperature: Double?
    var lowTemperature: Double?
    var rainProbability: Double?
    var rainTotal: Double?
    var snowTotal: Double?
    var heatRisk: String
    var coldRisk: String
    var aqiRisk: String
    var summary: String
}

struct TripWeatherPlan: Identifiable, Codable, Equatable {
    var id: String
    var tripName: String
    var destination: WeatherLocation
    var startDate: Date
    var endDate: Date
    var routeId: String?
    var dailySummaries: [TripDailyWeatherSummary]
    var travelDayRisk: String
    var packingSuggestions: [String]
    var alertSummary: String
    var confidenceLabel: String
    var whatToWatch: [String]
    var createdAt: Date
    var updatedAt: Date
}

struct WeatherReadinessChecklist: Identifiable, Codable, Equatable {
    var id: String
    var mode: WeatherReadinessMode
    var locationId: String
    var date: Date
    var riskLabel: String
    var mainConcern: String
    var items: [String]
    var avoidItems: [String]
    var timingRecommendation: String
    var summary: String
    var source: String
}

struct RouteOutdoorPlannerSettings: Codable, Equatable {
    var routeWeatherEnabled: Bool
    var defaultStartLocationId: String?
    var defaultDepartureHour: Int
    var checkpointIntervalMiles: Double
    var routeRiskNotificationThreshold: Int
    var useAlternativeRoutesIfAvailable: Bool
    var showRouteConfidenceLabels: Bool
    var preferredOutdoorStartHour: Int
    var preferredOutdoorEndHour: Int
    var avoidRain: Bool
    var avoidSnow: Bool
    var avoidHighWind: Bool
    var avoidPoorAQI: Bool
    var avoidHighUV: Bool
    var drivingRiskSensitivity: Double
    var avoidHeavyRainDriving: Bool
    var avoidSnowIceDriving: Bool
    var avoidLowVisibilityDriving: Bool
    var packingSuggestionsEnabled: Bool
    var destinationAlertNotificationsEnabled: Bool
    var tripForecastConfidenceWarningsEnabled: Bool
    var tripReminderHours: Int

    static let standard = RouteOutdoorPlannerSettings(
        routeWeatherEnabled: true,
        defaultStartLocationId: nil,
        defaultDepartureHour: 8,
        checkpointIntervalMiles: 25,
        routeRiskNotificationThreshold: 55,
        useAlternativeRoutesIfAvailable: false,
        showRouteConfidenceLabels: true,
        preferredOutdoorStartHour: 7,
        preferredOutdoorEndHour: 20,
        avoidRain: true,
        avoidSnow: true,
        avoidHighWind: true,
        avoidPoorAQI: true,
        avoidHighUV: true,
        drivingRiskSensitivity: 1,
        avoidHeavyRainDriving: true,
        avoidSnowIceDriving: true,
        avoidLowVisibilityDriving: true,
        packingSuggestionsEnabled: true,
        destinationAlertNotificationsEnabled: true,
        tripForecastConfidenceWarningsEnabled: true,
        tripReminderHours: 24
    )
}
