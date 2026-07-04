import Foundation

enum MenuBarDisplayMode: String, Codable, CaseIterable, Identifiable {
    case actualTemperature
    case feelsLike
    case rainOrSnowSoon
    case threat
    case aqi

    var id: String { rawValue }

    var title: String {
        switch self {
        case .actualTemperature: "Temperature"
        case .feelsLike: "Feels Like"
        case .rainOrSnowSoon: "Rain/Snow Soon"
        case .threat: "Threat"
        case .aqi: "AQI"
        }
    }
}

enum QuickGlanceMode: String, Codable, CaseIterable, Identifiable {
    case compact
    case expanded

    var id: String { rawValue }
    var title: String { rawValue.capitalized }
}

enum WeatherDeepLinkDestination: String, Codable, CaseIterable, Identifiable {
    case today = "app://today"
    case weatherCopilot = "app://weather-copilot"
    case radar = "app://radar"
    case alerts = "app://alerts"
    case feelsLike = "app://feels-like"
    case forecastConfidence = "app://forecast-confidence"
    case airQuality = "app://air-quality"
    case weatherMemory = "app://weather-memory"
    case briefing = "app://briefing"
    case bestTime = "app://best-time"
    case replay = "app://replay"
    case journal = "app://journal"
    case routeWeather = "app://route-weather"
    case drivingWeather = "app://driving-weather"
    case tripWeather = "app://trip-weather"
    case outdoorPlanner = "app://outdoor-planner"
    case dogWalkPlanner = "app://dog-walk-planner"
    case exerciseWeather = "app://exercise-weather"
    case errandPlanner = "app://errand-planner"
    case savedRoutes = "app://saved-routes"
    case weatherReadiness = "app://weather-readiness"

    var id: String { rawValue }
}

enum WeatherWidgetType: String, Codable, CaseIterable, Identifiable {
    case currentWeather
    case dailyBriefing
    case miniRadar
    case severeAlerts
    case rainSnowMemory
    case feelsLike
    case bestTimeToday

    var id: String { rawValue }

    var title: String {
        switch self {
        case .currentWeather: "Current Weather"
        case .dailyBriefing: "Daily Briefing"
        case .miniRadar: "Mini Radar"
        case .severeAlerts: "Severe Alerts"
        case .rainSnowMemory: "Rain/Snow Memory"
        case .feelsLike: "Feels Like"
        case .bestTimeToday: "Best Time Today"
        }
    }

    var symbol: String {
        switch self {
        case .currentWeather: "thermometer.sun.fill"
        case .dailyBriefing: "doc.text.image.fill"
        case .miniRadar: "map.fill"
        case .severeAlerts: "exclamationmark.triangle.fill"
        case .rainSnowMemory: "drop.fill"
        case .feelsLike: "thermometer.sun.fill"
        case .bestTimeToday: "figure.walk.motion"
        }
    }

    var destination: WeatherDeepLinkDestination {
        switch self {
        case .currentWeather: .today
        case .dailyBriefing: .briefing
        case .miniRadar: .radar
        case .severeAlerts: .alerts
        case .rainSnowMemory: .weatherMemory
        case .feelsLike: .feelsLike
        case .bestTimeToday: .bestTime
        }
    }
}

enum WeatherSceneType: String, Codable, CaseIterable, Identifiable {
    case clearDay
    case partlyCloudy
    case cloudy
    case rain
    case heavyRain
    case snow
    case heavySnow
    case thunderstorm
    case fog
    case hazeSmoke
    case windy
    case sunrise
    case sunset
    case nightClear
    case nightCloudy
    case extremeHeat
    case extremeCold
    case unavailable

    var id: String { rawValue }

    var title: String {
        switch self {
        case .clearDay: "Clear Day"
        case .partlyCloudy: "Partly Cloudy"
        case .cloudy: "Cloudy"
        case .rain: "Rain"
        case .heavyRain: "Heavy Rain"
        case .snow: "Snow"
        case .heavySnow: "Heavy Snow"
        case .thunderstorm: "Thunderstorm"
        case .fog: "Fog"
        case .hazeSmoke: "Haze"
        case .windy: "Windy"
        case .sunrise: "Sunrise"
        case .sunset: "Sunset"
        case .nightClear: "Night Clear"
        case .nightCloudy: "Night Cloudy"
        case .extremeHeat: "Extreme Heat"
        case .extremeCold: "Extreme Cold"
        case .unavailable: "Unavailable"
        }
    }
}

enum WeatherReplayEventType: String, Codable, CaseIterable, Identifiable {
    case lastRain
    case lastSnow
    case lastStorm
    case wettestDay
    case snowiestDay
    case severeAlert
    case highWind
    case heatEvent
    case coldSnap

    var id: String { rawValue }

    var title: String {
        switch self {
        case .lastRain: "Last Rain"
        case .lastSnow: "Last Snow"
        case .lastStorm: "Last Storm"
        case .wettestDay: "Wettest Day"
        case .snowiestDay: "Snowiest Day"
        case .severeAlert: "Latest Severe Alert"
        case .highWind: "Highest Wind"
        case .heatEvent: "Hottest Feels-Like"
        case .coldSnap: "Coldest Wind Chill"
        }
    }
}

struct MenuBarWeatherState: Identifiable, Codable, Equatable {
    var id: String
    var locationId: String
    var timestamp: Date
    var displayTemperature: Double?
    var feelsLikeTemperature: Double?
    var condition: String
    var iconName: String
    var alertCount: Int
    var highestAlertSeverity: String?
    var rainSoon: Bool
    var snowSoon: Bool
    var aqiConcern: String?
    var threatScore: Int?
    var comfortScore: Int?
    var source: String
    var isCached: Bool

    static let empty = MenuBarWeatherState(
        id: "empty",
        locationId: "none",
        timestamp: Date(),
        displayTemperature: nil,
        feelsLikeTemperature: nil,
        condition: "No weather loaded",
        iconName: "cloud.slash",
        alertCount: 0,
        highestAlertSeverity: nil,
        rainSoon: false,
        snowSoon: false,
        aqiConcern: nil,
        threatScore: nil,
        comfortScore: nil,
        source: "Local cache",
        isCached: true
    )
}

struct WeatherWidgetSnapshot: Identifiable, Codable, Equatable {
    var id: String
    var widgetType: WeatherWidgetType
    var locationId: String
    var generatedAt: Date
    var title: String
    var primaryValue: String
    var secondaryValue: String
    var summary: String
    var iconName: String
    var alertBadge: String?
    var backgroundCondition: WeatherSceneType
    var deepLinkDestination: WeatherDeepLinkDestination
    var source: String
    var isCached: Bool
}

struct WeatherSceneState: Identifiable, Codable, Equatable {
    var id: String
    var locationId: String
    var timestamp: Date
    var condition: String
    var timeOfDay: String
    var cloudCover: Double?
    var precipitationIntensity: Double?
    var precipitationType: PrecipitationType
    var windSpeed: Double?
    var lightningPossible: Bool
    var visibility: Double?
    var aqiCategory: String?
    var temperatureCategory: String
    var sceneType: WeatherSceneType
    var animationIntensity: Double
    var reduceMotionEnabled: Bool

    static let unavailable = WeatherSceneState(
        id: "scene-unavailable",
        locationId: "none",
        timestamp: Date(),
        condition: "Unavailable",
        timeOfDay: "day",
        cloudCover: nil,
        precipitationIntensity: nil,
        precipitationType: .dry,
        windSpeed: nil,
        lightningPossible: false,
        visibility: nil,
        aqiCategory: nil,
        temperatureCategory: "Unavailable",
        sceneType: .unavailable,
        animationIntensity: 0,
        reduceMotionEnabled: true
    )
}

struct WeatherReplayEvent: Identifiable, Codable, Equatable {
    var id: String
    var locationId: String
    var eventType: WeatherReplayEventType
    var title: String
    var startTime: Date?
    var peakTime: Date?
    var endTime: Date?
    var totalRain: Double?
    var totalSnow: Double?
    var peakWind: Double?
    var highTemperature: Double?
    var lowTemperature: Double?
    var maxFeelsLike: Double?
    var minWindChill: Double?
    var alertIds: [String]
    var radarFrameIds: [String]
    var summary: String
    var source: String
    var confidence: String
}

struct WeatherJournalEntry: Identifiable, Codable, Equatable {
    var id: String
    var locationId: String
    var date: Date
    var summary: String
    var highTemperature: Double?
    var lowTemperature: Double?
    var maxFeelsLike: Double?
    var minFeelsLike: Double?
    var rainTotal: Double?
    var snowTotal: Double?
    var maxWind: Double?
    var maxAQI: Int?
    var alertCount: Int
    var comfortScoreAverage: Int?
    var threatScoreMax: Int?
    var mainConcern: String
    var bestWindow: String
    var worstWindow: String
    var memoryNote: String
    var source: String
    var isPreliminary: Bool
    var isCached: Bool
    var createdAt: Date
    var updatedAt: Date
}

struct QuickGlanceState: Identifiable, Codable, Equatable {
    var id: String
    var locationId: String
    var timestamp: Date
    var currentTemperature: Double?
    var feelsLikeTemperature: Double?
    var condition: String
    var alertCount: Int
    var rainSoon: Bool
    var snowSoon: Bool
    var comfortScore: Int?
    var threatScore: Int?
    var bestWindow: String
    var lastUpdated: Date?
    var isCached: Bool

    static let empty = QuickGlanceState(
        id: "quick-empty",
        locationId: "none",
        timestamp: Date(),
        currentTemperature: nil,
        feelsLikeTemperature: nil,
        condition: "No weather loaded",
        alertCount: 0,
        rainSoon: false,
        snowSoon: false,
        comfortScore: nil,
        threatScore: nil,
        bestWindow: "Unavailable",
        lastUpdated: nil,
        isCached: true
    )
}

struct DesktopPresenceSettings: Codable, Equatable {
    var menuBarEnabled: Bool
    var menuBarDisplayMode: MenuBarDisplayMode
    var showActualTemperatureInMenuBar: Bool
    var showFeelsLikeInMenuBar: Bool
    var showWeatherIconInMenuBar: Bool
    var showAlertBadgeInMenuBar: Bool
    var showRainSnowSoonInMenuBar: Bool
    var showAQIWarningInMenuBar: Bool
    var showThreatColorInMenuBar: Bool
    var menuBarOpenPopoverOnClick: Bool
    var menuBarOpenAppOnClick: Bool
    var homeLocationId: String?
    var refreshIntervalMinutes: Double
    var quickGlanceEnabled: Bool
    var quickGlanceAlwaysOnTop: Bool
    var quickGlanceOpacity: Double
    var quickGlanceDefaultMode: QuickGlanceMode
    var dynamicTodayBackgroundEnabled: Bool
    var cinematicAnimationsEnabled: Bool
    var reduceMotion: Bool
    var lowPowerWeatherVisuals: Bool
    var weatherJournalEnabled: Bool
    var autoFinalizeDailyJournal: Bool
    var journalRetentionDays: Int
    var widgetDataRefreshBehavior: String
    var deepLinkRoutingEnabled: Bool
    var appBadgesEnabled: Bool

    static let standard = DesktopPresenceSettings(
        menuBarEnabled: true,
        menuBarDisplayMode: .actualTemperature,
        showActualTemperatureInMenuBar: true,
        showFeelsLikeInMenuBar: false,
        showWeatherIconInMenuBar: true,
        showAlertBadgeInMenuBar: true,
        showRainSnowSoonInMenuBar: true,
        showAQIWarningInMenuBar: true,
        showThreatColorInMenuBar: true,
        menuBarOpenPopoverOnClick: true,
        menuBarOpenAppOnClick: false,
        homeLocationId: nil,
        refreshIntervalMinutes: 15,
        quickGlanceEnabled: false,
        quickGlanceAlwaysOnTop: false,
        quickGlanceOpacity: 0.96,
        quickGlanceDefaultMode: .compact,
        dynamicTodayBackgroundEnabled: true,
        cinematicAnimationsEnabled: true,
        reduceMotion: false,
        lowPowerWeatherVisuals: false,
        weatherJournalEnabled: true,
        autoFinalizeDailyJournal: true,
        journalRetentionDays: 730,
        widgetDataRefreshBehavior: "Main app refresh writes lightweight cache; widgets read only cached snapshots.",
        deepLinkRoutingEnabled: true,
        appBadgesEnabled: true
    )
}

struct WeatherJournalFilters: Codable, Equatable {
    var rainDays = false
    var snowDays = false
    var alertDays = false
    var hotDays = false
    var coldDays = false
    var poorAQIDays = false
    var windyDays = false
}
