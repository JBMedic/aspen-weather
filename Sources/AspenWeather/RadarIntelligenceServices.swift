import CoreLocation
import Foundation

protocol RadarProvider {
    var id: String { get }
    var displayName: String { get }
    var attribution: String { get }
    func fetchFrames() async throws -> [RadarFrame]
}

struct RainViewerRadarProvider: RadarProvider {
    let id = "rainviewer"
    let displayName = "RainViewer"
    let attribution = "RainViewer radar tiles"

    func fetchFrames() async throws -> [RadarFrame] {
        try await RainViewerClient().fetchFrames()
    }
}

struct RadarCacheService {
    private static var folderURL: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first ?? FileManager.default.temporaryDirectory
        return base.appendingPathComponent("AspenWeather", isDirectory: true).appendingPathComponent("Radar", isDirectory: true)
    }

    static func saveFrames(_ frames: [RadarFrame]) {
        do {
            try FileManager.default.createDirectory(at: folderURL, withIntermediateDirectories: true)
            let data = try JSONEncoder.withWeatherDates.encode(frames)
            try data.write(to: folderURL.appendingPathComponent("frames.json"), options: [.atomic])
        } catch {
        }
    }

    static func loadFrames() -> [RadarFrame] {
        let url = folderURL.appendingPathComponent("frames.json")
        guard let data = try? Data(contentsOf: url),
              let frames = try? JSONDecoder.withWeatherDates.decode([RadarFrame].self, from: data)
        else { return [] }
        return frames.map { frame in
            RadarFrame(
                id: frame.id,
                provider: frame.provider,
                timestamp: frame.timestamp,
                frameType: frame.frameType,
                tileURLTemplate: frame.tileURLTemplate,
                attribution: frame.attribution,
                isNowcast: frame.isNowcast,
                isCached: true,
                createdAt: frame.createdAt
            )
        }
    }

    static func saveSettings(_ settings: RadarSettings) {
        do {
            try FileManager.default.createDirectory(at: folderURL, withIntermediateDirectories: true)
            let data = try JSONEncoder.withWeatherDates.encode(settings)
            try data.write(to: folderURL.appendingPathComponent("settings.json"), options: [.atomic])
        } catch {
        }
    }

    static func loadSettings() -> RadarSettings {
        let url = folderURL.appendingPathComponent("settings.json")
        guard let data = try? Data(contentsOf: url),
              let settings = try? JSONDecoder.withWeatherDates.decode(RadarSettings.self, from: data)
        else { return .standard }
        return settings
    }

    static func saveLayers(_ layers: [RadarLayer]) {
        do {
            try FileManager.default.createDirectory(at: folderURL, withIntermediateDirectories: true)
            let data = try JSONEncoder.withWeatherDates.encode(layers)
            try data.write(to: folderURL.appendingPathComponent("layers.json"), options: [.atomic])
        } catch {
        }
    }

    static func loadLayers() -> [RadarLayer] {
        let url = folderURL.appendingPathComponent("layers.json")
        guard let data = try? Data(contentsOf: url),
              let layers = try? JSONDecoder.withWeatherDates.decode([RadarLayer].self, from: data)
        else { return MapLayerManager.defaultLayers() }
        let known = Set(layers.map(\.type))
        return layers + MapLayerManager.defaultLayers().filter { !known.contains($0.type) }
    }

    static func clearOldMetadata() {
        guard let files = try? FileManager.default.contentsOfDirectory(at: folderURL, includingPropertiesForKeys: [.contentModificationDateKey]) else { return }
        let cutoff = Calendar.current.date(byAdding: .day, value: -3, to: Date()) ?? Date()
        for url in files {
            let modified = (try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
            if modified < cutoff && url.lastPathComponent != "settings.json" && url.lastPathComponent != "layers.json" {
                try? FileManager.default.removeItem(at: url)
            }
        }
    }
}

struct MapLayerManager {
    static func defaultLayers() -> [RadarLayer] {
        [
            RadarLayer(id: RadarLayerType.radar.id, name: "Radar", type: .radar, provider: "RainViewer", isEnabled: true, opacity: 0.68, lastUpdated: nil, isSupported: true, errorMessage: nil),
            RadarLayer(id: RadarLayerType.alerts.id, name: "Alerts", type: .alerts, provider: "NWS", isEnabled: true, opacity: 0.42, lastUpdated: nil, isSupported: true, errorMessage: nil),
            RadarLayer(id: RadarLayerType.savedLocations.id, name: "Saved locations", type: .savedLocations, provider: "Local saved locations", isEnabled: true, opacity: 1, lastUpdated: nil, isSupported: true, errorMessage: nil),
            RadarLayer(id: RadarLayerType.currentLocation.id, name: "Current location", type: .currentLocation, provider: "Selected location", isEnabled: true, opacity: 1, lastUpdated: nil, isSupported: true, errorMessage: nil),
            RadarLayer(id: RadarLayerType.temperature.id, name: "Temperature", type: .temperature, provider: "Not configured", isEnabled: false, opacity: 0.55, lastUpdated: nil, isSupported: false, errorMessage: "Temperature map layers are not configured yet."),
            RadarLayer(id: RadarLayerType.wind.id, name: "Wind", type: .wind, provider: "Not configured", isEnabled: false, opacity: 0.55, lastUpdated: nil, isSupported: false, errorMessage: "Wind map layers are not configured yet."),
            RadarLayer(id: RadarLayerType.precipitationForecast.id, name: "Precip forecast", type: .precipitationForecast, provider: "Open-Meteo forecast", isEnabled: false, opacity: 0.45, lastUpdated: nil, isSupported: false, errorMessage: "Forecast map tiles are not available from the current provider."),
            RadarLayer(id: RadarLayerType.snow.id, name: "Snow", type: .snow, provider: "Not configured", isEnabled: false, opacity: 0.55, lastUpdated: nil, isSupported: false, errorMessage: "Snow-specific map layers are not configured yet."),
            RadarLayer(id: RadarLayerType.aqi.id, name: "AQI", type: .aqi, provider: "AirNow", isEnabled: false, opacity: 0.55, lastUpdated: nil, isSupported: false, errorMessage: "AQI map layers require an AQI provider key."),
            RadarLayer(id: RadarLayerType.satelliteCloud.id, name: "Satellite/cloud", type: .satelliteCloud, provider: "Not configured", isEnabled: false, opacity: 0.55, lastUpdated: nil, isSupported: false, errorMessage: "Satellite/cloud layers are not configured yet."),
            RadarLayer(id: RadarLayerType.roads.id, name: "Roads/base map", type: .roads, provider: "Apple MapKit", isEnabled: true, opacity: 1, lastUpdated: nil, isSupported: true, errorMessage: nil),
            RadarLayer(id: RadarLayerType.terrain.id, name: "Terrain", type: .terrain, provider: "Apple MapKit", isEnabled: false, opacity: 1, lastUpdated: nil, isSupported: true, errorMessage: nil)
        ]
    }
}

struct RadarAnimationEngine {
    static func frames(_ frames: [RadarFrame], range: RadarLoopRange) -> [RadarFrame] {
        let sorted = frames.sorted { $0.timestamp < $1.timestamp }
        guard let duration = range.duration, let last = sorted.last?.timestamp else { return sorted }
        let cutoff = last.addingTimeInterval(-duration)
        return sorted.filter { $0.timestamp >= cutoff }
    }

    static func nextFrameID(current: String?, frames: [RadarFrame]) -> String? {
        guard !frames.isEmpty else { return nil }
        guard let current, let index = frames.firstIndex(where: { $0.id == current }) else { return frames.first?.id }
        return frames[(index + 1) % frames.count].id
    }

    static func previousFrameID(current: String?, frames: [RadarFrame]) -> String? {
        guard !frames.isEmpty else { return nil }
        guard let current, let index = frames.firstIndex(where: { $0.id == current }) else { return frames.last?.id }
        return frames[(index - 1 + frames.count) % frames.count].id
    }
}

struct RadarMotionEstimator {
    static func estimate(location: WeatherLocation?, frames: [RadarFrame], hourly: [HourlyForecast], settings: RadarSettings) -> RadarMotionEstimate? {
        guard let location else { return nil }
        let now = Date()
        guard settings.useEstimatedStormMotion else {
            return RadarMotionEstimate(id: "\(location.id)-motion-disabled", locationId: location.id, generatedAt: now, movementDirection: "Disabled", estimatedSpeedMph: nil, approachingLocation: false, movingAwayFromLocation: false, estimatedArrivalStart: nil, estimatedArrivalEnd: nil, confidence: "Unavailable", explanation: "Estimated storm motion is disabled in Radar Settings.", source: "Radar settings", isEstimated: true)
        }
        guard frames.count >= 2 else {
            return RadarMotionEstimate(id: "\(location.id)-motion-unavailable", locationId: location.id, generatedAt: now, movementDirection: "Unknown", estimatedSpeedMph: nil, approachingLocation: false, movingAwayFromLocation: false, estimatedArrivalStart: nil, estimatedArrivalEnd: nil, confidence: "Low", explanation: "Radar movement could not be confidently estimated because fewer than two radar frames are loaded.", source: "RainViewer radar metadata", isEstimated: true)
        }
        let nextWet = hourly.first { hour in
            hour.time >= now && ((hour.precipitationProbability ?? 0) >= 45 || (hour.precipitationInches ?? 0) >= 0.01)
        }
        if let nextWet {
            let start = nextWet.time
            let end = Calendar.current.date(byAdding: .minute, value: 45, to: start)
            return RadarMotionEstimate(id: "\(location.id)-motion-\(Int(now.timeIntervalSince1970))", locationId: location.id, generatedAt: now, movementDirection: "Unknown from radar metadata", estimatedSpeedMph: nil, approachingLocation: true, movingAwayFromLocation: false, estimatedArrivalStart: start, estimatedArrivalEnd: end, confidence: "Low-Medium", explanation: "RainViewer provides radar tiles but not storm vectors. Arrival is estimated from the loaded hourly precipitation signal, not invented radar cells.", source: "RainViewer frames + Open-Meteo hourly forecast", isEstimated: true)
        }
        return RadarMotionEstimate(id: "\(location.id)-motion-\(Int(now.timeIntervalSince1970))", locationId: location.id, generatedAt: now, movementDirection: "Unclear", estimatedSpeedMph: nil, approachingLocation: false, movingAwayFromLocation: false, estimatedArrivalStart: nil, estimatedArrivalEnd: nil, confidence: "Low", explanation: "Radar movement could not be confidently estimated from tile metadata and the hourly forecast does not show near-term precipitation.", source: "RainViewer frames + Open-Meteo hourly forecast", isEstimated: true)
    }
}

struct AlertPolygonService {
    func fetchPolygons(for location: WeatherLocation, savedLocations: [WeatherLocation]) async throws -> [MapAlertPolygon] {
        var components = URLComponents(string: "https://api.weather.gov/alerts/active")
        components?.queryItems = [URLQueryItem(name: "point", value: "\(location.latitude),\(location.longitude)")]
        guard let url = components?.url else { throw WeatherServiceError.invalidURL }
        var request = URLRequest(url: url)
        request.setValue("AspenWeather/1.0", forHTTPHeaderField: "User-Agent")
        request.setValue("application/geo+json", forHTTPHeaderField: "Accept")
        let (data, _) = try await URLSession.shared.data(for: request)
        let response = try JSONDecoder().decode(NWSAlertPolygonResponse.self, from: data)
        return response.features.compactMap { feature in
            guard let geometry = feature.geometry,
                  geometry.type.lowercased().contains("polygon"),
                  let rings = geometry.rings
            else { return nil }
            let coordinates = rings.map { ring in
                ring.map { point in RadarCoordinate(latitude: point.latitude, longitude: point.longitude) }
            }
            let affected = savedLocations.filter { saved in
                coordinates.contains { ring in
                    AlertPolygonService.contains(RadarCoordinate(latitude: saved.latitude, longitude: saved.longitude), in: ring)
                }
            }.map(\.displayName)
            return MapAlertPolygon(
                id: feature.id,
                alertId: feature.id,
                type: feature.properties.event,
                severity: feature.properties.severity ?? "Unknown",
                coordinates: coordinates,
                startTime: feature.properties.effective.flatMap(ISO8601DateFormatter().date(from:)),
                endTime: feature.properties.ends.flatMap(ISO8601DateFormatter().date(from:)),
                issuingAgency: "National Weather Service",
                title: feature.properties.headline ?? feature.properties.event,
                description: feature.properties.description ?? "",
                instruction: feature.properties.instruction,
                affectedLocations: affected
            )
        }
    }

    static func contains(_ coordinate: RadarCoordinate, in ring: [RadarCoordinate]) -> Bool {
        guard ring.count > 2 else { return false }
        var isInside = false
        var j = ring.count - 1
        for i in ring.indices {
            let xi = ring[i].longitude
            let yi = ring[i].latitude
            let xj = ring[j].longitude
            let yj = ring[j].latitude
            let intersects = ((yi > coordinate.latitude) != (yj > coordinate.latitude)) &&
                (coordinate.longitude < (xj - xi) * (coordinate.latitude - yi) / ((yj - yi) == 0 ? 0.000001 : (yj - yi)) + xi)
            if intersects { isInside.toggle() }
            j = i
        }
        return isInside
    }
}

struct SavedLocationRiskEngine {
    static func risks(savedLocations: [WeatherLocation], selectedLocation: WeatherLocation?, snapshot: WeatherSnapshot?, alertPolygons: [MapAlertPolygon], threatScore: WeatherThreatScore, feelsLike: FeelsLikeBreakdown?, aqi: AQIReading?, radarMotion: RadarMotionEstimate?) -> [SavedLocationRisk] {
        let now = Date()
        return savedLocations.map { location in
            let isSelected = location.id == selectedLocation?.id || location.id == snapshot?.location.id
            let polygonAlerts = alertPolygons.filter { polygon in
                polygon.coordinates.contains { ring in
                    AlertPolygonService.contains(RadarCoordinate(latitude: location.latitude, longitude: location.longitude), in: ring)
                }
            }
            let alertCount = isSelected ? max(snapshot?.alerts.count ?? 0, polygonAlerts.count) : polygonAlerts.count
            let highestSeverity = (polygonAlerts.map(\.severity) + (isSelected ? (snapshot?.alerts.map(\.severity) ?? []) : [])).first
            let rainSoon = isSelected && (snapshot?.hourly.prefix(3).contains { ($0.precipitationProbability ?? 0) >= 45 || ($0.precipitationInches ?? 0) >= 0.01 } ?? false)
            let snowSoon = isSelected && (snapshot?.hourly.prefix(6).contains { WeatherFormatters.weatherCode($0.weatherCode).lowercased().contains("snow") || (($0.precipitationProbability ?? 0) >= 35 && ($0.apparentTemperatureF ?? $0.temperatureF) <= 34) } ?? false)
            let selectedThreat = isSelected ? threatScore.score : nil
            let comfort = isSelected ? feelsLike?.comfortScore.score : nil
            let aqiConcern = isSelected ? aqiConcern(aqi) : nil
            let radarConcern: String
            if isSelected, radarMotion?.approachingLocation == true {
                radarConcern = "Precipitation may approach, estimated"
            } else if isSelected, !((snapshot?.radarFrames.isEmpty) ?? true) {
                radarConcern = "Radar frames loaded"
            } else {
                radarConcern = "Not enough radar context"
            }
            let label = riskLabel(threat: selectedThreat, alerts: alertCount, rainSoon: rainSoon, snowSoon: snowSoon)
            let explanation: String
            if isSelected {
                explanation = "Risk uses loaded forecast, alerts, feels-like, AQI when available, and radar context for the selected location."
            } else if alertCount > 0 {
                explanation = "Risk is based on official alert polygon overlap. Open this location for full forecast scoring."
            } else {
                explanation = "No loaded forecast snapshot exists for this saved location yet. Open full location forecast to score it."
            }
            return SavedLocationRisk(id: location.id, locationId: location.id, timestamp: now, weatherThreatScore: selectedThreat, comfortScore: comfort, alertCount: alertCount, highestAlertSeverity: highestSeverity, radarConcern: radarConcern, precipitationNearby: radarMotion?.approachingLocation == true && isSelected, rainExpectedSoon: rainSoon, snowExpectedSoon: snowSoon, aqiConcern: aqiConcern, riskLabel: label, explanation: explanation)
        }
    }

    private static func aqiConcern(_ aqi: AQIReading?) -> String? {
        guard let value = aqi?.value else { return nil }
        return value >= 151 ? "Unhealthy" : value >= 101 ? "Sensitive groups" : nil
    }

    private static func riskLabel(threat: Int?, alerts: Int, rainSoon: Bool, snowSoon: Bool) -> String {
        if let threat, threat >= 80 { return "Dangerous" }
        if alerts > 0 || (threat ?? 0) >= 60 { return "High Risk" }
        if rainSoon || snowSoon || (threat ?? 0) >= 40 { return "Caution" }
        if (threat ?? 0) >= 20 { return "Watch" }
        return "Normal"
    }
}

struct RadarTimelineBuilder {
    static func events(frames: [RadarFrame], motion: RadarMotionEstimate?, alertPolygons: [MapAlertPolygon], risks: [SavedLocationRisk]) -> [RadarTimelineEvent] {
        var events: [RadarTimelineEvent] = frames.suffix(12).map { frame in
            RadarTimelineEvent(id: "frame-\(frame.id)", timestamp: frame.timestamp, eventType: .frameLoaded, title: "\(frame.frameType.rawValue.capitalized) radar frame", detail: "Radar frame from \(frame.provider) at \(WeatherFormatters.shortTime(frame.timestamp)).", affectedLocations: [], source: frame.attribution, confidence: frame.isNowcast ? "Nowcast provider frame" : "Provider frame", isEstimated: false)
        }
        if let motion {
            events.append(RadarTimelineEvent(id: motion.id, timestamp: motion.generatedAt, eventType: .motionEstimated, title: "Storm movement estimate", detail: motion.explanation, affectedLocations: motion.approachingLocation ? [motion.locationId] : [], source: motion.source, confidence: motion.confidence, isEstimated: motion.isEstimated))
        }
        for polygon in alertPolygons {
            events.append(RadarTimelineEvent(id: "alert-\(polygon.id)", timestamp: polygon.startTime ?? Date(), eventType: .alertChanged, title: polygon.title, detail: polygon.description.isEmpty ? polygon.type : polygon.description, affectedLocations: polygon.affectedLocations, source: polygon.issuingAgency, confidence: "Official alert", isEstimated: false))
        }
        for risk in risks where risk.riskLabel == "High Risk" || risk.riskLabel == "Dangerous" || risk.riskLabel == "Caution" {
            events.append(RadarTimelineEvent(id: "risk-\(risk.id)-\(Int(risk.timestamp.timeIntervalSince1970))", timestamp: risk.timestamp, eventType: .locationRiskChanged, title: "\(risk.riskLabel) location risk", detail: risk.explanation, affectedLocations: [risk.locationId], source: "Saved location risk engine", confidence: risk.weatherThreatScore == nil ? "Limited" : "Medium", isEstimated: risk.weatherThreatScore == nil))
        }
        if events.isEmpty {
            events.append(RadarTimelineEvent(id: "radar-unavailable", timestamp: Date(), eventType: .unavailable, title: "Radar timeline unavailable", detail: "Radar frames are not loaded yet.", affectedLocations: [], source: "Radar provider", confidence: "Unavailable", isEstimated: false))
        }
        return events.sorted { $0.timestamp < $1.timestamp }
    }
}

private struct NWSAlertPolygonResponse: Decodable {
    var features: [NWSAlertPolygonFeature]
}

private struct NWSAlertPolygonFeature: Decodable {
    var id: String
    var geometry: NWSGeometry?
    var properties: NWSAlertPolygonProperties
}

private struct NWSAlertPolygonProperties: Decodable {
    var event: String
    var headline: String?
    var severity: String?
    var description: String?
    var instruction: String?
    var effective: String?
    var ends: String?
}

private struct NWSGeometry: Decodable {
    var type: String
    var coordinates: NWSCoordinates

    var rings: [[RadarCoordinate]]? {
        switch coordinates {
        case .polygon(let rings):
            return rings
        case .multiPolygon(let polygons):
            return polygons.flatMap { $0 }
        }
    }
}

private enum NWSCoordinates: Decodable {
    case polygon([[RadarCoordinate]])
    case multiPolygon([[[RadarCoordinate]]])

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let polygon = try? container.decode([[[Double]]].self) {
            self = .polygon(polygon.map { ring in
                ring.compactMap { pair in
                    guard pair.count >= 2 else { return nil }
                    return RadarCoordinate(latitude: pair[1], longitude: pair[0])
                }
            })
            return
        }
        let multi = try container.decode([[[[Double]]]].self)
        self = .multiPolygon(multi.map { polygon in
            polygon.map { ring in
                ring.compactMap { pair in
                    guard pair.count >= 2 else { return nil }
                    return RadarCoordinate(latitude: pair[1], longitude: pair[0])
                }
            }
        })
    }
}
