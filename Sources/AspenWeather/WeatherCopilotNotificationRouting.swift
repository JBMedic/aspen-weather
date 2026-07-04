import Foundation
import UserNotifications

extension SmartNotificationType {
    var weatherCopilotPrompt: String {
        switch self {
        case .rainStartingSoon, .heavyRainExpected, .rainSnowExpectedOnCommute, .rainStartingDuringNormalWalkTime, .rainSnowAddedToTripForecast:
            "Why am I getting this rain alert?"
        case .snowStartingSoon, .heavySnowExpected, .snowIceRiskOnRoute:
            "Why am I getting this snow alert?"
        case .heatIndexThreshold, .pavementHeatWarning, .heatIndexExceededActivityThreshold:
            "Why is heat risk high?"
        case .windChillThreshold:
            "Why is cold risk high?"
        case .severeAlertIssued, .severeAlertUpgraded, .flashFloodWarning, .tornadoWarning, .severeThunderstormWarning, .winterStormWarning, .severeAlertAffectsSavedRoute, .tripDestinationAlertIssued:
            "Any alerts near me?"
        case .forecastConfidenceChanged:
            "Is the forecast confident?"
        case .comfortImproved, .bestOutdoorWindowStarting, .bestDogWalkWindowStarting, .betterDepartureWindowStarting:
            "What is the best time today?"
        case .travelHeadsUp, .savedRouteRiskIncreased, .routeWeatherWorsening, .drivingRiskIncreased, .leaveEarlierRecommendation, .highWindOnRoute, .visibilityRisk:
            "Why is my route risky?"
        case .tripForecastWorsened, .packingSuggestionChanged:
            "What changed in the trip forecast?"
        case .aqiWorsened, .aqiImproved, .aqiUnhealthy, .aqiExceededActivityThreshold:
            "Is the air quality safe for outdoor activity?"
        default:
            "Why am I getting this weather alert?"
        }
    }
}

@MainActor
final class WeatherNotificationRouter: NSObject, UNUserNotificationCenterDelegate {
    static let shared = WeatherNotificationRouter()
    weak var store: WeatherStore?

    func install(store: WeatherStore) {
        self.store = store
        UNUserNotificationCenter.current().delegate = self
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        let userInfo = response.notification.request.content.userInfo
        let deepLink = userInfo["deepLink"] as? String
        let prompt = userInfo["copilotPrompt"] as? String
        await MainActor.run {
            guard let store = WeatherNotificationRouter.shared.store else { return }
            if let deepLink, let destination = WeatherDeepLinkDestination(rawValue: deepLink) {
                store.route(destination)
            } else {
                store.route(.weatherCopilot)
            }
            if let prompt, !prompt.isEmpty {
                store.askWeatherCopilot(prompt)
            }
        }
    }
}
