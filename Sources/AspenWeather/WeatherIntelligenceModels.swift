import Foundation

enum ForecastChangeDirection: String, Codable, CaseIterable {
    case increased
    case decreased
    case changed
    case issued
    case cleared
    case stable

    var title: String { rawValue.capitalized }
}

enum ForecastChangeSeverity: String, Codable, CaseIterable {
    case info
    case minor
    case notable
    case major

    var title: String { rawValue.capitalized }
}

enum ForecastTrend: String, Codable, CaseIterable {
    case improving
    case worsening
    case stable
    case uncertain
    case mixed

    var title: String { rawValue.capitalized }
}

enum PlanningActivityType: String, Codable, CaseIterable, Identifiable {
    case overall
    case dogWalk
    case outdoorWork
    case exercise
    case driving
    case custom
    case worstWeather

    var id: String { rawValue }

    var title: String {
        switch self {
        case .overall: "Overall"
        case .dogWalk: "Dog Walk"
        case .outdoorWork: "Outdoor Work"
        case .exercise: "Exercise"
        case .driving: "Driving"
        case .custom: "Custom"
        case .worstWeather: "Worst Weather"
        }
    }

    var symbol: String {
        switch self {
        case .overall: "sun.max.fill"
        case .dogWalk: "pawprint.fill"
        case .outdoorWork: "hammer.fill"
        case .exercise: "figure.run"
        case .driving: "car.fill"
        case .custom: "slider.horizontal.3"
        case .worstWeather: "exclamationmark.triangle.fill"
        }
    }
}

enum SmartNotificationType: String, Codable, CaseIterable, Identifiable {
    case rainStartingSoon
    case rainStoppingSoon
    case heavyRainExpected
    case firstRainAfterDryStretch
    case rainTotalExceeded
    case wettestDayPossible
    case snowStartingSoon
    case snowStoppingSoon
    case heavySnowExpected
    case firstSnowOfSeason
    case snowTotalExceeded
    case severeAlertIssued
    case severeAlertUpgraded
    case flashFloodWarning
    case tornadoWarning
    case severeThunderstormWarning
    case winterStormWarning
    case heatIndexThreshold
    case windChillThreshold
    case muggyHumidity
    case dangerousComfort
    case comfortImproved
    case bestOutdoorWindowStarting
    case highWindExpected
    case windGustThreshold
    case windAdvisoryIssued
    case aqiWorsened
    case aqiImproved
    case aqiUnhealthy
    case morningBriefing
    case eveningPreview
    case weekendPreview
    case travelHeadsUp
    case savedRouteRiskIncreased
    case rainSnowExpectedOnCommute
    case severeAlertAffectsSavedRoute
    case betterDepartureWindowStarting
    case routeWeatherWorsening
    case bestDogWalkWindowStarting
    case avoidWalkDueToWeather
    case pavementHeatWarning
    case rainStartingDuringNormalWalkTime
    case drivingRiskIncreased
    case visibilityRisk
    case highWindOnRoute
    case snowIceRiskOnRoute
    case leaveEarlierRecommendation
    case tripDestinationAlertIssued
    case tripForecastWorsened
    case rainSnowAddedToTripForecast
    case packingSuggestionChanged
    case forecastConfidenceChanged
    case outdoorComfortDropped
    case heatIndexExceededActivityThreshold
    case aqiExceededActivityThreshold
    case longDryStreak
    case longWetStreak
    case wettestDayThisYear
    case snowiestDayThisSeason
    case rainAboveNormal
    case snowBelowNormal

    var id: String { rawValue }

    var title: String {
        switch self {
        case .rainStartingSoon: "Rain starting soon"
        case .rainStoppingSoon: "Rain stopping soon"
        case .heavyRainExpected: "Heavy rain expected"
        case .firstRainAfterDryStretch: "First rain after dry stretch"
        case .rainTotalExceeded: "Rain total threshold"
        case .wettestDayPossible: "Wettest day possible"
        case .snowStartingSoon: "Snow starting soon"
        case .snowStoppingSoon: "Snow stopping soon"
        case .heavySnowExpected: "Heavy snow expected"
        case .firstSnowOfSeason: "First snow of season"
        case .snowTotalExceeded: "Snow total threshold"
        case .severeAlertIssued: "Severe alert issued"
        case .severeAlertUpgraded: "Severe alert upgraded"
        case .flashFloodWarning: "Flash flood warning"
        case .tornadoWarning: "Tornado warning"
        case .severeThunderstormWarning: "Severe thunderstorm warning"
        case .winterStormWarning: "Winter storm warning"
        case .heatIndexThreshold: "Heat index threshold"
        case .windChillThreshold: "Wind chill threshold"
        case .muggyHumidity: "Muggy humidity"
        case .dangerousComfort: "Dangerous comfort"
        case .comfortImproved: "Comfort improved"
        case .bestOutdoorWindowStarting: "Best outdoor window"
        case .highWindExpected: "High wind expected"
        case .windGustThreshold: "Wind gust threshold"
        case .windAdvisoryIssued: "Wind advisory issued"
        case .aqiWorsened: "AQI worsened"
        case .aqiImproved: "AQI improved"
        case .aqiUnhealthy: "AQI unhealthy"
        case .morningBriefing: "Morning briefing"
        case .eveningPreview: "Evening preview"
        case .weekendPreview: "Weekend preview"
        case .travelHeadsUp: "Travel heads-up"
        case .savedRouteRiskIncreased: "Saved route risk increased"
        case .rainSnowExpectedOnCommute: "Rain/snow expected on commute"
        case .severeAlertAffectsSavedRoute: "Alert affects saved route"
        case .betterDepartureWindowStarting: "Better departure window"
        case .routeWeatherWorsening: "Route weather worsening"
        case .bestDogWalkWindowStarting: "Best dog walk window"
        case .avoidWalkDueToWeather: "Avoid walk due to weather"
        case .pavementHeatWarning: "Estimated pavement heat"
        case .rainStartingDuringNormalWalkTime: "Rain near normal walk time"
        case .drivingRiskIncreased: "Driving risk increased"
        case .visibilityRisk: "Visibility risk"
        case .highWindOnRoute: "High wind on route"
        case .snowIceRiskOnRoute: "Snow/ice route risk"
        case .leaveEarlierRecommendation: "Leave earlier recommendation"
        case .tripDestinationAlertIssued: "Trip destination alert"
        case .tripForecastWorsened: "Trip forecast worsened"
        case .rainSnowAddedToTripForecast: "Trip rain/snow added"
        case .packingSuggestionChanged: "Packing suggestion changed"
        case .forecastConfidenceChanged: "Forecast confidence changed"
        case .outdoorComfortDropped: "Outdoor comfort dropped"
        case .heatIndexExceededActivityThreshold: "Activity heat threshold"
        case .aqiExceededActivityThreshold: "Activity AQI threshold"
        case .longDryStreak: "Long dry streak"
        case .longWetStreak: "Long wet streak"
        case .wettestDayThisYear: "Wettest day this year"
        case .snowiestDayThisSeason: "Snowiest day this season"
        case .rainAboveNormal: "Rain above normal"
        case .snowBelowNormal: "Snow below normal"
        }
    }
}

enum SmartNotificationSeverity: String, Codable, CaseIterable {
    case advisory
    case watch
    case warning
    case critical

    var title: String { rawValue.capitalized }
}

enum SmartNotificationLocationScope: String, Codable, CaseIterable {
    case homeOnly
    case selectedLocation
    case allSavedLocations

    var title: String {
        switch self {
        case .homeOnly: "Home only"
        case .selectedLocation: "Selected location"
        case .allSavedLocations: "All saved locations"
        }
    }
}

enum WeatherTimelineEventType: String, Codable, CaseIterable {
    case sunrise
    case sunset
    case temperatureRise
    case feelsLikePeak
    case humidityPeak
    case rainStart
    case rainStop
    case snowStart
    case snowStop
    case windPeak
    case aqiPeak
    case uvPeak
    case stormRisk
    case overnightLow
    case bestWindow
    case worstWindow
}

struct WeatherBriefing: Identifiable, Codable, Equatable {
    var id: String
    var locationId: String
    var generatedAt: Date
    var title: String
    var summary: String
    var mainConcern: String
    var bestWindowStart: Date?
    var bestWindowEnd: Date?
    var worstWindowStart: Date?
    var worstWindowEnd: Date?
    var whatChanged: [String]
    var whatToWatch: [String]
    var tonightSummary: String
    var tomorrowSummary: String
    var confidenceLabel: String
    var sourceSummary: String
    var isCached: Bool
}

struct ForecastChange: Identifiable, Codable, Equatable {
    var id: String
    var locationId: String
    var timestamp: Date
    var metric: String
    var oldValue: String
    var newValue: String
    var changeAmount: Double?
    var changeDirection: ForecastChangeDirection
    var severity: ForecastChangeSeverity
    var explanation: String
    var source: String
}

struct ForecastTimeWindowConfidence: Identifiable, Codable, Equatable {
    var id: String
    var label: String
    var score: Int
    var confidenceLabel: String
    var explanation: String
}

struct SourceAgreementItem: Identifiable, Codable, Equatable {
    var id: String
    var title: String
    var status: String
    var detail: String
}

struct ForecastConfidence: Identifiable, Codable, Equatable {
    var id: String
    var locationId: String
    var timestamp: Date
    var overallScore: Int
    var overallLabel: String
    var temperatureConfidence: Int
    var precipitationConfidence: Int
    var snowConfidence: Int
    var windConfidence: Int
    var alertConfidence: Int
    var sourceAgreementScore: Int
    var forecastStabilityScore: Int
    var explanation: String
    var disagreements: [String]
    var trend: ForecastTrend
    var timeWindows: [ForecastTimeWindowConfidence]
    var sourceAgreement: [SourceAgreementItem]
}

struct PlanningWindow: Identifiable, Codable, Equatable {
    var id: String
    var locationId: String
    var activityType: PlanningActivityType
    var startTime: Date?
    var endTime: Date?
    var score: Int
    var label: String
    var reasons: [String]
    var risks: [String]
    var recommendation: String
}

struct PlanningPreferences: Codable, Equatable {
    var preferredOutdoorLowF: Double
    var preferredOutdoorHighF: Double
    var maximumComfortableHeatIndexF: Double
    var minimumComfortableWindChillF: Double
    var maximumComfortableWindMph: Double
    var maximumAcceptableAQI: Double
    var avoidRain: Bool
    var avoidSnow: Bool
    var avoidHighUV: Bool

    static let standard = PlanningPreferences(
        preferredOutdoorLowF: 45,
        preferredOutdoorHighF: 82,
        maximumComfortableHeatIndexF: 92,
        minimumComfortableWindChillF: 15,
        maximumComfortableWindMph: 28,
        maximumAcceptableAQI: 100,
        avoidRain: true,
        avoidSnow: true,
        avoidHighUV: true
    )
}

struct HourlyPlanningScore: Identifiable, Codable, Equatable {
    var id: String
    var locationId: String
    var time: Date
    var temperatureF: Double
    var apparentTemperatureF: Double
    var rainScore: Int
    var windScore: Int
    var aqiScore: Int?
    var alertScore: Int
    var comfortScore: Int
    var uvScore: Int
    var visibilityScore: Int
    var overallScore: Int
    var reasons: [String]
    var risks: [String]
}

struct SmartNotificationRule: Identifiable, Codable, Equatable {
    var id: String
    var name: String
    var type: SmartNotificationType
    var isEnabled: Bool
    var thresholdValue: Double
    var thresholdUnit: String
    var severity: SmartNotificationSeverity
    var locationScope: SmartNotificationLocationScope
    var quietHoursEnabled: Bool
    var quietHoursStart: String
    var quietHoursEnd: String
    var createdAt: Date
    var updatedAt: Date
}

struct SmartNotificationCandidate: Identifiable, Codable, Equatable {
    var id: String
    var ruleId: String
    var type: SmartNotificationType
    var title: String
    var message: String
    var severity: SmartNotificationSeverity
    var copilotPrompt: String?
    var deepLinkDestination: WeatherDeepLinkDestination?
    var generatedAt: Date
    var dedupeKey: String
    var shouldDeliver: Bool
    var suppressionReason: String?
}

struct SmartNotificationHistoryItem: Identifiable, Codable, Equatable {
    var id: String
    var ruleId: String
    var type: SmartNotificationType
    var title: String
    var message: String
    var severity: SmartNotificationSeverity
    var copilotPrompt: String?
    var deepLinkDestination: WeatherDeepLinkDestination?
    var deliveredAt: Date
    var dedupeKey: String
    var locationId: String
}

struct SmartNotificationStatus: Codable, Equatable {
    var activeRuleCount: Int
    var lastNotification: SmartNotificationHistoryItem?
    var nextLikelyAlert: String
    var quietHoursSummary: String
    var deliverySummary: String
    var candidates: [SmartNotificationCandidate]
}

struct WeatherTimelineEvent: Identifiable, Codable, Equatable {
    var id: String
    var locationId: String
    var timestamp: Date
    var eventType: WeatherTimelineEventType
    var title: String
    var detail: String
    var severity: ForecastChangeSeverity
    var icon: String
    var source: String
    var confidence: Double
}
