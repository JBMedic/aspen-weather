import Foundation

enum WeatherServiceError: LocalizedError {
    case invalidURL
    case noLocation
    case noForecastData
    case providerUnavailable(String)

    var errorDescription: String? {
        switch self {
        case .invalidURL: "The weather provider URL could not be built."
        case .noLocation: "Choose a location before loading weather."
        case .noForecastData: "The provider returned no usable forecast data."
        case .providerUnavailable(let message): message
        }
    }
}

struct OpenMeteoClient {
    private let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let value = try container.decode(String.self)
            let formats = [
                "yyyy-MM-dd'T'HH:mm",
                "yyyy-MM-dd"
            ]
            for format in formats {
                let formatter = DateFormatter()
                formatter.locale = Locale(identifier: "en_US_POSIX")
                formatter.timeZone = TimeZone(secondsFromGMT: 0)
                formatter.dateFormat = format
                if let date = formatter.date(from: value) {
                    return date
                }
            }
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Unsupported date: \(value)")
        }
        return decoder
    }()

    func searchLocations(query: String) async throws -> [LocationSearchResult] {
        var components = URLComponents(string: "https://geocoding-api.open-meteo.com/v1/search")
        components?.queryItems = [
            URLQueryItem(name: "name", value: query),
            URLQueryItem(name: "count", value: "8"),
            URLQueryItem(name: "language", value: "en"),
            URLQueryItem(name: "format", value: "json")
        ]
        guard let url = components?.url else { throw WeatherServiceError.invalidURL }
        let (data, _) = try await URLSession.shared.data(from: url)
        let response = try JSONDecoder().decode(OpenMeteoGeocodingResponse.self, from: data)
        return response.results.map {
            LocationSearchResult(
                id: "\($0.id)",
                name: $0.name,
                admin1: $0.admin1,
                country: $0.country,
                latitude: $0.latitude,
                longitude: $0.longitude
            )
        }
    }

    func fetchSnapshot(for location: WeatherLocation) async throws -> WeatherSnapshot {
        var components = URLComponents(string: "https://api.open-meteo.com/v1/forecast")
        components?.queryItems = [
            URLQueryItem(name: "latitude", value: String(location.latitude)),
            URLQueryItem(name: "longitude", value: String(location.longitude)),
            URLQueryItem(name: "temperature_unit", value: "fahrenheit"),
            URLQueryItem(name: "wind_speed_unit", value: "mph"),
            URLQueryItem(name: "precipitation_unit", value: "inch"),
            URLQueryItem(name: "timezone", value: "auto"),
            URLQueryItem(name: "past_days", value: "92"),
            URLQueryItem(name: "forecast_days", value: "16"),
            URLQueryItem(name: "current", value: "temperature_2m,relative_humidity_2m,apparent_temperature,precipitation,weather_code,cloud_cover,pressure_msl,wind_speed_10m,wind_direction_10m,wind_gusts_10m"),
            URLQueryItem(name: "hourly", value: "temperature_2m,relative_humidity_2m,dew_point_2m,apparent_temperature,precipitation_probability,precipitation,weather_code,cloud_cover,visibility,wind_speed_10m,wind_gusts_10m,uv_index"),
            URLQueryItem(name: "daily", value: "weather_code,temperature_2m_max,temperature_2m_min,precipitation_sum,rain_sum,snowfall_sum,precipitation_probability_max,sunrise,sunset")
        ]
        guard let url = components?.url else { throw WeatherServiceError.invalidURL }
        let (data, _) = try await URLSession.shared.data(from: url)
        let response = try decoder.decode(OpenMeteoForecastResponse.self, from: data)

        let current = response.current.map { item in
            CurrentWeather(
                time: item.time,
                temperatureF: item.temperature2m,
                apparentTemperatureF: item.apparentTemperature,
                humidity: item.relativeHumidity2m,
                dewPointF: response.hourly.nearestDewPoint(to: item.time),
                windSpeedMph: item.windSpeed10m,
                windGustMph: item.windGusts10m,
                windDirection: item.windDirection10m,
                pressureInHg: item.pressureMsl.map { $0 * 0.0295299830714 },
                visibilityMiles: response.hourly.nearestVisibilityMiles(to: item.time),
                uvIndex: response.hourly.nearestUVIndex(to: item.time),
                cloudCover: item.cloudCover,
                precipitationInches: item.precipitation,
                weatherCode: item.weatherCode,
                quality: .preliminary,
                source: "Open-Meteo forecast/current API"
            )
        }

        let hourly = response.hourly.entries()
        let daily = response.daily.entries()
        guard current != nil || !hourly.isEmpty || !daily.isEmpty else {
            throw WeatherServiceError.noForecastData
        }

        let records = PrecipitationHistoryService.records(from: daily, locationId: location.id, source: "Open-Meteo daily history/forecast")
        return WeatherSnapshot(
            location: location,
            current: current,
            hourly: hourly,
            daily: daily,
            alerts: [],
            aqi: nil,
            radarFrames: [],
            precipitationRecords: records,
            fetchedAt: Date(),
            isCached: false
        )
    }
}

struct NWSClient {
    func fetchAlerts(for location: WeatherLocation) async throws -> [WeatherAlert] {
        var components = URLComponents(string: "https://api.weather.gov/alerts/active")
        components?.queryItems = [
            URLQueryItem(name: "point", value: "\(location.latitude),\(location.longitude)")
        ]
        guard let url = components?.url else { throw WeatherServiceError.invalidURL }
        var request = URLRequest(url: url)
        request.setValue("AspenWeather/1.0", forHTTPHeaderField: "User-Agent")
        request.setValue("application/geo+json", forHTTPHeaderField: "Accept")
        let (data, _) = try await URLSession.shared.data(for: request)
        let response = try JSONDecoder().decode(NWSAlertResponse.self, from: data)
        return response.features.map { feature in
            let props = feature.properties
            return WeatherAlert(
                id: feature.id,
                event: props.event,
                headline: props.headline ?? props.event,
                severity: props.severity ?? "Unknown",
                urgency: props.urgency ?? "Unknown",
                area: props.areaDesc ?? "Affected area unavailable",
                instruction: props.instruction,
                description: props.description ?? "",
                startsAt: props.effective.flatMap(ISO8601DateFormatter().date(from:)),
                endsAt: props.ends.flatMap(ISO8601DateFormatter().date(from:)),
                source: "National Weather Service"
            )
        }
    }
}

struct RainViewerClient {
    func fetchFrames() async throws -> [RadarFrame] {
        guard let url = URL(string: "https://api.rainviewer.com/public/weather-maps.json") else {
            throw WeatherServiceError.invalidURL
        }
        let (data, _) = try await URLSession.shared.data(from: url)
        let response = try JSONDecoder().decode(RainViewerResponse.self, from: data)
        let host = response.host
        let pastFrames = response.radar.past.suffix(12).map { frame in
            RadarFrame(
                id: "\(frame.time)",
                provider: "RainViewer",
                timestamp: Date(timeIntervalSince1970: TimeInterval(frame.time)),
                frameType: .past,
                tileURLTemplate: "\(host)\(frame.path)/256/{z}/{x}/{y}/2/1_1.png",
                attribution: "RainViewer radar tiles",
                isNowcast: false,
                isCached: false,
                createdAt: Date()
            )
        }
        let nowcastFrames = (response.radar.nowcast ?? []).prefix(6).map { frame in
            RadarFrame(
                id: "nowcast-\(frame.time)",
                provider: "RainViewer",
                timestamp: Date(timeIntervalSince1970: TimeInterval(frame.time)),
                frameType: .nowcast,
                tileURLTemplate: "\(host)\(frame.path)/256/{z}/{x}/{y}/2/1_1.png",
                attribution: "RainViewer nowcast radar tiles",
                isNowcast: true,
                isCached: false,
                createdAt: Date()
            )
        }
        return pastFrames + nowcastFrames
    }
}

struct WeatherProviderManager {
    func statuses(snapshot: WeatherSnapshot?, lastError: String?, airNowKey: String?) -> [ProviderStatus] {
        let now = Date()
        let hasAirNowKey = !(airNowKey?.isEmpty ?? true)
        return [
            ProviderStatus(id: WeatherProviderKind.openMeteo.id, kind: .openMeteo, state: snapshot?.current == nil ? .unavailable : .live, title: "Open-Meteo", detail: snapshot?.current == nil ? "No current forecast loaded." : "Current, hourly, daily, and recent daily history loaded.", lastSuccess: snapshot?.fetchedAt, lastFailure: nil, cacheAgeSeconds: snapshot.map { now.timeIntervalSince($0.fetchedAt) }),
            ProviderStatus(id: WeatherProviderKind.nws.id, kind: .nws, state: (snapshot?.alerts.isEmpty ?? true) ? .configured : .live, title: "National Weather Service", detail: "Official U.S. alert feed. Empty can mean no active alerts.", lastSuccess: snapshot?.fetchedAt, lastFailure: nil, cacheAgeSeconds: nil),
            ProviderStatus(id: WeatherProviderKind.radarTile.id, kind: .radarTile, state: (snapshot?.radarFrames.isEmpty ?? true) ? .unavailable : .live, title: "RainViewer Radar", detail: (snapshot?.radarFrames.isEmpty ?? true) ? "Radar frames are not loaded yet." : "Radar frame catalog loaded.", lastSuccess: snapshot?.fetchedAt, lastFailure: nil, cacheAgeSeconds: nil),
            ProviderStatus(id: WeatherProviderKind.airNow.id, kind: .airNow, state: hasAirNowKey ? .configured : .missingKey, title: "AirNow", detail: hasAirNowKey ? "API key detected. AQI provider can be wired to live requests." : "AIRNOW_API_KEY is missing, so AQI values stay unavailable.", lastSuccess: nil, lastFailure: nil, cacheAgeSeconds: nil),
            ProviderStatus(id: WeatherProviderKind.weatherKit.id, kind: .weatherKit, state: .missingKey, title: "WeatherKit", detail: "WeatherKit is not enabled in this standalone target yet. No Apple weather values are invented.", lastSuccess: nil, lastFailure: nil, cacheAgeSeconds: nil),
            ProviderStatus(id: WeatherProviderKind.noaaClimate.id, kind: .noaaClimate, state: .unavailable, title: "NOAA Climate", detail: "Climate normals are not configured yet. Comparisons are labeled unavailable.", lastSuccess: nil, lastFailure: nil, cacheAgeSeconds: nil),
            ProviderStatus(id: WeatherProviderKind.meteostat.id, kind: .meteostat, state: .unavailable, title: "Meteostat", detail: "Station historical fallback is not configured yet.", lastSuccess: nil, lastFailure: lastError == nil ? nil : now, cacheAgeSeconds: nil)
        ]
    }
}

struct WeatherCacheService {
    private static var folderURL: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first ?? FileManager.default.temporaryDirectory
        return base.appendingPathComponent("AspenWeather", isDirectory: true)
    }

    static func save(snapshot: WeatherSnapshot) {
        do {
            try FileManager.default.createDirectory(at: folderURL, withIntermediateDirectories: true)
            let data = try JSONEncoder.withWeatherDates.encode(snapshot)
            try data.write(to: folderURL.appendingPathComponent("last-snapshot.json"), options: [.atomic])
        } catch {
            // Cache failure should never block live weather display.
        }
    }

    static func loadSnapshot() -> WeatherSnapshot? {
        let url = folderURL.appendingPathComponent("last-snapshot.json")
        guard let data = try? Data(contentsOf: url),
              var snapshot = try? JSONDecoder.withWeatherDates.decode(WeatherSnapshot.self, from: data)
        else { return nil }
        snapshot.isCached = true
        return snapshot
    }

    static func saveLocations(_ locations: [WeatherLocation]) {
        do {
            try FileManager.default.createDirectory(at: folderURL, withIntermediateDirectories: true)
            let data = try JSONEncoder.withWeatherDates.encode(locations)
            try data.write(to: folderURL.appendingPathComponent("locations.json"), options: [.atomic])
        } catch {
        }
    }

    static func loadLocations() -> [WeatherLocation] {
        let url = folderURL.appendingPathComponent("locations.json")
        guard let data = try? Data(contentsOf: url),
              let locations = try? JSONDecoder.withWeatherDates.decode([WeatherLocation].self, from: data)
        else { return [] }
        return locations
    }
}

struct FeelsLikeEngine {
    static func breakdown(current: CurrentWeather, hourly: [HourlyForecast], alerts: [WeatherAlert], locationId: String, aqi: AQIReading?) -> FeelsLikeBreakdown {
        let actual = current.temperatureF
        let apparent = current.apparentTemperatureF ?? actual
        let humidity = current.humidity
        let dewPoint = current.dewPointF
        let wind = current.windSpeedMph ?? 0
        let heat = heatIndex(temperatureF: actual, humidity: humidity)
        let chill = windChill(temperatureF: actual, windSpeedMph: wind)
        let humidityResult = humidityComfort(relativeHumidity: humidity, dewPointF: dewPoint)
        let comfort = comfortScore(actual: actual, apparent: apparent, humidity: humidityResult, wind: wind, uv: current.uvIndex, aqi: aqi, precipitation: current.precipitationInches ?? 0, alerts: alerts)
        let delta = apparent - actual
        let mainReason: String
        if abs(delta) < 2 {
            mainReason = "Actual and feels-like temperatures are close."
        } else if delta > 0 {
            mainReason = humidityResult.label.lowercased().contains("muggy") || humidityResult.label.lowercased().contains("humid") ? "Humidity is making it feel warmer." : "Sun, humidity, or light wind is making it feel warmer."
        } else {
            mainReason = "Wind is making it feel colder."
        }

        let explanation = explanationText(actual: actual, apparent: apparent, humidity: humidityResult, wind: wind)
        return FeelsLikeBreakdown(
            id: "\(locationId)-\(Int(current.time.timeIntervalSince1970))",
            locationId: locationId,
            timestamp: current.time,
            actualTemperatureF: actual,
            apparentTemperatureF: apparent,
            heatIndex: heat,
            windChill: chill,
            humidity: humidityResult,
            windSpeedMph: current.windSpeedMph,
            windGustMph: current.windGustMph,
            uvIndex: current.uvIndex,
            cloudCover: current.cloudCover,
            comfortScore: comfort,
            heatRiskLevel: heat.riskLevel,
            coldRiskLevel: chill.riskLevel,
            mainReason: mainReason,
            explanation: explanation,
            recommendations: recommendations(heat: heat, chill: chill, humidity: humidityResult, alerts: alerts),
            source: current.source,
            confidence: current.apparentTemperatureF == nil ? 0.74 : 0.9,
            isEstimated: current.apparentTemperatureF == nil
        )
    }

    static func timeline(hourly: [HourlyForecast]) -> [FeelsLikeTimelinePoint] {
        hourly.prefix(24).map { hour in
            let apparent = hour.apparentTemperatureF ?? hour.temperatureF
            let humidity = humidityComfort(relativeHumidity: hour.humidity, dewPointF: hour.dewPointF)
            return FeelsLikeTimelinePoint(
                id: hour.id,
                time: hour.time,
                actualTemperatureF: hour.temperatureF,
                apparentTemperatureF: apparent,
                humidity: hour.humidity,
                dewPointF: hour.dewPointF,
                windSpeedMph: hour.windSpeedMph,
                comfortLabel: humidity.label
            )
        }
    }

    static func heatIndex(temperatureF: Double, humidity: Double?) -> HeatIndexResult {
        guard let humidity, temperatureF >= 80 else {
            return HeatIndexResult(temperatureF: temperatureF, humidityPercent: humidity ?? 0, heatIndexF: nil, riskLevel: .none, explanation: "Heat index is not applicable because temperature or humidity is below the range where it meaningfully changes comfort.")
        }
        let t = temperatureF
        let rh = humidity
        let index = -42.379 + 2.04901523 * t + 10.14333127 * rh - 0.22475541 * t * rh - 0.00683783 * t * t - 0.05481717 * rh * rh + 0.00122874 * t * t * rh + 0.00085282 * t * rh * rh - 0.00000199 * t * t * rh * rh
        let risk: WeatherRiskLevel = index >= 125 ? .extreme : index >= 103 ? .high : index >= 90 ? .moderate : index >= 80 ? .low : .none
        return HeatIndexResult(temperatureF: temperatureF, humidityPercent: humidity, heatIndexF: index, riskLevel: risk, explanation: "High humidity slows evaporation from skin, so the air can feel hotter than the thermometer.")
    }

    static func windChill(temperatureF: Double, windSpeedMph: Double) -> WindChillResult {
        guard temperatureF <= 50, windSpeedMph >= 3 else {
            return WindChillResult(temperatureF: temperatureF, windSpeedMph: windSpeedMph, windChillF: nil, frostbiteRisk: "None", riskLevel: .none, explanation: "Wind chill is not applicable because it is not both cold and windy enough.")
        }
        let chill = 35.74 + 0.6215 * temperatureF - 35.75 * pow(windSpeedMph, 0.16) + 0.4275 * temperatureF * pow(windSpeedMph, 0.16)
        let risk: WeatherRiskLevel = chill <= -20 ? .extreme : chill <= 0 ? .high : chill <= 20 ? .moderate : chill <= 35 ? .low : .none
        let frostbite = chill <= -20 ? "Possible on exposed skin in a short period" : chill <= 0 ? "Watch exposed skin" : "Low"
        return WindChillResult(temperatureF: temperatureF, windSpeedMph: windSpeedMph, windChillF: chill, frostbiteRisk: frostbite, riskLevel: risk, explanation: "Wind pulls heat away from exposed skin, making it feel colder than the actual temperature.")
    }

    static func humidityComfort(relativeHumidity: Double?, dewPointF: Double?) -> HumidityComfortResult {
        let label: String
        let impact: Int
        if let dewPointF {
            switch dewPointF {
            case ..<30: label = "Very dry"; impact = 10
            case 30..<40: label = "Dry"; impact = 5
            case 40..<55: label = "Comfortable"; impact = 0
            case 55..<60: label = "Slightly humid"; impact = 6
            case 60..<65: label = "Humid"; impact = 12
            case 65..<70: label = "Muggy"; impact = 20
            default: label = "Oppressive"; impact = 30
            }
        } else if let relativeHumidity {
            switch relativeHumidity {
            case ..<30: label = "Dry"; impact = 7
            case 30..<60: label = "Comfortable"; impact = 0
            case 60..<75: label = "Humid"; impact = 12
            case 75..<90: label = "Muggy"; impact = 22
            default: label = "Oppressive"; impact = 30
            }
        } else {
            label = "Unavailable"
            impact = 0
        }
        let explanation = dewPointF == nil && relativeHumidity == nil
            ? "Humidity and dew point are not available from the loaded provider data."
            : "Dew point describes how much moisture is in the air. Higher dew points make the air feel sticky and harder to cool down in."
        return HumidityComfortResult(relativeHumidity: relativeHumidity, dewPointF: dewPointF, label: label, explanation: explanation, comfortImpact: impact)
    }

    private static func comfortScore(actual: Double, apparent: Double, humidity: HumidityComfortResult, wind: Double, uv: Double?, aqi: AQIReading?, precipitation: Double, alerts: [WeatherAlert]) -> WeatherComfortScore {
        let heatPenalty = max(0, Int(apparent - 78) * 2)
        let coldPenalty = max(0, Int(42 - apparent) * 2)
        let windPenalty = wind > 25 ? 18 : wind > 15 ? 8 : 0
        let uvPenalty = (uv ?? 0) >= 8 ? 10 : (uv ?? 0) >= 6 ? 5 : 0
        let aqiPenalty = (aqi?.value ?? 0) > 150 ? 25 : (aqi?.value ?? 0) > 100 ? 12 : 0
        let precipitationPenalty = precipitation > 0.20 ? 16 : precipitation > 0 ? 7 : 0
        let alertPenalty = alerts.contains(where: \.isSevere) ? 30 : alerts.isEmpty ? 0 : 10
        let score = max(0, min(100, 100 - heatPenalty - coldPenalty - humidity.comfortImpact - windPenalty - uvPenalty - aqiPenalty - precipitationPenalty - alertPenalty))
        let label: String
        switch score {
        case 90...100: label = "Excellent"
        case 75..<90: label = "Comfortable"
        case 60..<75: label = "Okay"
        case 40..<60: label = "Uncomfortable"
        case 20..<40: label = "Poor"
        default: label = "Dangerous"
        }
        return WeatherComfortScore(score: score, label: label, heatComponent: heatPenalty, coldComponent: coldPenalty, humidityComponent: humidity.comfortImpact, windComponent: windPenalty, uvComponent: uvPenalty, aqiComponent: aqiPenalty, precipitationComponent: precipitationPenalty, alertComponent: alertPenalty, explanation: "Outdoor comfort blends feels-like temperature, humidity, wind, precipitation, AQI, UV, and active alerts.")
    }

    private static func explanationText(actual: Double, apparent: Double, humidity: HumidityComfortResult, wind: Double) -> String {
        let delta = apparent - actual
        if abs(delta) < 2 {
            return "The actual and feels-like temperatures are close because humidity and wind are not strongly changing comfort right now."
        }
        if delta > 0 {
            return "Feels \(Int(round(delta)))F hotter than the actual temperature. \(humidity.label) air is the main comfort signal, and light wind can make the warmth linger."
        }
        return "Feels \(Int(round(abs(delta))))F colder than the actual temperature because wind is pulling heat away from exposed skin."
    }

    private static func recommendations(heat: HeatIndexResult, chill: WindChillResult, humidity: HumidityComfortResult, alerts: [WeatherAlert]) -> [String] {
        var items: [String] = []
        if heat.riskLevel == .moderate || heat.riskLevel == .high || heat.riskLevel == .extreme {
            items.append("Hydrate and take breaks if outside for long periods.")
        }
        if chill.riskLevel == .moderate || chill.riskLevel == .high || chill.riskLevel == .extreme {
            items.append("Cover exposed skin and use layers if you will be outside.")
        }
        if humidity.label == "Muggy" || humidity.label == "Oppressive" {
            items.append("Humidity may make outdoor work feel harder than the actual temperature suggests.")
        }
        if alerts.contains(where: \.isSevere) {
            items.append("Review active severe alerts before travel or outdoor activity.")
        }
        if items.isEmpty {
            items.append("Conditions look manageable, but check hourly changes before extended outdoor activity.")
        }
        return items
    }
}

struct PrecipitationHistoryService {
    static let measurableRain = 0.01
    static let measurableSnow = 0.10

    static func records(from daily: [DailyForecast], locationId: String, source: String) -> [PrecipitationRecord] {
        daily.map { day in
            let type: PrecipitationType
            if day.rainInches >= measurableRain && day.snowInches >= measurableSnow {
                type = .mixed
            } else if day.rainInches >= measurableRain {
                type = .rain
            } else if day.snowInches >= measurableSnow {
                type = .snow
            } else {
                type = .dry
            }
            return PrecipitationRecord(
                id: "\(locationId)-\(Int(day.date.timeIntervalSince1970))",
                locationId: locationId,
                date: day.date,
                rainInches: day.rainInches,
                snowInches: day.snowInches,
                totalPrecipitationInches: day.precipitationInches,
                precipitationType: type,
                source: source,
                stationId: nil,
                confidence: 0.72,
                isEstimated: true,
                createdAt: Date(),
                updatedAt: Date()
            )
        }
    }

    static func summary(records: [PrecipitationRecord], locationId: String) -> WeatherMemorySummary {
        let calendar = Calendar.current
        let now = Date()
        let sorted = records.sorted { $0.date < $1.date }
        let today = startOfDay(now)
        let yesterday = calendar.date(byAdding: .day, value: -1, to: today) ?? today
        let weekStart = calendar.dateInterval(of: .weekOfYear, for: now)?.start ?? today
        let monthStart = calendar.dateInterval(of: .month, for: now)?.start ?? today
        let yearStart = calendar.dateInterval(of: .year, for: now)?.start ?? today
        let last7 = calendar.date(byAdding: .day, value: -7, to: today) ?? today
        let last30 = calendar.date(byAdding: .day, value: -30, to: today) ?? today
        let last90 = calendar.date(byAdding: .day, value: -90, to: today) ?? today
        let snowSeasonStart = snowSeasonStart(for: now)
        let lastRain = sorted.last { $0.rainInches >= measurableRain }
        let lastSnow = sorted.last { $0.snowInches >= measurableSnow }
        let wettestYear = sorted.filter { $0.date >= yearStart }.max { $0.rainInches < $1.rainInches }
        let snowiestSeason = sorted.filter { $0.date >= snowSeasonStart }.max { $0.snowInches < $1.snowInches }

        return WeatherMemorySummary(
            locationId: locationId,
            lastRainDate: lastRain?.date,
            daysSinceRain: lastRain.map { calendar.dateComponents([.day], from: startOfDay($0.date), to: today).day ?? 0 },
            lastRainAmount: lastRain?.rainInches ?? 0,
            lastSnowDate: lastSnow?.date,
            daysSinceSnow: lastSnow.map { calendar.dateComponents([.day], from: startOfDay($0.date), to: today).day ?? 0 },
            lastSnowAmount: lastSnow?.snowInches ?? 0,
            rainToday: sumRain(sorted, from: today),
            rainYesterday: sumRain(sorted.filter { startOfDay($0.date) == yesterday }),
            rainThisWeek: sumRain(sorted, from: weekStart),
            rainThisMonth: sumRain(sorted, from: monthStart),
            rainThisYear: sumRain(sorted, from: yearStart),
            rainLast7Days: sumRain(sorted, from: last7),
            rainLast30Days: sumRain(sorted, from: last30),
            rainLast90Days: sumRain(sorted, from: last90),
            snowToday: sumSnow(sorted, from: today),
            snowThisWeek: sumSnow(sorted, from: weekStart),
            snowThisMonth: sumSnow(sorted, from: monthStart),
            snowThisSeason: sumSnow(sorted, from: snowSeasonStart),
            wettestDayThisYear: wettestYear,
            wettestMonthThisYear: wettestMonth(records: sorted, from: yearStart),
            snowiestDayThisSeason: snowiestSeason,
            longestDryStreak: longestStreak(records: sorted, wet: false),
            longestWetStreak: longestStreak(records: sorted, wet: true),
            rainyDaysThisMonth: sorted.filter { $0.date >= monthStart && $0.rainInches >= measurableRain }.count,
            snowyDaysThisSeason: sorted.filter { $0.date >= snowSeasonStart && $0.snowInches >= measurableSnow }.count,
            quality: .estimated,
            source: "Open-Meteo daily precipitation history/forecast"
        )
    }

    static func events(records: [PrecipitationRecord]) -> [PrecipitationEvent] {
        var result: [PrecipitationEvent] = []
        var current: [PrecipitationRecord] = []
        for record in records.sorted(by: { $0.date < $1.date }) {
            let isWet = record.rainInches >= measurableRain || record.snowInches >= measurableSnow
            if isWet {
                current.append(record)
            } else if !current.isEmpty {
                result.append(event(from: current))
                current.removeAll()
            }
        }
        if !current.isEmpty {
            result.append(event(from: current))
        }
        return result
    }

    private static func event(from records: [PrecipitationRecord]) -> PrecipitationEvent {
        let rain = records.reduce(0) { $0 + $1.rainInches }
        let snow = records.reduce(0) { $0 + $1.snowInches }
        let peak = records.max { ($0.rainInches + $0.snowInches) < ($1.rainInches + $1.snowInches) } ?? records[0]
        return PrecipitationEvent(
            id: "\(records[0].locationId)-event-\(Int(records[0].date.timeIntervalSince1970))",
            locationId: records[0].locationId,
            eventType: rain > 0 && snow > 0 ? .mixed : rain > 0 ? .rain : .snow,
            startDate: records[0].date,
            endDate: records.last?.date ?? records[0].date,
            totalRainInches: rain,
            totalSnowInches: snow,
            peakDay: peak.date,
            peakDayAmount: peak.rainInches + peak.snowInches,
            durationHours: Double(records.count * 24),
            source: records[0].source,
            confidence: records.map(\.confidence).reduce(0, +) / Double(max(records.count, 1))
        )
    }

    private static func sumRain(_ records: [PrecipitationRecord], from date: Date? = nil) -> Double {
        records.filter { date == nil || $0.date >= date! }.reduce(0) { $0 + $1.rainInches }
    }

    private static func sumSnow(_ records: [PrecipitationRecord], from date: Date? = nil) -> Double {
        records.filter { date == nil || $0.date >= date! }.reduce(0) { $0 + $1.snowInches }
    }

    private static func startOfDay(_ date: Date) -> Date {
        Calendar.current.startOfDay(for: date)
    }

    private static func snowSeasonStart(for date: Date) -> Date {
        let calendar = Calendar.current
        let year = calendar.component(.month, from: date) >= 7 ? calendar.component(.year, from: date) : calendar.component(.year, from: date) - 1
        return calendar.date(from: DateComponents(year: year, month: 7, day: 1)) ?? date
    }

    private static func wettestMonth(records: [PrecipitationRecord], from start: Date) -> String? {
        let calendar = Calendar.current
        let grouped = Dictionary(grouping: records.filter { $0.date >= start }) { record in
            calendar.component(.month, from: record.date)
        }
        guard let winner = grouped.max(by: { sumRain($0.value) < sumRain($1.value) }) else { return nil }
        return DateFormatter().monthSymbols[winner.key - 1]
    }

    private static func longestStreak(records: [PrecipitationRecord], wet: Bool) -> Int {
        var best = 0
        var run = 0
        for record in records.sorted(by: { $0.date < $1.date }) {
            let isWet = record.rainInches >= measurableRain || record.snowInches >= measurableSnow
            if isWet == wet {
                run += 1
                best = max(best, run)
            } else {
                run = 0
            }
        }
        return best
    }
}

struct WeatherThreatEngine {
    static func score(current: CurrentWeather?, alerts: [WeatherAlert], memory: WeatherMemorySummary?, aqi: AQIReading?) -> WeatherThreatScore {
        var score = 0
        var drivers: [String] = []
        if alerts.contains(where: \.isSevere) {
            score += 45
            drivers.append("A severe weather alert is active.")
        } else if !alerts.isEmpty {
            score += 18
            drivers.append("Weather alerts are active.")
        }
        if let apparent = current?.apparentTemperatureF ?? current?.temperatureF {
            if apparent >= 100 {
                score += 25
                drivers.append("Feels-like temperature is very high.")
            }
            if apparent <= 10 {
                score += 25
                drivers.append("Feels-like temperature is very cold.")
            }
        }
        if let gust = current?.windGustMph, gust >= 35 {
            score += 18
            drivers.append("Wind gusts are elevated.")
        }
        if (current?.precipitationInches ?? 0) >= 0.25 {
            score += 10
            drivers.append("Recent precipitation is notable.")
        }
        if let aqiValue = aqi?.value, aqiValue > 150 {
            score += 18
            drivers.append("Air quality is unhealthy.")
        }
        score = min(score, 100)
        let level: String
        switch score {
        case 0...20: level = "Calm"
        case 21...40: level = "Watch"
        case 41...60: level = "Caution"
        case 61...80: level = "High Risk"
        default: level = "Dangerous"
        }
        let explanation = drivers.isEmpty ? "No major weather risk drivers are active in the loaded data." : drivers.joined(separator: " ")
        return WeatherThreatScore(score: score, level: level, explanation: explanation, drivers: drivers)
    }
}

private struct OpenMeteoGeocodingResponse: Decodable {
    var results: [OpenMeteoLocationResult]
}

private struct OpenMeteoLocationResult: Decodable {
    var id: Int
    var name: String
    var latitude: Double
    var longitude: Double
    var country: String
    var admin1: String?
}

private struct OpenMeteoForecastResponse: Decodable {
    var current: OpenMeteoCurrent?
    var hourly: OpenMeteoHourly
    var daily: OpenMeteoDaily
}

private struct OpenMeteoCurrent: Decodable {
    var time: Date
    var temperature2m: Double
    var relativeHumidity2m: Double?
    var apparentTemperature: Double?
    var precipitation: Double?
    var weatherCode: Int?
    var cloudCover: Double?
    var pressureMsl: Double?
    var windSpeed10m: Double?
    var windDirection10m: Double?
    var windGusts10m: Double?

    enum CodingKeys: String, CodingKey {
        case time
        case temperature2m = "temperature_2m"
        case relativeHumidity2m = "relative_humidity_2m"
        case apparentTemperature = "apparent_temperature"
        case precipitation
        case weatherCode = "weather_code"
        case cloudCover = "cloud_cover"
        case pressureMsl = "pressure_msl"
        case windSpeed10m = "wind_speed_10m"
        case windDirection10m = "wind_direction_10m"
        case windGusts10m = "wind_gusts_10m"
    }
}

private struct OpenMeteoHourly: Decodable {
    var time: [Date]
    var temperature2m: [Double]?
    var relativeHumidity2m: [Double?]?
    var dewPoint2m: [Double?]?
    var apparentTemperature: [Double?]?
    var precipitationProbability: [Double?]?
    var precipitation: [Double?]?
    var weatherCode: [Int?]?
    var cloudCover: [Double?]?
    var visibility: [Double?]?
    var windSpeed10m: [Double?]?
    var windGusts10m: [Double?]?
    var uvIndex: [Double?]?

    enum CodingKeys: String, CodingKey {
        case time
        case temperature2m = "temperature_2m"
        case relativeHumidity2m = "relative_humidity_2m"
        case dewPoint2m = "dew_point_2m"
        case apparentTemperature = "apparent_temperature"
        case precipitationProbability = "precipitation_probability"
        case precipitation
        case weatherCode = "weather_code"
        case cloudCover = "cloud_cover"
        case visibility
        case windSpeed10m = "wind_speed_10m"
        case windGusts10m = "wind_gusts_10m"
        case uvIndex = "uv_index"
    }

    func entries() -> [HourlyForecast] {
        time.indices.compactMap { index in
            guard let temp = temperature2m?[safe: index] else { return nil }
            return HourlyForecast(
                id: "\(Int(time[index].timeIntervalSince1970))",
                time: time[index],
                temperatureF: temp,
                apparentTemperatureF: apparentTemperature?[safe: index] ?? nil,
                precipitationProbability: precipitationProbability?[safe: index] ?? nil,
                precipitationInches: precipitation?[safe: index] ?? nil,
                humidity: relativeHumidity2m?[safe: index] ?? nil,
                dewPointF: dewPoint2m?[safe: index] ?? nil,
                windSpeedMph: windSpeed10m?[safe: index] ?? nil,
                windGustMph: windGusts10m?[safe: index] ?? nil,
                uvIndex: uvIndex?[safe: index] ?? nil,
                weatherCode: weatherCode?[safe: index] ?? nil
            )
        }
    }

    func nearestDewPoint(to date: Date) -> Double? {
        nearestIndex(to: date).flatMap { dewPoint2m?[safe: $0] ?? nil }
    }

    func nearestVisibilityMiles(to date: Date) -> Double? {
        nearestIndex(to: date).flatMap { index in
            guard let meters = visibility?[safe: index] ?? nil else { return nil }
            return meters / 1609.344
        }
    }

    func nearestUVIndex(to date: Date) -> Double? {
        nearestIndex(to: date).flatMap { uvIndex?[safe: $0] ?? nil }
    }

    private func nearestIndex(to date: Date) -> Int? {
        guard !time.isEmpty else { return nil }
        return time.indices.min { abs(time[$0].timeIntervalSince(date)) < abs(time[$1].timeIntervalSince(date)) }
    }
}

private struct OpenMeteoDaily: Decodable {
    var time: [Date]
    var weatherCode: [Int?]?
    var temperature2mMax: [Double]?
    var temperature2mMin: [Double]?
    var precipitationSum: [Double]?
    var rainSum: [Double]?
    var snowfallSum: [Double]?
    var precipitationProbabilityMax: [Double?]?
    var sunrise: [Date?]?
    var sunset: [Date?]?

    enum CodingKeys: String, CodingKey {
        case time
        case weatherCode = "weather_code"
        case temperature2mMax = "temperature_2m_max"
        case temperature2mMin = "temperature_2m_min"
        case precipitationSum = "precipitation_sum"
        case rainSum = "rain_sum"
        case snowfallSum = "snowfall_sum"
        case precipitationProbabilityMax = "precipitation_probability_max"
        case sunrise
        case sunset
    }

    func entries() -> [DailyForecast] {
        time.indices.compactMap { index in
            guard let high = temperature2mMax?[safe: index],
                  let low = temperature2mMin?[safe: index]
            else { return nil }
            return DailyForecast(
                id: "\(Int(time[index].timeIntervalSince1970))",
                date: time[index],
                highF: high,
                lowF: low,
                precipitationInches: precipitationSum?[safe: index] ?? 0,
                rainInches: rainSum?[safe: index] ?? 0,
                snowInches: (snowfallSum?[safe: index] ?? 0) / 2.54,
                precipitationProbability: precipitationProbabilityMax?[safe: index] ?? nil,
                weatherCode: weatherCode?[safe: index] ?? nil,
                sunrise: sunrise?[safe: index] ?? nil,
                sunset: sunset?[safe: index] ?? nil
            )
        }
    }
}

private struct NWSAlertResponse: Decodable {
    var features: [NWSAlertFeature]
}

private struct NWSAlertFeature: Decodable {
    var id: String
    var properties: NWSAlertProperties
}

private struct NWSAlertProperties: Decodable {
    var event: String
    var headline: String?
    var severity: String?
    var urgency: String?
    var areaDesc: String?
    var description: String?
    var instruction: String?
    var effective: String?
    var ends: String?
}

private struct RainViewerResponse: Decodable {
    var host: String
    var radar: RainViewerRadar
}

private struct RainViewerRadar: Decodable {
    var past: [RainViewerFrame]
    var nowcast: [RainViewerFrame]?
}

private struct RainViewerFrame: Decodable {
    var time: Int
    var path: String
}

private extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}

extension JSONEncoder {
    static var withWeatherDates: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return encoder
    }
}

extension JSONDecoder {
    static var withWeatherDates: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
}
