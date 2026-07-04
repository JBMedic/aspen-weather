import Foundation

@MainActor
final class RouteWeatherViewModel: ObservableObject {
    @Published var plan: RouteWeatherPlan?

    func update(savedLocations: [WeatherLocation], selectedLocation: WeatherLocation?, snapshot: WeatherSnapshot?, alerts: [WeatherAlert], aqi: AQIReading?, settings: RouteOutdoorPlannerSettings) {
        plan = RouteWeatherService.defaultPlan(savedLocations: savedLocations, selectedLocation: selectedLocation, snapshot: snapshot, alerts: alerts, aqi: aqi, settings: settings)
    }
}

@MainActor
final class DrivingWeatherViewModel: ObservableObject {
    @Published var risk: DrivingWeatherRisk?

    func update(snapshot: WeatherSnapshot?, alerts: [WeatherAlert], aqi: AQIReading?, route: RouteWeatherPlan?) {
        risk = DrivingRiskEngine.risk(snapshot: snapshot, alerts: alerts, aqi: aqi, route: route)
    }
}

@MainActor
final class TripWeatherViewModel: ObservableObject {
    @Published var plan: TripWeatherPlan?

    func update(destination: WeatherLocation?, snapshot: WeatherSnapshot?, route: RouteWeatherPlan?, confidence: ForecastConfidence?) {
        plan = TripWeatherPlanner.plan(destination: destination, snapshot: snapshot, route: route, confidence: confidence)
    }
}

@MainActor
final class OutdoorPlannerViewModel: ObservableObject {
    @Published var plans: [OutdoorActivityPlan] = []

    func update(snapshot: WeatherSnapshot?, alerts: [WeatherAlert], aqi: AQIReading?, settings: RouteOutdoorPlannerSettings) {
        plans = OutdoorPlanningEngine.plans(snapshot: snapshot, alerts: alerts, aqi: aqi, settings: settings)
    }
}

@MainActor
final class DogWalkPlannerViewModel: ObservableObject {
    @Published var profile = DogWalkProfile.standard
    @Published var recommendation: DogWalkRecommendation?

    func update(snapshot: WeatherSnapshot?, alerts: [WeatherAlert], aqi: AQIReading?, settings: RouteOutdoorPlannerSettings) {
        recommendation = DogWalkWeatherEngine.recommendation(profile: profile, snapshot: snapshot, alerts: alerts, aqi: aqi, settings: settings)
    }
}

@MainActor
final class ExerciseWeatherViewModel: ObservableObject {
    @Published var plan: OutdoorActivityPlan?

    func update(snapshot: WeatherSnapshot?, alerts: [WeatherAlert], aqi: AQIReading?, settings: RouteOutdoorPlannerSettings) {
        plan = ExerciseWeatherEngine.recommendation(snapshot: snapshot, alerts: alerts, aqi: aqi, settings: settings)
    }
}

@MainActor
final class ErrandPlannerViewModel: ObservableObject {
    @Published var plan: OutdoorActivityPlan?

    func update(snapshot: WeatherSnapshot?, alerts: [WeatherAlert], aqi: AQIReading?, settings: RouteOutdoorPlannerSettings) {
        plan = OutdoorPlanningEngine.plan(activity: .errands, snapshot: snapshot, alerts: alerts, aqi: aqi, settings: settings)
    }
}

@MainActor
final class SavedRoutesViewModel: ObservableObject {
    @Published var routes: [RouteWeatherPlan] = []

    func load() {
        routes = SavedRouteStore.loadRoutes()
    }

    func save() {
        SavedRouteStore.saveRoutes(routes)
    }
}

@MainActor
final class WeatherReadinessViewModel: ObservableObject {
    @Published var checklists: [WeatherReadinessChecklist] = []

    func update(snapshot: WeatherSnapshot?, driving: DrivingWeatherRisk?, dog: DogWalkRecommendation?, outdoorPlans: [OutdoorActivityPlan], route: RouteWeatherPlan?, aqi: AQIReading?) {
        checklists = WeatherReadinessEngine.checklists(snapshot: snapshot, driving: driving, dog: dog, outdoorPlans: outdoorPlans, route: route, aqi: aqi)
    }
}
