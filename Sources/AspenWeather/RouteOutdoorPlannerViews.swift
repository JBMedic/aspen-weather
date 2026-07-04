import MapKit
import SwiftUI

struct RouteWeatherPage: View {
    @EnvironmentObject private var store: WeatherStore
    @State private var startID: String?
    @State private var destinationID: String?
    @State private var departureTime = Date()

    var body: some View {
        RoutePageShell(title: "Route Weather", subtitle: "Weather checkpoints, ETA risk, safer departure windows, and route weather summary.", symbol: "point.topleft.down.curvedto.point.bottomright.up") {
            RoutePanel(title: "Route Inputs", symbol: "location.fill", tint: .blue) {
                if store.savedLocations.count < 2 {
                    RouteEmptyState("Save at least two weather locations to compare route weather. The app will not invent route endpoints.")
                } else {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: 12)], spacing: 12) {
                        Picker("Start", selection: $startID) {
                            ForEach(store.savedLocations) { location in
                                Text(location.displayName).tag(Optional(location.id))
                            }
                        }
                        Picker("Destination", selection: $destinationID) {
                            ForEach(store.savedLocations) { location in
                                Text(location.displayName).tag(Optional(location.id))
                            }
                        }
                        DatePicker("Departure", selection: $departureTime)
                    }
                    HStack {
                        Button("Analyze Route") { buildRoute() }
                            .buttonStyle(.borderedProminent)
                        Button("Save Route") {
                            if let plan = store.routeWeatherPlan {
                                store.saveRoutePlan(plan)
                            }
                        }
                        Text("Route geometry is estimated from saved-location coordinates. Traffic, closures, and exact pavement data are not connected.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            if let plan = store.routeWeatherPlan {
                RouteRiskHeroCard(plan: plan)
                RouteMapView(plan: plan)
                    .frame(minHeight: 360)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 300), spacing: 14)], spacing: 14) {
                    BestDepartureCard(best: plan.bestDepartureWindow, worst: plan.worstDepartureWindow, source: plan.source)
                    RoutePanel(title: "Arrival Weather", symbol: "flag.checkered", tint: .green) {
                        if let arrival = plan.checkpoints.last {
                            CheckpointSummary(checkpoint: arrival)
                        }
                    }
                    RoutePanel(title: "Alternative Routes", symbol: "arrow.triangle.branch", tint: .orange) {
                        Text("Alternative route comparison is unavailable until a real routing provider is connected. Current comparison uses one estimated route only.")
                            .foregroundStyle(.secondary)
                    }
                }
                RouteWeatherTimelineView(plan: plan)
            } else {
                RouteEmptyState("Route weather is unavailable until a saved start and destination are available.")
            }
        }
        .onAppear {
            startID = startID ?? (store.selectedLocation ?? store.snapshot?.location ?? store.savedLocations.first)?.id
            destinationID = destinationID ?? store.savedLocations.first { $0.id != startID }?.id
        }
    }

    private func buildRoute() {
        guard let startID,
              let destinationID,
              let start = store.savedLocations.first(where: { $0.id == startID }) ?? (store.snapshot?.location.id == startID ? store.snapshot?.location : nil),
              let destination = store.savedLocations.first(where: { $0.id == destinationID }) ?? (store.snapshot?.location.id == destinationID ? store.snapshot?.location : nil)
        else { return }
        store.routeWeatherPlan = RouteWeatherService.buildPlan(
            routeName: "\(start.name) to \(destination.name)",
            start: start,
            destination: destination,
            stops: [],
            departure: departureTime,
            snapshot: store.snapshot,
            alerts: store.alerts,
            aqi: store.snapshot?.aqi,
            settings: store.routePlannerSettings
        )
    }
}

struct RouteMapView: NSViewRepresentable {
    let plan: RouteWeatherPlan

    func makeNSView(context: Context) -> MKMapView {
        let map = MKMapView(frame: .zero)
        map.delegate = context.coordinator
        map.showsZoomControls = true
        map.showsScale = true
        return map
    }

    func updateNSView(_ mapView: MKMapView, context: Context) {
        mapView.removeOverlays(mapView.overlays)
        mapView.removeAnnotations(mapView.annotations)
        var coordinates = plan.checkpoints.map { CLLocationCoordinate2D(latitude: $0.coordinate.latitude, longitude: $0.coordinate.longitude) }
        if coordinates.count >= 2 {
            let line = MKPolyline(coordinates: &coordinates, count: coordinates.count)
            mapView.addOverlay(line)
            let rect = line.boundingMapRect
            mapView.setVisibleMapRect(rect, edgePadding: NSEdgeInsets(top: 44, left: 44, bottom: 44, right: 44), animated: false)
        }
        for checkpoint in plan.checkpoints {
            let annotation = MKPointAnnotation()
            annotation.coordinate = CLLocationCoordinate2D(latitude: checkpoint.coordinate.latitude, longitude: checkpoint.coordinate.longitude)
            annotation.title = checkpoint.displayName
            annotation.subtitle = "\(checkpoint.riskLabel) - \(WeatherFormatters.shortTime(checkpoint.eta))"
            mapView.addAnnotation(annotation)
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    final class Coordinator: NSObject, MKMapViewDelegate {
        func mapView(_ mapView: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
            if let line = overlay as? MKPolyline {
                let renderer = MKPolylineRenderer(polyline: line)
                renderer.strokeColor = .systemBlue
                renderer.lineWidth = 4
                renderer.alpha = 0.82
                return renderer
            }
            return MKOverlayRenderer(overlay: overlay)
        }
    }
}

struct RouteCheckpointCard: View {
    let checkpoint: RouteWeatherCheckpoint

    var body: some View {
        RoutePanel(tint: routeTint(checkpoint.riskScore)) {
            CheckpointSummary(checkpoint: checkpoint)
            Text(checkpoint.explanation)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}

struct RouteWeatherTimelineView: View {
    let plan: RouteWeatherPlan

    var body: some View {
        RoutePanel(title: "Weather Checkpoints", symbol: "timeline.selection", tint: .purple) {
            LazyVStack(spacing: 10) {
                ForEach(plan.checkpoints) { checkpoint in
                    RouteCheckpointCard(checkpoint: checkpoint)
                }
            }
        }
    }
}

struct RouteRiskHeroCard: View {
    let plan: RouteWeatherPlan

    var body: some View {
        RoutePanel(tint: routeTint(plan.riskScore)) {
            HStack(alignment: .top, spacing: 18) {
                RouteScoreRing(score: plan.riskScore, tint: routeTint(plan.riskScore), size: 116)
                VStack(alignment: .leading, spacing: 8) {
                    Text("Route Weather: \(plan.riskLabel)")
                        .font(.largeTitle.weight(.bold))
                    Text(plan.summary)
                        .font(.title3)
                    Text(plan.source)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 160), spacing: 10)], spacing: 10) {
                        RouteMetric(label: "Distance", value: WeatherFormatters.miles(plan.routeDistance))
                        RouteMetric(label: "Duration", value: durationText(plan.routeDuration))
                        RouteMetric(label: "Arrival", value: WeatherFormatters.shortTime(plan.estimatedArrivalTime))
                        RouteMetric(label: "Checkpoints", value: "\(plan.checkpoints.count)")
                    }
                }
            }
        }
    }
}

struct BestDepartureCard: View {
    let best: String
    let worst: String
    let source: String

    var body: some View {
        RoutePanel(title: "Best Departure Time", symbol: "clock.badge.checkmark.fill", tint: .green) {
            RouteMetric(label: "Best", value: best)
            RouteMetric(label: "Worst", value: worst)
            Text("Analyzed from loaded hourly weather. \(source)")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}

struct DrivingWeatherPage: View {
    @EnvironmentObject private var store: WeatherStore

    var body: some View {
        RoutePageShell(title: "Driving Weather", subtitle: "Road-weather factors, safest departure window, and return-trip check.", symbol: "car.fill") {
            if let risk = store.drivingWeatherRisk {
                DrivingRiskHeroCard(risk: risk)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 320), spacing: 14)], spacing: 14) {
                    RoadWeatherFactorsView(risk: risk)
                    BestDepartureCard(best: risk.bestDepartureWindow, worst: risk.worstDepartureWindow, source: "Driving risk engine")
                    ReturnTripWeatherView(risk: risk)
                }
                if let route = store.routeWeatherPlan {
                    RouteMapView(plan: route)
                        .frame(minHeight: 320)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                }
            } else {
                RouteEmptyState("Driving weather is unavailable until hourly weather loads.")
            }
        }
    }
}

struct DrivingRiskHeroCard: View {
    let risk: DrivingWeatherRisk

    var body: some View {
        RoutePanel(tint: routeTint(risk.riskScore)) {
            HStack(spacing: 18) {
                RouteScoreRing(score: risk.riskScore, tint: routeTint(risk.riskScore), size: 112)
                VStack(alignment: .leading, spacing: 8) {
                    Text("Driving Risk: \(risk.riskLabel)")
                        .font(.largeTitle.weight(.bold))
                    Text(risk.recommendation)
                        .font(.title3)
                    RouteMetric(label: "Main concern", value: risk.mainConcern.capitalized)
                }
            }
        }
    }
}

struct RoadWeatherFactorsView: View {
    let risk: DrivingWeatherRisk

    var body: some View {
        RoutePanel(title: "Road Weather Factors", symbol: "road.lanes", tint: .blue) {
            RouteFactor(label: "Rain", score: risk.rainRisk)
            RouteFactor(label: "Snow", score: risk.snowRisk)
            RouteFactor(label: "Ice/freezing", score: risk.iceRisk)
            RouteFactor(label: "Fog/visibility", score: risk.visibilityRisk)
            RouteFactor(label: "Wind gusts", score: risk.windRisk)
            RouteFactor(label: "Official alerts", score: risk.alertRisk)
            RouteFactor(label: "Night driving", score: risk.nightDrivingRisk)
        }
    }
}

struct ReturnTripWeatherView: View {
    let risk: DrivingWeatherRisk

    var body: some View {
        RoutePanel(title: "Return Trip Check", symbol: "arrow.uturn.backward.circle.fill", tint: .orange) {
            RouteMetric(label: "Return signal", value: risk.worstDepartureWindow == "Unavailable" ? "Unavailable" : "Compare against \(risk.worstDepartureWindow)")
            Text(risk.riskScore >= 55 ? "Weather may be worse during the higher-risk window. Consider leaving earlier or delaying until the best window." : "Return-trip risk is not elevated in the loaded hourly data.")
                .foregroundStyle(.secondary)
        }
    }
}

struct TripWeatherPage: View {
    @EnvironmentObject private var store: WeatherStore

    var body: some View {
        RoutePageShell(title: "Trip Weather", subtitle: "Destination forecast, confidence, packing suggestions, alerts, and what to watch.", symbol: "suitcase.rolling.fill") {
            if let trip = store.tripWeatherPlan {
                RoutePanel(tint: .blue) {
                    Text(trip.tripName)
                        .font(.largeTitle.weight(.bold))
                    Text("\(WeatherFormatters.fullDate(trip.startDate)) to \(WeatherFormatters.fullDate(trip.endDate))")
                        .foregroundStyle(.secondary)
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 180), spacing: 10)], spacing: 10) {
                        RouteMetric(label: "Travel day risk", value: trip.travelDayRisk)
                        RouteMetric(label: "Confidence", value: trip.confidenceLabel)
                        RouteMetric(label: "Alerts", value: trip.alertSummary)
                    }
                }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 300), spacing: 14)], spacing: 14) {
                    TripPackingSuggestionsCard(trip: trip)
                    RoutePanel(title: "What To Watch", symbol: "eye.fill", tint: .orange) {
                        RouteBulletList(items: trip.whatToWatch)
                    }
                }
                RoutePanel(title: "Daily Forecast", symbol: "calendar", tint: .purple) {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: 10)], spacing: 10) {
                        ForEach(trip.dailySummaries) { day in
                            TripDailyForecastCard(day: day)
                        }
                    }
                }
            } else {
                RouteEmptyState("Trip weather is unavailable until daily forecast data loads.")
            }
        }
    }
}

struct TripDailyForecastCard: View {
    let day: TripDailyWeatherSummary

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(WeatherFormatters.day(day.date))
                .font(.headline)
            Text(day.condition)
                .foregroundStyle(.secondary)
            RouteMetric(label: "High / Low", value: "\(WeatherFormatters.temperature(day.highTemperature)) / \(WeatherFormatters.temperature(day.lowTemperature))")
            RouteMetric(label: "Rain", value: WeatherFormatters.inches(day.rainTotal))
            RouteMetric(label: "Snow", value: WeatherFormatters.inches(day.snowTotal))
            Text(day.summary)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(3)
        }
        .padding(12)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
    }
}

struct TripPackingSuggestionsCard: View {
    let trip: TripWeatherPlan

    var body: some View {
        RoutePanel(title: "Packing Suggestions", symbol: "backpack.fill", tint: .green) {
            RouteBulletList(items: trip.packingSuggestions)
        }
    }
}

struct OutdoorPlannerPage: View {
    @EnvironmentObject private var store: WeatherStore

    var body: some View {
        RoutePageShell(title: "Outdoor Planner", subtitle: "Hourly weather scores for dog walks, exercise, yard work, errands, driving, and more.", symbol: "figure.walk.motion") {
            Picker("Activity", selection: $store.selectedOutdoorActivity) {
                ForEach(OutdoorActivityKind.allCases) { activity in
                    Label(activity.title, systemImage: activity.symbol).tag(activity)
                }
            }
            .pickerStyle(.segmented)
            if let plan = store.selectedOutdoorActivityPlan {
                ActivityPlanHero(plan: plan)
                ActivityScoreTimelineView(plan: plan)
            } else {
                RouteEmptyState("Outdoor planner is unavailable until hourly weather loads.")
            }
        }
    }
}

struct ActivityScoreTimelineView: View {
    let plan: OutdoorActivityPlan

    var body: some View {
        RoutePanel(title: "Hourly \(plan.activityType.title) Score", symbol: "chart.line.uptrend.xyaxis", tint: .blue) {
            LazyVStack(spacing: 8) {
                ForEach(plan.hourlyScores.prefix(18)) { score in
                    ActivityScoreRow(score: score)
                }
            }
        }
    }
}

struct DogWalkPlannerPage: View {
    @EnvironmentObject private var store: WeatherStore
    @State private var editableProfile = DogWalkProfile.standard

    var body: some View {
        RoutePageShell(title: "Dog Walk Planner", subtitle: "Practical dog-walk timing from heat, cold, pavement, storms, AQI, rain, snow, and daylight.", symbol: "pawprint.fill") {
            DogWalkProfileEditor(profile: $editableProfile) {
                store.saveDogWalkProfile(editableProfile)
            }
            if let recommendation = store.dogWalkRecommendation {
                DogWalkRecommendationCard(recommendation: recommendation)
                RoutePanel(title: "Hourly Dog Walk Comfort", symbol: "clock.fill", tint: .blue) {
                    ForEach(recommendation.hourlyScores.prefix(12)) { score in
                        ActivityScoreRow(score: score)
                    }
                }
            } else {
                RouteEmptyState("Dog walk guidance is unavailable until hourly weather loads.")
            }
        }
        .onAppear { editableProfile = store.selectedDogWalkProfile }
    }
}

struct DogWalkProfileEditor: View {
    @Binding var profile: DogWalkProfile
    var onSave: () -> Void

    var body: some View {
        RoutePanel(title: "Dog Profile", symbol: "pawprint.circle.fill", tint: .green) {
            TextField("Profile name", text: $profile.name)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 160), spacing: 10)], spacing: 10) {
                Picker("Size", selection: $profile.dogSize) { ForEach(DogSize.allCases) { Text($0.title).tag($0) } }
                Picker("Age", selection: $profile.dogAge) { ForEach(DogAge.allCases) { Text($0.title).tag($0) } }
                Picker("Coat", selection: $profile.coatType) { ForEach(DogCoatType.allCases) { Text($0.title).tag($0) } }
                Picker("Heat sensitivity", selection: $profile.heatSensitivity) { ForEach(WeatherSensitivity.allCases) { Text($0.title).tag($0) } }
                Picker("Cold sensitivity", selection: $profile.coldSensitivity) { ForEach(WeatherSensitivity.allCases) { Text($0.title).tag($0) } }
                Stepper("Max walk \(profile.maxWalkMinutes) min", value: $profile.maxWalkMinutes, in: 5...120, step: 5)
            }
            Toggle("Estimated pavement heat warning", isOn: $profile.pavementHeatWarningEnabled)
            Text("Dog guidance is practical weather guidance only, not veterinary diagnosis.")
                .font(.caption)
                .foregroundStyle(.secondary)
            Button("Save Dog Profile", action: onSave)
                .buttonStyle(.borderedProminent)
        }
    }
}

struct DogWalkRecommendationCard: View {
    let recommendation: DogWalkRecommendation

    var body: some View {
        RoutePanel(tint: .green) {
            Text("Best dog walk: \(recommendation.bestWindow)")
                .font(.largeTitle.weight(.bold))
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: 10)], spacing: 10) {
                RouteMetric(label: "Safe short walk", value: recommendation.safeShortWindow)
                RouteMetric(label: "Avoid", value: recommendation.avoidWindow)
                RouteMetric(label: "Heat", value: recommendation.heatRisk)
                RouteMetric(label: "Cold", value: recommendation.coldRisk)
                RouteMetric(label: "Pavement", value: recommendation.pavementRisk)
                RouteMetric(label: "Storm/AQI", value: "\(recommendation.stormRisk) \(recommendation.aqiRisk)")
            }
            Text(recommendation.recommendation)
                .foregroundStyle(.secondary)
        }
    }
}

struct ExerciseWeatherPage: View {
    @EnvironmentObject private var store: WeatherStore

    var body: some View {
        RoutePageShell(title: "Exercise Weather", subtitle: "Outdoor exercise windows from feels-like temperature, humidity, AQI, UV, wind, rain, and alerts.", symbol: "figure.run") {
            if let plan = store.exerciseWeatherPlan {
                ActivityPlanHero(plan: plan)
                RoutePanel(title: "Exercise Guidance", symbol: "heart.fill", tint: .red) {
                    RouteBulletList(items: [
                        plan.recommendation,
                        "Hydration reminder appears when heat and humidity rise.",
                        "AQI is excluded when no provider value is available."
                    ])
                }
                ActivityScoreTimelineView(plan: plan)
            } else {
                RouteEmptyState("Exercise guidance is unavailable until hourly weather loads.")
            }
        }
    }
}

struct ErrandPlannerPage: View {
    @EnvironmentObject private var store: WeatherStore

    var body: some View {
        RoutePageShell(title: "Errand Planner", subtitle: "Best time to get things done based on rain, snow, heat, cold, AQI, daylight, and driving weather.", symbol: "bag.fill") {
            if let plan = store.errandWeatherPlan {
                ActivityPlanHero(plan: plan)
                RoutePanel(title: "Bring / Wear", symbol: "checklist", tint: .green) {
                    RouteBulletList(items: errandItems(plan: plan))
                }
                ActivityScoreTimelineView(plan: plan)
            } else {
                RouteEmptyState("Errand planning is unavailable until hourly weather loads.")
            }
        }
    }

    private func errandItems(plan: OutdoorActivityPlan) -> [String] {
        var items = [plan.recommendation]
        if plan.mainConcern.lowercased().contains("rain") { items.append("Bring umbrella or rain jacket.") }
        if plan.mainConcern.lowercased().contains("heat") { items.append("Bring water and avoid leaving sensitive items in the car.") }
        if plan.mainConcern.lowercased().contains("cold") { items.append("Bring a jacket or warm layer.") }
        return items
    }
}

struct SavedRoutesPage: View {
    @EnvironmentObject private var store: WeatherStore

    var body: some View {
        RoutePageShell(title: "Saved Routes", subtitle: "Favorite routes, commute weather summaries, alert badges, rain/snow signals, and best departure windows.", symbol: "bookmark.fill") {
            HStack {
                Button("Save Current Route") { store.saveCurrentRoute() }
                    .buttonStyle(.borderedProminent)
                Text("Saved routes refresh from the loaded forecast cache, not from a traffic provider.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            if store.savedRoutePlans.isEmpty {
                RouteEmptyState("No saved routes yet. Analyze a route, then save it here.")
            } else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 320), spacing: 14)], spacing: 14) {
                    ForEach(store.savedRoutePlans) { route in
                        SavedRouteCard(route: route)
                    }
                }
            }
        }
    }
}

struct SavedRouteCard: View {
    @EnvironmentObject private var store: WeatherStore
    let route: RouteWeatherPlan

    var body: some View {
        RoutePanel(tint: routeTint(route.riskScore)) {
            HStack {
                VStack(alignment: .leading, spacing: 5) {
                    Text(route.routeName)
                        .font(.title3.weight(.bold))
                    Text("\(route.startLocation.displayName) to \(route.destinationLocation.displayName)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                RouteBadge(text: route.riskLabel, tint: routeTint(route.riskScore))
            }
            RouteMetric(label: "Main concern", value: route.mainConcern)
            RouteMetric(label: "Best leave", value: route.bestDepartureWindow)
            RouteMetric(label: "Alerts", value: "\(route.checkpoints.map(\.activeAlertCount).max() ?? 0)")
            HStack {
                Button(route.isFavorite ? "Unfavorite" : "Favorite") { store.toggleFavoriteRoute(route) }
                Button("Open Route") { store.routeWeatherPlan = route; store.selectedSection = .routeWeather }
                Button(role: .destructive) { store.deleteSavedRoute(route) } label: { Label("Delete", systemImage: "trash") }
            }
        }
    }
}

struct WeatherReadinessPage: View {
    @EnvironmentObject private var store: WeatherStore

    var body: some View {
        RoutePageShell(title: "Weather Readiness", subtitle: "Practical bring/avoid/watch guidance from weather, alerts, route, activity, dog walk, and AQI context.", symbol: "checklist.checked") {
            if store.weatherReadinessChecklists.isEmpty {
                RouteEmptyState("Readiness guidance is unavailable until weather data loads.")
            } else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 320), spacing: 14)], spacing: 14) {
                    ForEach(store.weatherReadinessChecklists) { checklist in
                        WeatherReadinessChecklistView(checklist: checklist)
                    }
                }
            }
        }
    }
}

struct WeatherReadinessChecklistView: View {
    let checklist: WeatherReadinessChecklist

    var body: some View {
        RoutePanel(title: checklist.mode.title, symbol: checklist.mode.symbol, tint: readinessTint(checklist.riskLabel)) {
            RouteBadge(text: checklist.riskLabel, tint: readinessTint(checklist.riskLabel))
            Text(checklist.summary)
                .font(.headline)
            RouteMetric(label: "Timing", value: checklist.timingRecommendation)
            RouteMetric(label: "Main concern", value: checklist.mainConcern)
            Text("Bring")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            RouteBulletList(items: checklist.items)
            Text("Avoid")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            RouteBulletList(items: checklist.avoidItems)
        }
    }
}

struct RouteOutdoorTodayGrid: View {
    @EnvironmentObject private var store: WeatherStore

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 300), spacing: 14)], spacing: 14) {
            RoutePanel(title: "Best Outdoor Plan", symbol: "figure.walk.motion", tint: .green) {
                if let plan = store.outdoorActivityPlans.first(where: { $0.activityType == .yardWork }) ?? store.outdoorActivityPlans.first {
                    RouteMetric(label: "Best", value: routeWindow(plan.bestWindowStart, plan.bestWindowEnd))
                    RouteMetric(label: "Concern", value: plan.mainConcern)
                    Button("Open Outdoor Planner") { store.selectedSection = .outdoorPlanner }
                } else {
                    RouteEmptyState("Outdoor planning unavailable.")
                }
            }
            RoutePanel(title: "Dog Walk", symbol: "pawprint.fill", tint: .mint) {
                if let dog = store.dogWalkRecommendation {
                    RouteMetric(label: "Best", value: dog.bestWindow)
                    RouteMetric(label: "Avoid", value: dog.avoidWindow)
                    Text(dog.pavementRisk)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Button("Open Dog Walk Planner") { store.selectedSection = .dogWalkPlanner }
                }
            }
            RoutePanel(title: "Driving Weather", symbol: "car.fill", tint: .blue) {
                if let risk = store.drivingWeatherRisk {
                    RouteMetric(label: "Risk", value: risk.riskLabel)
                    RouteMetric(label: "Concern", value: risk.mainConcern.capitalized)
                    RouteMetric(label: "Best leave", value: risk.bestDepartureWindow)
                    Button("Open Driving Weather") { store.selectedSection = .drivingWeather }
                }
            }
            RoutePanel(title: "Saved Route Risk", symbol: "bookmark.fill", tint: .orange) {
                if let route = store.highestRiskSavedRoute {
                    RouteMetric(label: "Route", value: route.routeName)
                    RouteMetric(label: "Risk", value: route.riskLabel)
                    RouteMetric(label: "Concern", value: route.mainConcern)
                } else {
                    Text("No saved route risk yet.")
                        .foregroundStyle(.secondary)
                }
                Button("Open Saved Routes") { store.selectedSection = .savedRoutes }
            }
            RoutePanel(title: "Weather Readiness", symbol: "checklist.checked", tint: .purple) {
                if let readiness = store.weatherReadinessChecklists.first {
                    RouteMetric(label: "Bring", value: readiness.items.first ?? "Unavailable")
                    RouteMetric(label: "Avoid", value: readiness.avoidItems.first ?? "Unavailable")
                    RouteMetric(label: "Watch", value: readiness.mainConcern)
                }
                Button("Open Readiness") { store.selectedSection = .weatherReadiness }
            }
        }
    }
}

struct RouteOutdoorPlannerSettingsView: View {
    @EnvironmentObject private var store: WeatherStore

    var body: some View {
        RoutePageShell(title: "Route And Outdoor Settings", subtitle: "Route, outdoor, dog walk, driving, and trip preferences.", symbol: "slider.horizontal.3") {
            RoutePanel(title: "Route Weather", symbol: "point.topleft.down.curvedto.point.bottomright.up", tint: .blue) {
                Toggle("Enable route weather", isOn: $store.routePlannerSettings.routeWeatherEnabled)
                Stepper("Default departure hour \(store.routePlannerSettings.defaultDepartureHour):00", value: $store.routePlannerSettings.defaultDepartureHour, in: 0...23)
                RouteSlider(title: "Checkpoint interval", value: $store.routePlannerSettings.checkpointIntervalMiles, range: 5...100, suffix: "mi")
                Stepper("Route notification threshold \(store.routePlannerSettings.routeRiskNotificationThreshold)", value: $store.routePlannerSettings.routeRiskNotificationThreshold, in: 20...100)
                Toggle("Use alternative routes if available", isOn: $store.routePlannerSettings.useAlternativeRoutesIfAvailable)
                Toggle("Show route confidence labels", isOn: $store.routePlannerSettings.showRouteConfidenceLabels)
            }
            RoutePanel(title: "Outdoor Planner", symbol: "figure.walk.motion", tint: .green) {
                Stepper("Preferred start \(store.routePlannerSettings.preferredOutdoorStartHour):00", value: $store.routePlannerSettings.preferredOutdoorStartHour, in: 0...23)
                Stepper("Preferred end \(store.routePlannerSettings.preferredOutdoorEndHour):00", value: $store.routePlannerSettings.preferredOutdoorEndHour, in: 0...23)
                Toggle("Avoid rain", isOn: $store.routePlannerSettings.avoidRain)
                Toggle("Avoid snow", isOn: $store.routePlannerSettings.avoidSnow)
                Toggle("Avoid high wind", isOn: $store.routePlannerSettings.avoidHighWind)
                Toggle("Avoid poor AQI", isOn: $store.routePlannerSettings.avoidPoorAQI)
                Toggle("Avoid high UV", isOn: $store.routePlannerSettings.avoidHighUV)
            }
            RoutePanel(title: "Driving And Trip", symbol: "car.fill", tint: .orange) {
                RouteSlider(title: "Driving sensitivity", value: $store.routePlannerSettings.drivingRiskSensitivity, range: 0.5...2.0, suffix: "x")
                Toggle("Avoid heavy rain driving", isOn: $store.routePlannerSettings.avoidHeavyRainDriving)
                Toggle("Avoid snow/ice driving", isOn: $store.routePlannerSettings.avoidSnowIceDriving)
                Toggle("Avoid low visibility driving", isOn: $store.routePlannerSettings.avoidLowVisibilityDriving)
                Toggle("Packing suggestions", isOn: $store.routePlannerSettings.packingSuggestionsEnabled)
                Toggle("Destination alert notifications", isOn: $store.routePlannerSettings.destinationAlertNotificationsEnabled)
                Toggle("Trip confidence warnings", isOn: $store.routePlannerSettings.tripForecastConfidenceWarningsEnabled)
                Stepper("Trip reminder \(store.routePlannerSettings.tripReminderHours)h before", value: $store.routePlannerSettings.tripReminderHours, in: 1...168)
            }
            Button("Save Route And Outdoor Settings") { store.saveRoutePlannerSettings() }
                .buttonStyle(.borderedProminent)
        }
    }
}

private struct ActivityPlanHero: View {
    let plan: OutdoorActivityPlan

    var body: some View {
        RoutePanel(tint: routeTint(plan.hourlyScores.map(\.overallScore).max() ?? 0)) {
            HStack(spacing: 18) {
                RouteScoreRing(score: plan.hourlyScores.map(\.overallScore).max() ?? 0, tint: routeTint(plan.hourlyScores.map(\.overallScore).max() ?? 0), size: 104)
                VStack(alignment: .leading, spacing: 8) {
                    Text(plan.activityType.title)
                        .font(.largeTitle.weight(.bold))
                    RouteMetric(label: "Best", value: routeWindow(plan.bestWindowStart, plan.bestWindowEnd))
                    RouteMetric(label: "Avoid", value: routeWindow(plan.worstWindowStart, plan.worstWindowEnd))
                    Text(plan.recommendation)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }
}

private struct ActivityScoreRow: View {
    let score: ActivityHourlyScore

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                Text(WeatherFormatters.shortTime(score.hour))
                    .font(.headline.monospacedDigit())
                Text(score.label)
                    .foregroundStyle(.secondary)
                Spacer()
                Text("\(score.overallScore)")
                    .font(.headline.monospacedDigit())
            }
            RouteScoreBar(score: score.overallScore, tint: routeTint(score.overallScore))
            Text(score.explanation)
                .font(.caption)
                .foregroundStyle(.secondary)
            HStack(spacing: 6) {
                RouteBadge(text: "Temp \(score.temperatureScore)", tint: routeTint(score.temperatureScore))
                RouteBadge(text: "Rain \(score.precipitationScore)", tint: routeTint(score.precipitationScore))
                RouteBadge(text: "Wind \(score.windScore)", tint: routeTint(score.windScore))
                RouteBadge(text: score.aqiScore.map { "AQI \($0)" } ?? "AQI unavailable", tint: score.aqiScore.map(routeTint) ?? .orange)
            }
        }
        .padding(10)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
    }
}

private struct CheckpointSummary: View {
    let checkpoint: RouteWeatherCheckpoint

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text(checkpoint.displayName)
                        .font(.headline)
                    Text("ETA \(WeatherFormatters.shortTime(checkpoint.eta))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                RouteBadge(text: checkpoint.riskLabel, tint: routeTint(checkpoint.riskScore))
            }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), spacing: 8)], spacing: 8) {
                RouteMetric(label: "Temp", value: WeatherFormatters.temperature(checkpoint.temperature))
                RouteMetric(label: "Feels", value: WeatherFormatters.temperature(checkpoint.feelsLike))
                RouteMetric(label: "Condition", value: checkpoint.condition)
                RouteMetric(label: "Rain/snow", value: WeatherFormatters.percent(checkpoint.precipitationProbability))
                RouteMetric(label: "Wind", value: WeatherFormatters.wind(checkpoint.windSpeed))
                RouteMetric(label: "Gusts", value: WeatherFormatters.wind(checkpoint.windGust))
                RouteMetric(label: "AQI", value: checkpoint.aqi.map(String.init) ?? "Unavailable")
                RouteMetric(label: "Alerts", value: "\(checkpoint.activeAlertCount)")
            }
        }
    }
}

private struct RoutePageShell<Content: View>: View {
    let title: String
    let subtitle: String
    let symbol: String
    let content: Content

    init(title: String, subtitle: String, symbol: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.subtitle = subtitle
        self.symbol = symbol
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 12) {
                Image(systemName: symbol)
                    .font(.title2)
                    .foregroundStyle(Color.accentColor)
                    .frame(width: 38, height: 38)
                    .background(Color.accentColor.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.largeTitle.weight(.bold))
                    Text(subtitle)
                        .foregroundStyle(.secondary)
                }
            }
            content
        }
    }
}

private struct RoutePanel<Content: View>: View {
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
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(tint.opacity(0.18)))
    }
}

private struct RouteMetric: View {
    let label: String
    let value: String

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(label)
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .font(.callout.weight(.semibold))
                .multilineTextAlignment(.trailing)
        }
    }
}

private struct RouteFactor: View {
    let label: String
    let score: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text(label)
                Spacer()
                Text("\(score)")
                    .font(.caption.monospacedDigit().weight(.semibold))
            }
            RouteScoreBar(score: score, tint: routeTint(score))
        }
    }
}

private struct RouteScoreRing: View {
    let score: Int
    let tint: Color
    let size: CGFloat

    var body: some View {
        ZStack {
            Circle().stroke(tint.opacity(0.18), lineWidth: 12)
            Circle()
                .trim(from: 0, to: CGFloat(min(max(score, 0), 100)) / 100)
                .stroke(tint, style: StrokeStyle(lineWidth: 12, lineCap: .round))
                .rotationEffect(.degrees(-90))
            VStack(spacing: 2) {
                Text("\(score)")
                    .font(.title.weight(.bold))
                Text(RouteWeatherRiskLabel.label(for: score).rawValue)
                    .font(.caption2.weight(.semibold))
                    .multilineTextAlignment(.center)
            }
        }
        .frame(width: size, height: size)
    }
}

private struct RouteScoreBar: View {
    let score: Int
    let tint: Color

    var body: some View {
        GeometryReader { geometry in
            RoundedRectangle(cornerRadius: 4)
                .fill(tint.opacity(0.14))
                .overlay(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 4)
                        .fill(tint)
                        .frame(width: geometry.size.width * CGFloat(min(max(score, 0), 100)) / 100)
                }
        }
        .frame(height: 8)
    }
}

private struct RouteBadge: View {
    let text: String
    let tint: Color

    var body: some View {
        Text(text)
            .font(.caption.weight(.semibold))
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(tint.opacity(0.15), in: Capsule())
            .foregroundStyle(tint)
    }
}

private struct RouteBulletList: View {
    let items: [String]

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(items, id: \.self) { item in
                Label(item, systemImage: "checkmark.circle.fill")
                    .foregroundStyle(.secondary)
            }
        }
    }
}

private struct RouteEmptyState: View {
    let message: String

    init(_ message: String) {
        self.message = message
    }

    var body: some View {
        Text(message)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct RouteSlider: View {
    let title: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    let suffix: String

    var body: some View {
        HStack {
            Text(title)
                .frame(width: 150, alignment: .leading)
            Slider(value: $value, in: range)
            Text("\(String(format: "%.1f", value)) \(suffix)")
                .font(.caption.monospacedDigit())
                .frame(width: 76, alignment: .trailing)
        }
    }
}

private func routeTint(_ score: Int) -> Color {
    switch RouteWeatherRiskLabel.label(for: score) {
    case .clear: .green
    case .watch: .yellow
    case .caution: .orange
    case .highRisk: .red
    case .dangerous: .purple
    }
}

private func readinessTint(_ label: String) -> Color {
    switch label {
    case "Dangerous": .purple
    case "High Risk": .red
    case "Caution": .orange
    case "Watch": .yellow
    default: .green
    }
}

private func durationText(_ duration: TimeInterval) -> String {
    let minutes = Int(duration / 60)
    if minutes < 60 { return "\(minutes)m" }
    return "\(minutes / 60)h \(minutes % 60)m"
}

private func routeWindow(_ start: Date?, _ end: Date?) -> String {
    guard let start else { return "Unavailable" }
    return "\(WeatherFormatters.shortTime(start))-\(WeatherFormatters.shortTime(end))"
}
