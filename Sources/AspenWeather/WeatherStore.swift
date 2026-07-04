import Foundation
import UserNotifications

@MainActor
final class WeatherStore: ObservableObject {
    @Published var selectedSection: WeatherSection = .today
    @Published var savedLocations: [WeatherLocation] = []
    @Published var selectedLocation: WeatherLocation?
    @Published var snapshot: WeatherSnapshot?
    @Published var phase: LoadPhase = .idle
    @Published var searchQuery = ""
    @Published var searchResults: [LocationSearchResult] = []
    @Published var isSearching = false
    @Published var lastError: String?
    @Published var providerStatuses: [ProviderStatus] = []
    @Published var selectedCalendarDate = Date()
    @Published var autoRefreshEnabled = true
    @Published var severeNotificationPromptsEnabled = false
    @Published var refreshMinutes: Double = 15
    @Published var prefersCompactRows = false
    @Published var forecastChanges: [ForecastChange] = []
    @Published var recentForecastSnapshots: [WeatherSnapshot] = []
    @Published var smartNotificationRules: [SmartNotificationRule] = SmartNotificationEngine.defaultRules()
    @Published var notificationHistory: [SmartNotificationHistoryItem] = []
    @Published var lastNotificationCandidates: [SmartNotificationCandidate] = []
    @Published var smartNotificationDeliveryEnabled = false
    @Published var weatherBriefingEnabled = true
    @Published var morningBriefingTime = "07:00"
    @Published var eveningBriefingTime = "18:00"
    @Published var trackForecastChangesEnabled = true
    @Published var keepForecastSnapshotsEnabled = true
    @Published var confidenceScoringEnabled = true
    @Published var sourceComparisonEnabled = true
    @Published var dogWalkPlanningEnabled = true
    @Published var outdoorWorkPlanningEnabled = true
    @Published var exercisePlanningEnabled = true
    @Published var drivingPlanningEnabled = true
    @Published var customActivityPlanningEnabled = false
    @Published var preferredOutdoorLowF = 45.0
    @Published var preferredOutdoorHighF = 82.0
    @Published var maximumComfortableHeatIndexF = 92.0
    @Published var minimumComfortableWindChillF = 15.0
    @Published var maximumComfortableWindMph = 28.0
    @Published var maximumAcceptableAQI = 100.0
    @Published var avoidRainInPlanning = true
    @Published var avoidSnowInPlanning = true
    @Published var avoidHighUVInPlanning = true
    @Published var radarSettings = RadarSettings.standard
    @Published var radarLayers: [RadarLayer] = MapLayerManager.defaultLayers()
    @Published var selectedRadarFrameID: String?
    @Published var isRadarPlaying = false
    @Published var alertPolygons: [MapAlertPolygon] = []
    @Published var radarMotionEstimate: RadarMotionEstimate?
    @Published var savedLocationRisks: [SavedLocationRisk] = []
    @Published var radarTimelineEvents: [RadarTimelineEvent] = []
    @Published var radarProviderError: String?
    @Published var selectedRadarRiskLocationID: String?
    @Published var desktopPresenceSettings = DesktopPresenceSettings.standard
    @Published var menuBarWeatherState = MenuBarWeatherState.empty
    @Published var widgetSnapshots: [WeatherWidgetSnapshot] = []
    @Published var weatherSceneState = WeatherSceneState.unavailable
    @Published var weatherReplayEvents: [WeatherReplayEvent] = []
    @Published var selectedWeatherReplayEventID: String?
    @Published var weatherJournalEntries: [WeatherJournalEntry] = []
    @Published var weatherJournalSearchQuery = ""
    @Published var weatherJournalFilters = WeatherJournalFilters()
    @Published var quickGlanceState = QuickGlanceState.empty
    @Published var lastJournalExportURL: URL?
    @Published var routePlannerSettings = RouteOutdoorPlannerSettings.standard
    @Published var routeWeatherPlan: RouteWeatherPlan?
    @Published var savedRoutePlans: [RouteWeatherPlan] = []
    @Published var selectedSavedRouteID: String?
    @Published var drivingWeatherRisk: DrivingWeatherRisk?
    @Published var outdoorActivityPlans: [OutdoorActivityPlan] = []
    @Published var selectedOutdoorActivity: OutdoorActivityKind = .dogWalk
    @Published var dogWalkProfiles: [DogWalkProfile] = [.standard]
    @Published var selectedDogWalkProfileID: String = DogWalkProfile.standard.id
    @Published var dogWalkRecommendation: DogWalkRecommendation?
    @Published var exerciseWeatherPlan: OutdoorActivityPlan?
    @Published var errandWeatherPlan: OutdoorActivityPlan?
    @Published var tripWeatherPlan: TripWeatherPlan?
    @Published var weatherReadinessChecklists: [WeatherReadinessChecklist] = []
    @Published var weatherCopilotQuestionText = ""
    @Published var weatherCopilotCurrentQuestion: WeatherCopilotQuestion?
    @Published var weatherCopilotCurrentAnswer: WeatherCopilotAnswer?
    @Published var weatherCopilotEvidence: [WeatherCopilotEvidence] = []
    @Published var weatherCopilotSuggestions: [WeatherCopilotSuggestion] = WeatherCopilotEngine.defaultSuggestions()
    @Published var weatherCopilotHistory: [WeatherCopilotHistoryItem] = []
    @Published var weatherCopilotErrorMessage: String?

    private let openMeteo = OpenMeteoClient()
    private let nws = NWSClient()
    private let rainViewer = RainViewerClient()
    private let alertPolygonService = AlertPolygonService()
    private let providers = WeatherProviderManager()
    private var hasStarted = false

    var current: CurrentWeather? { snapshot?.current }
    var hourly: [HourlyForecast] { snapshot?.hourly ?? [] }
    var daily: [DailyForecast] { snapshot?.daily ?? [] }
    var alerts: [WeatherAlert] { snapshot?.alerts ?? [] }
    var radarFrames: [RadarFrame] { snapshot?.radarFrames ?? [] }
    var precipitationRecords: [PrecipitationRecord] { snapshot?.precipitationRecords ?? [] }

    var aqiReading: AQIReading {
        snapshot?.aqi ?? AQIReading(
            value: nil,
            category: "Unavailable",
            pm25: nil,
            pm10: nil,
            ozone: nil,
            recommendation: "AQI is not shown until AIRNOW_API_KEY is configured. No air-quality values are invented.",
            source: "AirNow",
            quality: .unavailable
        )
    }

    var weatherMemorySummary: WeatherMemorySummary? {
        guard let locationId = (selectedLocation ?? snapshot?.location)?.id else { return nil }
        return PrecipitationHistoryService.summary(records: precipitationRecords, locationId: locationId)
    }

    var precipitationEvents: [PrecipitationEvent] {
        PrecipitationHistoryService.events(records: precipitationRecords)
    }

    var feelsLikeBreakdown: FeelsLikeBreakdown? {
        guard let current, let locationId = (selectedLocation ?? snapshot?.location)?.id else { return nil }
        return FeelsLikeEngine.breakdown(current: current, hourly: hourly, alerts: alerts, locationId: locationId, aqi: snapshot?.aqi)
    }

    var feelsLikeTimeline: [FeelsLikeTimelinePoint] {
        FeelsLikeEngine.timeline(hourly: hourly)
    }

    var threatScore: WeatherThreatScore {
        WeatherThreatEngine.score(current: current, alerts: alerts, memory: weatherMemorySummary, aqi: snapshot?.aqi)
    }

    var forecastConfidence: ForecastConfidence? {
        guard confidenceScoringEnabled else { return nil }
        return ForecastConfidenceEngine.confidence(
            snapshot: snapshot,
            previousSnapshots: recentForecastSnapshots,
            changes: forecastChanges,
            providerStatuses: providerStatuses
        )
    }

    var hourlyPlanningScores: [HourlyPlanningScore] {
        PlanningRecommendationEngine.hourlyScores(snapshot: snapshot, alerts: alerts, aqi: snapshot?.aqi, preferences: planningPreferences)
    }

    var planningWindows: [PlanningWindow] {
        PlanningRecommendationEngine.recommendations(snapshot: snapshot, alerts: alerts, aqi: snapshot?.aqi, preferences: planningPreferences)
            .filter { window in
                switch window.activityType {
                case .dogWalk: return dogWalkPlanningEnabled
                case .outdoorWork: return outdoorWorkPlanningEnabled
                case .exercise: return exercisePlanningEnabled
                case .driving: return drivingPlanningEnabled
                case .custom: return customActivityPlanningEnabled
                default: return true
                }
            }
    }

    var weatherTimelineEvents: [WeatherTimelineEvent] {
        WeatherTimelineBuilder.build(snapshot: snapshot, planningWindows: planningWindows, aqi: snapshot?.aqi)
    }

    var weatherBriefing: WeatherBriefing? {
        guard weatherBriefingEnabled else { return nil }
        return WeatherBriefingEngine.briefing(
            snapshot: snapshot,
            memory: weatherMemorySummary,
            changes: forecastChanges,
            confidence: forecastConfidence,
            planningWindows: planningWindows,
            timeline: weatherTimelineEvents,
            isCached: snapshot?.isCached ?? false
        )
    }

    var smartNotificationStatus: SmartNotificationStatus {
        SmartNotificationEngine.status(
            rules: smartNotificationRules,
            history: notificationHistory,
            candidates: lastNotificationCandidates,
            deliveryEnabled: smartNotificationDeliveryEnabled
        )
    }

    var planningPreferences: PlanningPreferences {
        PlanningPreferences(
            preferredOutdoorLowF: preferredOutdoorLowF,
            preferredOutdoorHighF: preferredOutdoorHighF,
            maximumComfortableHeatIndexF: maximumComfortableHeatIndexF,
            minimumComfortableWindChillF: minimumComfortableWindChillF,
            maximumComfortableWindMph: maximumComfortableWindMph,
            maximumAcceptableAQI: maximumAcceptableAQI,
            avoidRain: avoidRainInPlanning,
            avoidSnow: avoidSnowInPlanning,
            avoidHighUV: avoidHighUVInPlanning
        )
    }

    var climateComparison: ClimateComparison {
        if weatherMemorySummary == nil {
            return ClimateComparison(
                title: "Climate comparison unavailable",
                detail: "Load a location before comparing recent weather against history.",
                quality: .unavailable,
                source: "Local cache"
            )
        }
        return ClimateComparison(
            title: "NOAA climate normals not connected",
            detail: "Recent rain and snow memory is available from the loaded Open-Meteo daily record, but NOAA climate normals are not configured in this standalone target yet.",
            quality: .unavailable,
            source: "NOAA Climate provider status"
        )
    }

    var cacheStatusText: String {
        guard let snapshot else { return "No cached weather snapshot loaded." }
        let label = snapshot.isCached ? "Cached snapshot" : "Live snapshot"
        return "\(label), fetched \(WeatherFormatters.age(snapshot.fetchedAt))."
    }

    var primaryLocationName: String {
        (selectedLocation ?? snapshot?.location)?.displayName ?? "No location selected"
    }

    var canRefresh: Bool {
        if case .loading = phase { return false }
        return selectedLocation != nil
    }

    var radarLoopFrames: [RadarFrame] {
        RadarAnimationEngine.frames(radarFrames, range: radarSettings.defaultLoopDuration)
    }

    var selectedRadarFrame: RadarFrame? {
        if let selectedRadarFrameID, let frame = radarLoopFrames.first(where: { $0.id == selectedRadarFrameID }) {
            return frame
        }
        return radarLoopFrames.last
    }

    var radarLayerEnabled: Bool {
        radarLayers.first(where: { $0.type == .radar })?.isEnabled == true
    }

    var alertLayerEnabled: Bool {
        radarSettings.showAlertPolygons && radarLayers.first(where: { $0.type == .alerts })?.isEnabled == true
    }

    var savedLocationsLayerEnabled: Bool {
        radarSettings.showSavedLocationsOnRadar && radarLayers.first(where: { $0.type == .savedLocations })?.isEnabled == true
    }

    var currentLocationLayerEnabled: Bool {
        radarSettings.showCurrentLocation && radarLayers.first(where: { $0.type == .currentLocation })?.isEnabled == true
    }

    var selectedWeatherReplayEvent: WeatherReplayEvent? {
        if let selectedWeatherReplayEventID,
           let event = weatherReplayEvents.first(where: { $0.id == selectedWeatherReplayEventID }) {
            return event
        }
        return weatherReplayEvents.first
    }

    var filteredWeatherJournalEntries: [WeatherJournalEntry] {
        WeatherJournalService.filter(weatherJournalEntries, query: weatherJournalSearchQuery, filters: weatherJournalFilters)
    }

    var selectedDogWalkProfile: DogWalkProfile {
        dogWalkProfiles.first { $0.id == selectedDogWalkProfileID } ?? dogWalkProfiles.first ?? .standard
    }

    var selectedOutdoorActivityPlan: OutdoorActivityPlan? {
        outdoorActivityPlans.first { $0.activityType == selectedOutdoorActivity }
    }

    var highestRiskSavedRoute: RouteWeatherPlan? {
        savedRoutePlans.max { $0.riskScore < $1.riskScore }
    }

    var weatherCopilotContext: WeatherCopilotContext {
        WeatherCopilotContext(
            snapshot: snapshot,
            selectedLocation: selectedLocation,
            memory: weatherMemorySummary,
            feelsLike: feelsLikeBreakdown,
            briefing: weatherBriefing,
            forecastConfidence: forecastConfidence,
            forecastChanges: forecastChanges,
            planningWindows: planningWindows,
            radarMotion: radarMotionEstimate,
            providerStatuses: providerStatuses,
            climateComparison: climateComparison,
            routePlan: routeWeatherPlan,
            drivingRisk: drivingWeatherRisk,
            dogWalk: dogWalkRecommendation,
            tripPlan: tripWeatherPlan,
            readiness: weatherReadinessChecklists,
            replayEvents: weatherReplayEvents,
            journalEntries: weatherJournalEntries
        )
    }

    func start() async {
        guard !hasStarted else { return }
        hasStarted = true

        savedLocations = WeatherCacheService.loadLocations()
        if let cached = WeatherCacheService.loadSnapshot() {
            snapshot = cached
            selectedLocation = cached.location
            if !savedLocations.contains(where: { $0.id == cached.location.id }) {
                savedLocations.insert(cached.location, at: 0)
                WeatherCacheService.saveLocations(savedLocations)
            }
            phase = .offlineCached("Showing the last cached weather snapshot while live data loads.")
        } else {
            selectedLocation = savedLocations.first(where: \.isHome) ?? savedLocations.first
            phase = selectedLocation == nil ? .empty("Add a saved location to load live weather.") : .idle
        }
        radarSettings = RadarCacheService.loadSettings()
        radarLayers = RadarCacheService.loadLayers()
        desktopPresenceSettings = DesktopPresenceSettingsStore.load()
        weatherJournalEntries = WeatherJournalService.loadEntries()
        widgetSnapshots = WeatherWidgetSnapshotProvider.loadCachedSnapshots()
        routePlannerSettings = RoutePlannerSettingsStore.load()
        savedRoutePlans = SavedRouteStore.loadRoutes()
        weatherCopilotHistory = WeatherCopilotHistoryStore.load()
        if snapshot?.radarFrames.isEmpty ?? true {
            let cachedFrames = RadarCacheService.loadFrames()
            if !cachedFrames.isEmpty {
                snapshot?.radarFrames = cachedFrames
            }
        }
        updateProviderStatuses()
        loadForecastIntelligenceState()
        rebuildRadarIntelligence()
        rebuildDesktopPresence()
        rebuildRouteOutdoorPlanning()

        if selectedLocation != nil {
            await refresh(reason: "startup")
        }
    }

    func refresh(reason: String = "manual") async {
        guard let location = selectedLocation else {
            phase = .empty("Add a saved location to load live weather.")
            updateProviderStatuses()
            return
        }

        phase = .loading
        lastError = nil
        updateProviderStatuses()

        do {
            let previous = ForecastSnapshotStore.loadRecentSnapshots(locationId: location.id, limit: 1).first ?? snapshot
            var next = try await openMeteo.fetchSnapshot(for: location)
            next.alerts = (try? await nws.fetchAlerts(for: location)) ?? []
            do {
                next.radarFrames = try await rainViewer.fetchFrames()
                radarProviderError = nil
                if radarSettings.cacheRadarFrames {
                    RadarCacheService.saveFrames(next.radarFrames)
                }
            } catch {
                radarProviderError = error.localizedDescription
                let cachedFrames = RadarCacheService.loadFrames()
                next.radarFrames = cachedFrames
            }
            do {
                alertPolygons = try await alertPolygonService.fetchPolygons(for: location, savedLocations: savedLocations)
            } catch {
                alertPolygons = []
            }
            next.aqi = nil
            next.isCached = false
            let changes = trackForecastChangesEnabled ? ForecastChangeTracker.compare(previous: previous, current: next) : []
            snapshot = next
            selectedLocation = next.location
            phase = .loaded
            WeatherCacheService.save(snapshot: next)
            if keepForecastSnapshotsEnabled {
                ForecastSnapshotStore.saveSnapshot(next)
            }
            ForecastSnapshotStore.saveChanges(changes, locationId: next.location.id)
            saveLocationsIfNeeded(including: next.location)
            loadForecastIntelligenceState(for: next.location.id)
            updateRadarLayersAfterRefresh()
            rebuildRadarIntelligence()
            rebuildDesktopPresence()
            rebuildRouteOutdoorPlanning()
            evaluateSmartNotifications(recordDelivery: smartNotificationDeliveryEnabled)
        } catch {
            lastError = error.localizedDescription
            if let cached = WeatherCacheService.loadSnapshot() {
                snapshot = cached
                selectedLocation = cached.location
                phase = .offlineCached("Live refresh failed. Showing cached data from \(WeatherFormatters.age(cached.fetchedAt)).")
                loadForecastIntelligenceState(for: cached.location.id)
                if cached.radarFrames.isEmpty {
                    snapshot?.radarFrames = RadarCacheService.loadFrames()
                }
                rebuildRadarIntelligence()
                rebuildDesktopPresence()
                rebuildRouteOutdoorPlanning()
                evaluateSmartNotifications(recordDelivery: false)
            } else {
                phase = .failed(error.localizedDescription)
            }
        }

        updateProviderStatuses()
    }

    func searchLocations() async {
        let query = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard query.count >= 2 else {
            searchResults = []
            return
        }
        isSearching = true
        defer { isSearching = false }
        do {
            searchResults = try await openMeteo.searchLocations(query: query)
            lastError = nil
        } catch {
            searchResults = []
            lastError = error.localizedDescription
        }
        updateProviderStatuses()
    }

    func addLocation(_ result: LocationSearchResult) async {
        var location = result.location
        if savedLocations.isEmpty {
            location.isHome = true
        }
        if !savedLocations.contains(where: { $0.id == location.id }) {
            savedLocations.append(location)
        }
        selectedLocation = location
        selectedSection = .today
        WeatherCacheService.saveLocations(savedLocations)
        await refresh(reason: "add-location")
    }

    func selectLocation(_ location: WeatherLocation) async {
        selectedLocation = location
        selectedSection = .today
        await refresh(reason: "select-location")
    }

    func removeLocation(_ location: WeatherLocation) {
        savedLocations.removeAll { $0.id == location.id }
        WeatherCacheService.saveLocations(savedLocations)
        rebuildRadarIntelligence()
        rebuildDesktopPresence()
        rebuildRouteOutdoorPlanning()
        if selectedLocation?.id == location.id {
            selectedLocation = savedLocations.first(where: \.isHome) ?? savedLocations.first
            if selectedLocation == nil {
                snapshot = nil
                phase = .empty("Add a saved location to load live weather.")
            }
        }
        updateProviderStatuses()
    }

    func setHome(_ location: WeatherLocation) {
        savedLocations = savedLocations.map { item in
            var next = item
            next.isHome = item.id == location.id
            return next
        }
        if selectedLocation?.id == location.id {
            selectedLocation?.isHome = true
        }
        WeatherCacheService.saveLocations(savedLocations)
    }

    func saveNotificationRules() {
        smartNotificationRules = smartNotificationRules.map { rule in
            var next = rule
            next.updatedAt = Date()
            return next
        }
        ForecastSnapshotStore.saveRules(smartNotificationRules)
        evaluateSmartNotifications(recordDelivery: false)
    }

    func resetNotificationRules() {
        smartNotificationRules = SmartNotificationEngine.defaultRules()
        ForecastSnapshotStore.saveRules(smartNotificationRules)
        evaluateSmartNotifications(recordDelivery: false)
    }

    func clearForecastHistory() {
        ForecastSnapshotStore.clearForecastHistory(locationId: selectedLocation?.id)
        loadForecastIntelligenceState()
    }

    func clearNotificationHistory() {
        notificationHistory = []
        if let id = selectedLocation?.id {
            ForecastSnapshotStore.saveNotificationHistory([], locationId: id)
        }
        evaluateSmartNotifications(recordDelivery: false)
    }

    func requestNotificationPermissionAndEnable() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
            Task { @MainActor in
                self.smartNotificationDeliveryEnabled = granted
                self.evaluateSmartNotifications(recordDelivery: granted)
            }
        }
    }

    func selectRadarFrame(_ frame: RadarFrame) {
        selectedRadarFrameID = frame.id
    }

    func stepRadarForward() {
        selectedRadarFrameID = RadarAnimationEngine.nextFrameID(current: selectedRadarFrame?.id, frames: radarLoopFrames)
    }

    func stepRadarBackward() {
        selectedRadarFrameID = RadarAnimationEngine.previousFrameID(current: selectedRadarFrame?.id, frames: radarLoopFrames)
    }

    func saveRadarSettings() {
        RadarCacheService.saveSettings(radarSettings)
        RadarCacheService.saveLayers(radarLayers)
        rebuildRadarIntelligence()
    }

    func resetRadarLayers() {
        radarLayers = MapLayerManager.defaultLayers()
        RadarCacheService.saveLayers(radarLayers)
        rebuildRadarIntelligence()
    }

    func openFullForecast(for locationId: String) {
        guard let location = savedLocations.first(where: { $0.id == locationId }) else { return }
        Task { await selectLocation(location) }
    }

    func route(_ destination: WeatherDeepLinkDestination) {
        WeatherDeepLinkRouter.route(destination, store: self)
    }

    func saveDesktopPresenceSettings() {
        DesktopPresenceSettingsStore.save(desktopPresenceSettings)
        rebuildDesktopPresence()
    }

    func exportJournal(format: String) {
        lastJournalExportURL = WeatherJournalService.export(entries: filteredWeatherJournalEntries, format: format)
    }

    func saveRoutePlannerSettings() {
        RoutePlannerSettingsStore.save(routePlannerSettings)
        rebuildRouteOutdoorPlanning()
    }

    func saveCurrentRoute() {
        guard let plan = routeWeatherPlan else { return }
        saveRoutePlan(plan)
    }

    func saveRoutePlan(_ plan: RouteWeatherPlan) {
        var plan = plan
        plan.isFavorite = true
        plan.updatedAt = Date()
        if let index = savedRoutePlans.firstIndex(where: { $0.id == plan.id }) {
            savedRoutePlans[index] = plan
        } else {
            savedRoutePlans.append(plan)
        }
        selectedSavedRouteID = plan.id
        SavedRouteStore.saveRoutes(savedRoutePlans)
        rebuildRouteOutdoorPlanning()
    }

    func deleteSavedRoute(_ route: RouteWeatherPlan) {
        savedRoutePlans.removeAll { $0.id == route.id }
        if selectedSavedRouteID == route.id {
            selectedSavedRouteID = savedRoutePlans.first?.id
        }
        SavedRouteStore.saveRoutes(savedRoutePlans)
        rebuildRouteOutdoorPlanning()
    }

    func toggleFavoriteRoute(_ route: RouteWeatherPlan) {
        guard let index = savedRoutePlans.firstIndex(where: { $0.id == route.id }) else { return }
        savedRoutePlans[index].isFavorite.toggle()
        savedRoutePlans[index].updatedAt = Date()
        SavedRouteStore.saveRoutes(savedRoutePlans)
    }

    func saveDogWalkProfile(_ profile: DogWalkProfile) {
        var profile = profile
        profile.updatedAt = Date()
        if let index = dogWalkProfiles.firstIndex(where: { $0.id == profile.id }) {
            dogWalkProfiles[index] = profile
        } else {
            dogWalkProfiles.append(profile)
        }
        selectedDogWalkProfileID = profile.id
        rebuildRouteOutdoorPlanning()
    }

    func askWeatherCopilot(_ text: String? = nil) {
        let prompt = (text ?? weatherCopilotQuestionText).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !prompt.isEmpty else {
            weatherCopilotErrorMessage = "Ask a weather question first."
            return
        }
        let result = WeatherCopilotEngine.answer(question: prompt, context: weatherCopilotContext)
        weatherCopilotCurrentQuestion = result.question
        weatherCopilotCurrentAnswer = result.answer
        weatherCopilotEvidence = result.evidence
        weatherCopilotErrorMessage = nil
        weatherCopilotQuestionText = ""
        let historyItem = WeatherCopilotHistoryItem(id: result.answer.id, question: result.question, answer: result.answer, evidence: result.evidence)
        weatherCopilotHistory = ([historyItem] + weatherCopilotHistory).prefix(80).map { $0 }
        WeatherCopilotHistoryStore.save(weatherCopilotHistory)
    }

    func askWeatherCopilot(_ suggestion: WeatherCopilotSuggestion) {
        selectedSection = .weatherCopilot
        askWeatherCopilot(suggestion.prompt)
    }

    func explainNotificationInCopilot(_ type: SmartNotificationType) {
        selectedSection = .weatherCopilot
        askWeatherCopilot(type.weatherCopilotPrompt)
    }

    func openCopilotAction(_ action: WeatherCopilotRelatedAction) {
        route(action.destination)
    }

    func clearWeatherCopilotHistory() {
        weatherCopilotHistory = []
        WeatherCopilotHistoryStore.clear()
    }

    func restoreWeatherCopilotHistory(_ item: WeatherCopilotHistoryItem) {
        selectedSection = .weatherCopilot
        weatherCopilotCurrentQuestion = item.question
        weatherCopilotCurrentAnswer = item.answer
        weatherCopilotEvidence = item.evidence
        weatherCopilotErrorMessage = nil
    }

    private func saveLocationsIfNeeded(including location: WeatherLocation) {
        guard !savedLocations.contains(where: { $0.id == location.id }) else { return }
        var location = location
        location.isHome = savedLocations.isEmpty
        savedLocations.append(location)
        WeatherCacheService.saveLocations(savedLocations)
    }

    private func updateProviderStatuses() {
        providerStatuses = providers.statuses(
            snapshot: snapshot,
            lastError: lastError,
            airNowKey: ProcessInfo.processInfo.environment["AIRNOW_API_KEY"]
        )
    }

    private func updateRadarLayersAfterRefresh() {
        let now = Date()
        radarLayers = radarLayers.map { layer in
            var next = layer
            switch layer.type {
            case .radar:
                next.lastUpdated = snapshot?.radarFrames.last?.timestamp
                next.errorMessage = radarProviderError
            case .alerts:
                next.lastUpdated = now
                next.errorMessage = alertPolygons.isEmpty && !alerts.isEmpty ? "Some active alerts did not include polygon geometry. Showing alert-card fallback." : nil
            case .savedLocations, .currentLocation:
                next.lastUpdated = now
            default:
                break
            }
            return next
        }
        RadarCacheService.saveLayers(radarLayers)
        RadarCacheService.clearOldMetadata()
    }

    private func rebuildRadarIntelligence() {
        if selectedRadarFrameID == nil || !(radarLoopFrames.contains { $0.id == selectedRadarFrameID }) {
            selectedRadarFrameID = radarLoopFrames.last?.id
        }
        radarMotionEstimate = RadarMotionEstimator.estimate(
            location: selectedLocation ?? snapshot?.location,
            frames: radarFrames,
            hourly: hourly,
            settings: radarSettings
        )
        savedLocationRisks = SavedLocationRiskEngine.risks(
            savedLocations: savedLocations,
            selectedLocation: selectedLocation,
            snapshot: snapshot,
            alertPolygons: alertPolygons,
            threatScore: threatScore,
            feelsLike: feelsLikeBreakdown,
            aqi: snapshot?.aqi,
            radarMotion: radarMotionEstimate
        )
        radarTimelineEvents = RadarTimelineBuilder.events(
            frames: radarFrames,
            motion: radarMotionEstimate,
            alertPolygons: alertPolygons,
            risks: savedLocationRisks
        )
    }

    private func rebuildDesktopPresence() {
        weatherSceneState = WeatherSceneEngine.scene(snapshot: snapshot, aqi: snapshot?.aqi, settings: desktopPresenceSettings)
        menuBarWeatherState = MenuBarWeatherService.state(
            snapshot: snapshot,
            memory: weatherMemorySummary,
            threat: threatScore,
            feelsLike: feelsLikeBreakdown,
            settings: desktopPresenceSettings
        )
        quickGlanceState = QuickGlanceState(
            id: "quick-\(menuBarWeatherState.id)",
            locationId: menuBarWeatherState.locationId,
            timestamp: Date(),
            currentTemperature: menuBarWeatherState.displayTemperature,
            feelsLikeTemperature: menuBarWeatherState.feelsLikeTemperature,
            condition: menuBarWeatherState.condition,
            alertCount: menuBarWeatherState.alertCount,
            rainSoon: menuBarWeatherState.rainSoon,
            snowSoon: menuBarWeatherState.snowSoon,
            comfortScore: menuBarWeatherState.comfortScore,
            threatScore: menuBarWeatherState.threatScore,
            bestWindow: planningWindows.first(where: { $0.activityType == .overall }).map { WeatherWidgetSnapshotProvider.windowTextForJournal($0) } ?? "Unavailable",
            lastUpdated: snapshot?.fetchedAt,
            isCached: snapshot?.isCached ?? true
        )
        weatherReplayEvents = WeatherReplayEngine.events(
            snapshot: snapshot,
            memory: weatherMemorySummary,
            precipitationEvents: precipitationEvents,
            radarFrames: radarFrames
        )
        if selectedWeatherReplayEventID == nil || !(weatherReplayEvents.contains { $0.id == selectedWeatherReplayEventID }) {
            selectedWeatherReplayEventID = weatherReplayEvents.first?.id
        }
        weatherJournalEntries = WeatherJournalService.updatedEntries(
            existing: weatherJournalEntries,
            snapshot: snapshot,
            briefing: weatherBriefing,
            memory: weatherMemorySummary,
            threat: threatScore,
            feelsLike: feelsLikeBreakdown,
            planningWindows: planningWindows,
            settings: desktopPresenceSettings
        )
        WeatherJournalService.saveEntries(weatherJournalEntries)
        widgetSnapshots = WeatherWidgetSnapshotProvider.snapshots(
            snapshot: snapshot,
            briefing: weatherBriefing,
            memory: weatherMemorySummary,
            feelsLike: feelsLikeBreakdown,
            bestWindow: planningWindows.first(where: { $0.activityType == .overall }),
            worstWindow: planningWindows.first(where: { $0.activityType == .worstWeather }),
            threat: threatScore,
            scene: weatherSceneState,
            radarMotion: radarMotionEstimate
        )
        WeatherWidgetSnapshotProvider.save(widgetSnapshots)
        MenuBarWeatherService.updateDockBadge(for: menuBarWeatherState, settings: desktopPresenceSettings)
    }

    private func rebuildRouteOutdoorPlanning() {
        routeWeatherPlan = RouteWeatherService.defaultPlan(
            savedLocations: savedLocations,
            selectedLocation: selectedLocation ?? snapshot?.location,
            snapshot: snapshot,
            alerts: alerts,
            aqi: snapshot?.aqi,
            settings: routePlannerSettings
        )
        drivingWeatherRisk = DrivingRiskEngine.risk(snapshot: snapshot, alerts: alerts, aqi: snapshot?.aqi, route: routeWeatherPlan, settings: routePlannerSettings)
        outdoorActivityPlans = OutdoorPlanningEngine.plans(snapshot: snapshot, alerts: alerts, aqi: snapshot?.aqi, settings: routePlannerSettings)
        dogWalkRecommendation = DogWalkWeatherEngine.recommendation(profile: selectedDogWalkProfile, snapshot: snapshot, alerts: alerts, aqi: snapshot?.aqi, settings: routePlannerSettings)
        exerciseWeatherPlan = ExerciseWeatherEngine.recommendation(snapshot: snapshot, alerts: alerts, aqi: snapshot?.aqi, settings: routePlannerSettings)
        errandWeatherPlan = OutdoorPlanningEngine.plan(activity: .errands, snapshot: snapshot, alerts: alerts, aqi: snapshot?.aqi, settings: routePlannerSettings)
        tripWeatherPlan = TripWeatherPlanner.plan(destination: routeWeatherPlan?.destinationLocation ?? selectedLocation ?? snapshot?.location, snapshot: snapshot, route: routeWeatherPlan, confidence: forecastConfidence)
        savedRoutePlans = savedRoutePlans.map { route in
            RouteWeatherService.refresh(route: route, snapshot: snapshot, alerts: alerts, aqi: snapshot?.aqi, settings: routePlannerSettings)
        }
        weatherReadinessChecklists = WeatherReadinessEngine.checklists(
            snapshot: snapshot,
            driving: drivingWeatherRisk,
            dog: dogWalkRecommendation,
            outdoorPlans: outdoorActivityPlans,
            route: routeWeatherPlan,
            aqi: snapshot?.aqi
        )
        SavedRouteStore.saveRoutes(savedRoutePlans)
    }

    private func loadForecastIntelligenceState(for locationId: String? = nil) {
        smartNotificationRules = ForecastSnapshotStore.loadRules()
        guard let id = locationId ?? selectedLocation?.id ?? snapshot?.location.id else {
            recentForecastSnapshots = []
            forecastChanges = []
            notificationHistory = []
            lastNotificationCandidates = []
            return
        }
        recentForecastSnapshots = ForecastSnapshotStore.loadRecentSnapshots(locationId: id)
        forecastChanges = ForecastSnapshotStore.loadChanges(locationId: id)
        notificationHistory = ForecastSnapshotStore.loadNotificationHistory(locationId: id)
        evaluateSmartNotifications(recordDelivery: false)
    }

    private func evaluateSmartNotifications(recordDelivery: Bool) {
        let candidates = SmartNotificationEngine.evaluate(
            snapshot: snapshot,
            briefing: weatherBriefing,
            memory: weatherMemorySummary,
            rules: smartNotificationRules,
            history: notificationHistory,
            planningWindows: planningWindows
        )
        lastNotificationCandidates = candidates
        guard recordDelivery, smartNotificationDeliveryEnabled, let locationId = selectedLocation?.id ?? snapshot?.location.id else { return }
        let newHistory = SmartNotificationEngine.historyItems(from: candidates, locationId: locationId)
        guard !newHistory.isEmpty else { return }
        notificationHistory = (newHistory + notificationHistory).sorted { $0.deliveredAt > $1.deliveredAt }
        ForecastSnapshotStore.saveNotificationHistory(notificationHistory, locationId: locationId)
        deliverLocalNotifications(newHistory)
    }

    private func deliverLocalNotifications(_ items: [SmartNotificationHistoryItem]) {
        let center = UNUserNotificationCenter.current()
        for item in items.prefix(6) {
            let content = UNMutableNotificationContent()
            content.title = item.title
            content.body = item.message
            content.sound = .default
            content.userInfo = [
                "deepLink": item.deepLinkDestination?.rawValue ?? WeatherDeepLinkDestination.weatherCopilot.rawValue,
                "copilotPrompt": item.copilotPrompt ?? item.type.weatherCopilotPrompt
            ]
            let request = UNNotificationRequest(identifier: item.id, content: content, trigger: nil)
            center.add(request)
        }
    }
}
