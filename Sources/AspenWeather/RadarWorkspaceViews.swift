import SwiftUI

struct LiveRadarWorkspacePage: View {
    @EnvironmentObject private var store: WeatherStore
    @State private var scrubberValue = 0.0

    var body: some View {
        RadarPageShell(title: "Radar", subtitle: "Live RainViewer radar map with saved locations, alerts, animation, and source state.", symbol: "map.fill") {
            ZStack(alignment: .topLeading) {
                RadarMapView(
                    centerLocation: store.selectedLocation ?? store.snapshot?.location,
                    savedLocations: store.savedLocations,
                    risks: store.savedLocationRisks,
                    selectedFrame: store.selectedRadarFrame,
                    radarOpacity: store.radarSettings.defaultRadarOpacity,
                    radarLayerEnabled: store.radarLayerEnabled,
                    savedLocationsEnabled: store.savedLocationsLayerEnabled,
                    currentLocationEnabled: store.currentLocationLayerEnabled,
                    alertLayerEnabled: store.alertLayerEnabled,
                    alertPolygons: store.alertPolygons,
                    terrainEnabled: store.radarLayers.first(where: { $0.type == .terrain })?.isEnabled == true
                )
                .frame(minHeight: 640)
                .clipShape(RoundedRectangle(cornerRadius: 8))
                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Color.primary.opacity(0.10)))

                RadarFloatingStatus()
                    .padding(16)

                VStack {
                    HStack {
                        Spacer()
                        RadarAlertBadge()
                            .padding(16)
                    }
                    Spacer()
                    HStack(alignment: .bottom) {
                        RadarTimelineControl(scrubberValue: $scrubberValue)
                            .frame(maxWidth: 760)
                        Spacer()
                        RadarLayerMiniDrawer()
                            .frame(width: 300)
                    }
                    .padding(16)
                }
            }
            .onAppear {
                scrubberValue = Double(currentFrameIndex)
                store.isRadarPlaying = store.radarSettings.autoPlayRadarOnOpen && !store.radarSettings.reduceMotionMode && !store.radarSettings.lowPowerMode
            }
            .onDisappear {
                store.isRadarPlaying = false
            }
            .onReceive(Timer.publish(every: store.radarSettings.defaultAnimationSpeed.interval, on: .main, in: .common).autoconnect()) { _ in
                guard store.isRadarPlaying, !store.radarSettings.reduceMotionMode, !store.radarSettings.lowPowerMode else { return }
                store.stepRadarForward()
                scrubberValue = Double(currentFrameIndex)
            }
            RadarStateCards()
        }
    }

    private var currentFrameIndex: Int {
        guard let selected = store.selectedRadarFrame,
              let index = store.radarLoopFrames.firstIndex(where: { $0.id == selected.id })
        else { return 0 }
        return index
    }
}

struct StormMapPage: View {
    @EnvironmentObject private var store: WeatherStore

    var body: some View {
        RadarPageShell(title: "Storm Map", subtitle: "Conservative storm movement and nearby precipitation analysis.", symbol: "cloud.bolt.rain.fill") {
            RadarMapView(
                centerLocation: store.selectedLocation ?? store.snapshot?.location,
                savedLocations: store.savedLocations,
                risks: store.savedLocationRisks,
                selectedFrame: store.selectedRadarFrame,
                radarOpacity: store.radarSettings.defaultRadarOpacity,
                radarLayerEnabled: store.radarLayerEnabled,
                savedLocationsEnabled: store.savedLocationsLayerEnabled,
                currentLocationEnabled: store.currentLocationLayerEnabled,
                alertLayerEnabled: store.alertLayerEnabled,
                alertPolygons: store.alertPolygons,
                terrainEnabled: false
            )
            .frame(minHeight: 430)
            .clipShape(RoundedRectangle(cornerRadius: 8))
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 320), spacing: 14)], spacing: 14) {
                RadarPanel(title: "Storm Overview", symbol: "cloud.rain.fill", tint: .blue) {
                    if let motion = store.radarMotionEstimate {
                        RadarMetricPair(label: "Precip nearby", value: motion.approachingLocation ? "Possible" : "Not supported")
                        RadarMetricPair(label: "Direction", value: motion.movementDirection)
                        RadarMetricPair(label: "Arrival", value: radarWindow(motion.estimatedArrivalStart, motion.estimatedArrivalEnd))
                        RadarMetricPair(label: "Confidence", value: motion.confidence)
                        Text(motion.explanation)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else {
                        RadarEmptyInline("Load radar frames to estimate storm movement.")
                    }
                }
                RadarPanel(title: "Nearby Weather Threats", symbol: "exclamationmark.triangle.fill", tint: .orange) {
                    RadarThreatList()
                }
                RadarPanel(title: "Storm Movement", symbol: "arrow.up.right.circle.fill", tint: .purple) {
                    if let motion = store.radarMotionEstimate {
                        RadarMetricPair(label: "Trend", value: motion.approachingLocation ? "Approaching" : motion.movingAwayFromLocation ? "Moving away" : "Unclear")
                        RadarMetricPair(label: "Speed", value: motion.estimatedSpeedMph.map { WeatherFormatters.wind($0) } ?? "Unavailable")
                        RadarMetricPair(label: "Source", value: motion.source)
                        if motion.isEstimated {
                            RadarPill(text: "Estimated", tint: .orange)
                        }
                    }
                }
            }
            RadarPanel(title: "Saved Location Watchlist", symbol: "mappin.and.ellipse", tint: .green) {
                SavedLocationRiskRows()
            }
        }
    }
}

struct AlertMapPage: View {
    @EnvironmentObject private var store: WeatherStore

    var body: some View {
        RadarPageShell(title: "Alert Map", subtitle: "Official alert polygons when available, with county/zone fallback cards.", symbol: "exclamationmark.octagon.fill") {
            RadarMapView(
                centerLocation: store.selectedLocation ?? store.snapshot?.location,
                savedLocations: store.savedLocations,
                risks: store.savedLocationRisks,
                selectedFrame: nil,
                radarOpacity: 0,
                radarLayerEnabled: false,
                savedLocationsEnabled: true,
                currentLocationEnabled: true,
                alertLayerEnabled: true,
                alertPolygons: store.alertPolygons,
                terrainEnabled: false
            )
            .frame(minHeight: 440)
            .clipShape(RoundedRectangle(cornerRadius: 8))
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 330), spacing: 14)], spacing: 14) {
                RadarPanel(title: "Polygon Status", symbol: "map.fill", tint: store.alertPolygons.isEmpty ? .orange : .green) {
                    RadarMetricPair(label: "Active alerts", value: "\(store.alerts.count)")
                    RadarMetricPair(label: "Polygons loaded", value: "\(store.alertPolygons.count)")
                    RadarMetricPair(label: "Impacted saved locations", value: "\(Set(store.alertPolygons.flatMap(\.affectedLocations)).count)")
                    if store.alertPolygons.isEmpty && !store.alerts.isEmpty {
                        Text("NWS did not provide polygon geometry for the active alert response. Showing alert-card fallback.")
                            .font(.caption)
                            .foregroundStyle(.orange)
                    }
                }
                RadarPanel(title: "Locations Impacted", symbol: "mappin.circle.fill", tint: .red) {
                    let impacted = Array(Set(store.alertPolygons.flatMap(\.affectedLocations))).sorted()
                    if impacted.isEmpty {
                        RadarEmptyInline("No saved location is inside a loaded alert polygon.")
                    } else {
                        ForEach(impacted, id: \.self) { name in
                            Label(name, systemImage: "exclamationmark.triangle.fill")
                        }
                    }
                }
            }
            RadarPanel(title: "Alert Details", symbol: "list.bullet.rectangle.fill", tint: .orange) {
                if !store.alertPolygons.isEmpty {
                    VStack(spacing: 10) {
                        ForEach(store.alertPolygons) { polygon in
                            AlertPolygonRow(polygon: polygon)
                        }
                    }
                } else if !store.alerts.isEmpty {
                    VStack(spacing: 10) {
                        ForEach(store.alerts) { alert in
                            AlertFallbackRow(alert: alert)
                        }
                    }
                } else {
                    RadarEmptyInline("No active alerts are loaded for the selected location.")
                }
            }
        }
    }
}

struct SavedLocationRiskMapPage: View {
    @EnvironmentObject private var store: WeatherStore

    var body: some View {
        RadarPageShell(title: "Saved Location Risk Map", subtitle: "Weather risk markers for every saved location with honest data coverage.", symbol: "mappin.and.ellipse.circle.fill") {
            RadarMapView(
                centerLocation: store.selectedLocation ?? store.snapshot?.location,
                savedLocations: store.savedLocations,
                risks: store.savedLocationRisks,
                selectedFrame: store.selectedRadarFrame,
                radarOpacity: store.radarSettings.defaultRadarOpacity * 0.75,
                radarLayerEnabled: store.radarLayerEnabled,
                savedLocationsEnabled: true,
                currentLocationEnabled: true,
                alertLayerEnabled: store.alertLayerEnabled,
                alertPolygons: store.alertPolygons,
                terrainEnabled: false
            )
            .frame(minHeight: 440)
            .clipShape(RoundedRectangle(cornerRadius: 8))
            RadarPanel(title: "Location Risk", symbol: "shield.lefthalf.filled", tint: .green) {
                SavedLocationRiskRows()
            }
        }
    }
}

struct RadarTimelinePage: View {
    @EnvironmentObject private var store: WeatherStore

    var body: some View {
        RadarPageShell(title: "Radar Timeline", subtitle: "Radar history, frame changes, alert events, and saved-location risk changes.", symbol: "film.stack.fill") {
            RadarPanel(title: "Radar Movement Summary", symbol: "arrow.triangle.2.circlepath", tint: .purple) {
                if let motion = store.radarMotionEstimate {
                    Text(motion.explanation)
                        .foregroundStyle(.secondary)
                    RadarMetricPair(label: "Confidence", value: motion.confidence)
                    RadarMetricPair(label: "Estimated arrival", value: radarWindow(motion.estimatedArrivalStart, motion.estimatedArrivalEnd))
                } else {
                    RadarEmptyInline("Radar movement could not be confidently estimated.")
                }
            }
            RadarPanel(title: "Frame Comparison", symbol: "rectangle.stack.fill", tint: .blue) {
                if store.radarLoopFrames.isEmpty {
                    RadarEmptyInline("No radar frames are loaded.")
                } else {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 180), spacing: 10)], spacing: 10) {
                        ForEach(store.radarLoopFrames) { frame in
                            RadarFrameCard(frame: frame, isSelected: frame.id == store.selectedRadarFrame?.id)
                                .onTapGesture { store.selectRadarFrame(frame) }
                        }
                    }
                }
            }
            RadarPanel(title: "Timeline Events", symbol: "clock.arrow.circlepath", tint: .orange) {
                VStack(spacing: 10) {
                    ForEach(store.radarTimelineEvents) { event in
                        RadarTimelineRow(event: event)
                    }
                }
            }
        }
    }
}

struct MapLayersPage: View {
    @EnvironmentObject private var store: WeatherStore

    var body: some View {
        RadarPageShell(title: "Map Layers", subtitle: "Layer state, opacity, source labels, unsupported states, and provider errors.", symbol: "square.3.layers.3d.down.right") {
            RadarPanel(title: "Layer Controls", symbol: "slider.horizontal.3", tint: .blue) {
                HStack {
                    Text("Map layer preferences are persisted locally.")
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("Reset Layers") { store.resetRadarLayers() }
                    Button("Save") { store.saveRadarSettings() }
                        .buttonStyle(.borderedProminent)
                }
                VStack(spacing: 10) {
                    ForEach($store.radarLayers) { $layer in
                        RadarLayerEditor(layer: $layer)
                    }
                }
            }
        }
    }
}

struct RadarSettingsPage: View {
    @EnvironmentObject private var store: WeatherStore

    var body: some View {
        RadarPageShell(title: "Radar Settings", subtitle: "Animation, opacity, caching, source labels, estimated motion, and power controls.", symbol: "slider.horizontal.3") {
            RadarPanel(title: "Animation", symbol: "play.circle.fill", tint: .blue) {
                Picker("Default speed", selection: $store.radarSettings.defaultAnimationSpeed) {
                    ForEach(RadarLoopSpeed.allCases) { speed in
                        Text(speed.title).tag(speed)
                    }
                }
                Picker("Loop duration", selection: $store.radarSettings.defaultLoopDuration) {
                    ForEach(RadarLoopRange.allCases) { range in
                        Text(range.title).tag(range)
                    }
                }
                RadarSlider(title: "Default opacity", value: $store.radarSettings.defaultRadarOpacity, range: 0.1...1.0, format: "opacity")
                Toggle("Auto-play radar on open", isOn: $store.radarSettings.autoPlayRadarOnOpen)
                Toggle("Reduce motion mode", isOn: $store.radarSettings.reduceMotionMode)
                Toggle("Low power mode", isOn: $store.radarSettings.lowPowerMode)
            }
            RadarPanel(title: "Map Content", symbol: "map.fill", tint: .green) {
                Toggle("Show saved locations", isOn: $store.radarSettings.showSavedLocationsOnRadar)
                Toggle("Show alert polygons", isOn: $store.radarSettings.showAlertPolygons)
                Toggle("Show current location", isOn: $store.radarSettings.showCurrentLocation)
                Toggle("Show source labels", isOn: $store.radarSettings.showSourceLabels)
                Toggle("Use estimated storm motion", isOn: $store.radarSettings.useEstimatedStormMotion)
                Toggle("Show confidence labels", isOn: $store.radarSettings.showConfidenceLabels)
            }
            RadarPanel(title: "Cache And Provider", symbol: "externaldrive.fill", tint: .purple) {
                Toggle("Cache radar metadata", isOn: $store.radarSettings.cacheRadarFrames)
                RadarSlider(title: "Cache size limit", value: $store.radarSettings.radarCacheSizeLimitMB, range: 5...100, format: "MB")
                RadarSlider(title: "Refresh interval", value: $store.radarSettings.refreshIntervalMinutes, range: 5...60, format: "min")
                RadarMetricPair(label: "Preferred provider", value: store.radarSettings.preferredRadarProvider)
                Button("Save Radar Settings") { store.saveRadarSettings() }
                    .buttonStyle(.borderedProminent)
            }
        }
    }
}

struct TodayRadarPreviewGrid: View {
    @EnvironmentObject private var store: WeatherStore

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 300), spacing: 14)], spacing: 14) {
            RadarPanel(title: "Live Radar Preview", symbol: "map.fill", tint: .blue) {
                RadarMapView(
                    centerLocation: store.selectedLocation ?? store.snapshot?.location,
                    savedLocations: store.savedLocations,
                    risks: store.savedLocationRisks,
                    selectedFrame: store.selectedRadarFrame,
                    radarOpacity: store.radarSettings.defaultRadarOpacity,
                    radarLayerEnabled: store.radarLayerEnabled,
                    savedLocationsEnabled: false,
                    currentLocationEnabled: true,
                    alertLayerEnabled: false,
                    alertPolygons: [],
                    terrainEnabled: false
                )
                .frame(height: 180)
                .clipShape(RoundedRectangle(cornerRadius: 8))
                RadarMetricPair(label: "Frame", value: WeatherFormatters.shortTime(store.selectedRadarFrame?.timestamp))
                Button {
                    store.selectedSection = .radar
                } label: {
                    Label("Open Radar", systemImage: "map.fill")
                }
            }
            RadarPanel(title: "Rain Approaching", symbol: "cloud.rain.fill", tint: .cyan) {
                if let motion = store.radarMotionEstimate {
                    RadarMetricPair(label: "Status", value: motion.approachingLocation ? "Possible" : "Unclear")
                    RadarMetricPair(label: "Arrival", value: radarWindow(motion.estimatedArrivalStart, motion.estimatedArrivalEnd))
                    RadarMetricPair(label: "Confidence", value: motion.confidence)
                    Text(motion.explanation)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    RadarEmptyInline("Radar motion estimate unavailable.")
                }
            }
            RadarPanel(title: "Saved Location Risk", symbol: "shield.lefthalf.filled", tint: .orange) {
                if let highest = highestRisk(store.savedLocationRisks), let location = store.savedLocations.first(where: { $0.id == highest.locationId }) {
                    RadarMetricPair(label: "Watch first", value: location.displayName)
                    RadarMetricPair(label: "Risk", value: highest.riskLabel)
                    RadarMetricPair(label: "Alerts", value: "\(highest.alertCount)")
                    Text(highest.explanation)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    RadarEmptyInline("No saved location risk is available yet.")
                }
            }
            RadarPanel(title: "Alert Map Preview", symbol: "exclamationmark.octagon.fill", tint: .red) {
                RadarMetricPair(label: "Active alerts", value: "\(store.alerts.count)")
                RadarMetricPair(label: "Alert polygons", value: "\(store.alertPolygons.count)")
                RadarMetricPair(label: "Impacted saved", value: "\(Set(store.alertPolygons.flatMap(\.affectedLocations)).count)")
            }
            RadarPanel(title: "Storm Movement", symbol: "arrow.up.right.circle.fill", tint: .purple) {
                RadarMetricPair(label: "Trend", value: store.radarMotionEstimate?.approachingLocation == true ? "Approaching" : "Unclear")
                RadarMetricPair(label: "Direction", value: store.radarMotionEstimate?.movementDirection ?? "Unknown")
                RadarMetricPair(label: "Confidence", value: store.radarMotionEstimate?.confidence ?? "Unavailable")
            }
        }
    }
}

private struct RadarFloatingStatus: View {
    @EnvironmentObject private var store: WeatherStore

    var body: some View {
        RadarGlass {
            VStack(alignment: .leading, spacing: 8) {
                Text(store.primaryLocationName)
                    .font(.headline)
                Text("Frame \(WeatherFormatters.shortTime(store.selectedRadarFrame?.timestamp))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if let frame = store.selectedRadarFrame {
                    RadarPill(text: frame.frameType.rawValue.capitalized, tint: frame.isNowcast ? .purple : .blue)
                }
                if let error = store.radarProviderError {
                    Text(error)
                        .font(.caption)
                        .foregroundStyle(.orange)
                        .lineLimit(2)
                }
            }
        }
    }
}

private struct RadarAlertBadge: View {
    @EnvironmentObject private var store: WeatherStore

    var body: some View {
        RadarGlass {
            HStack(spacing: 10) {
                Image(systemName: store.alerts.isEmpty ? "checkmark.shield.fill" : "exclamationmark.triangle.fill")
                    .foregroundStyle(store.alerts.isEmpty ? .green : .orange)
                VStack(alignment: .leading) {
                    Text(store.alerts.isEmpty ? "No active alerts" : "\(store.alerts.count) active alert\(store.alerts.count == 1 ? "" : "s")")
                        .font(.headline)
                    Text("\(store.alertPolygons.count) polygons loaded")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }
}

private struct RadarTimelineControl: View {
    @EnvironmentObject private var store: WeatherStore
    @Binding var scrubberValue: Double

    var body: some View {
        RadarGlass {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Button {
                        store.isRadarPlaying.toggle()
                    } label: {
                        Image(systemName: store.isRadarPlaying ? "pause.fill" : "play.fill")
                    }
                    Button {
                        store.stepRadarBackward()
                        scrubberValue = Double(frameIndex)
                    } label: {
                        Image(systemName: "backward.frame.fill")
                    }
                    Button {
                        store.stepRadarForward()
                        scrubberValue = Double(frameIndex)
                    } label: {
                        Image(systemName: "forward.frame.fill")
                    }
                    Picker("", selection: $store.radarSettings.defaultAnimationSpeed) {
                        ForEach(RadarLoopSpeed.allCases) { speed in
                            Text(speed.title).tag(speed)
                        }
                    }
                    .frame(width: 120)
                    Picker("", selection: $store.radarSettings.defaultLoopDuration) {
                        ForEach(RadarLoopRange.allCases) { range in
                            Text(range.title).tag(range)
                        }
                    }
                    .frame(width: 160)
                    Spacer()
                    Text(WeatherFormatters.shortTime(store.selectedRadarFrame?.timestamp))
                        .font(.callout.monospacedDigit())
                }
                if store.radarLoopFrames.count > 1 {
                    Slider(value: Binding(get: {
                        scrubberValue
                    }, set: { value in
                        scrubberValue = value
                        let index = min(max(Int(round(value)), 0), store.radarLoopFrames.count - 1)
                        store.selectRadarFrame(store.radarLoopFrames[index])
                    }), in: 0...Double(store.radarLoopFrames.count - 1), step: 1)
                }
                RadarSlider(title: "Opacity", value: $store.radarSettings.defaultRadarOpacity, range: 0.1...1.0, format: "opacity")
            }
        }
    }

    private var frameIndex: Int {
        guard let frame = store.selectedRadarFrame, let index = store.radarLoopFrames.firstIndex(where: { $0.id == frame.id }) else { return 0 }
        return index
    }
}

private struct RadarLayerMiniDrawer: View {
    @EnvironmentObject private var store: WeatherStore

    var body: some View {
        RadarGlass {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("Layers")
                        .font(.headline)
                    Spacer()
                    Button {
                        store.selectedSection = .mapLayers
                    } label: {
                        Image(systemName: "slider.horizontal.3")
                    }
                }
                ForEach(store.radarLayers.prefix(5)) { layer in
                    Toggle(layer.name, isOn: binding(for: layer.id))
                        .disabled(!layer.isSupported)
                }
            }
        }
    }

    private func binding(for id: String) -> Binding<Bool> {
        Binding {
            store.radarLayers.first(where: { $0.id == id })?.isEnabled ?? false
        } set: { isEnabled in
            guard let index = store.radarLayers.firstIndex(where: { $0.id == id }) else { return }
            store.radarLayers[index].isEnabled = isEnabled
        }
    }
}

private struct RadarStateCards: View {
    @EnvironmentObject private var store: WeatherStore

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 260), spacing: 12)], spacing: 12) {
            RadarPanel(title: "Provider", symbol: "antenna.radiowaves.left.and.right", tint: store.radarFrames.isEmpty ? .orange : .green) {
                RadarMetricPair(label: "Source", value: store.selectedRadarFrame?.provider ?? "RainViewer")
                RadarMetricPair(label: "Frames", value: "\(store.radarFrames.count)")
                RadarMetricPair(label: "Last update", value: WeatherFormatters.shortTime(store.radarFrames.last?.timestamp))
                if store.radarFrames.first?.isCached == true {
                    RadarPill(text: "Cached radar only", tint: .blue)
                }
            }
            RadarPanel(title: "Motion Estimate", symbol: "arrow.triangle.2.circlepath", tint: .purple) {
                if let motion = store.radarMotionEstimate {
                    RadarMetricPair(label: "Status", value: motion.approachingLocation ? "Approaching" : "Unclear")
                    RadarMetricPair(label: "Arrival", value: radarWindow(motion.estimatedArrivalStart, motion.estimatedArrivalEnd))
                    RadarMetricPair(label: "Confidence", value: motion.confidence)
                } else {
                    RadarEmptyInline("Motion estimate unavailable.")
                }
            }
        }
    }
}

private struct RadarThreatList: View {
    @EnvironmentObject private var store: WeatherStore

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(store.daily.first?.rainInches ?? 0 >= 0.5 ? "Heavy rain signal in daily forecast" : "No heavy rain signal in daily forecast", systemImage: "cloud.rain.fill")
            Label(store.daily.first?.snowInches ?? 0 >= 0.5 ? "Snow signal in daily forecast" : "No snow signal in daily forecast", systemImage: "snowflake")
            Label(store.alerts.contains(where: \.isSevere) ? "Severe alert active" : "No official severe alert active", systemImage: "exclamationmark.triangle.fill")
            Label(store.alerts.contains { $0.event.lowercased().contains("flood") } ? "Flood alert active" : "No flood alert active", systemImage: "water.waves")
            Label(store.alerts.contains { $0.event.lowercased().contains("winter") } ? "Winter weather alert active" : "No winter alert active", systemImage: "wind.snow")
        }
    }
}

private struct SavedLocationRiskRows: View {
    @EnvironmentObject private var store: WeatherStore

    var body: some View {
        if store.savedLocationRisks.isEmpty {
            RadarEmptyInline("No saved locations are available for risk scoring.")
        } else {
            VStack(spacing: 10) {
                ForEach(store.savedLocationRisks) { risk in
                    let location = store.savedLocations.first { $0.id == risk.locationId }
                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: "mappin.circle.fill")
                            .foregroundStyle(riskTint(risk.riskLabel))
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(location?.displayName ?? risk.locationId)
                                    .font(.headline)
                                RadarPill(text: risk.riskLabel, tint: riskTint(risk.riskLabel))
                            }
                            Text(risk.explanation)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            HStack {
                                Text("Alerts \(risk.alertCount)")
                                Text("Threat \(risk.weatherThreatScore.map { String($0) } ?? "not loaded")")
                                Text("Comfort \(risk.comfortScore.map { String($0) } ?? "not loaded")")
                            }
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button("Open") {
                            store.openFullForecast(for: risk.locationId)
                        }
                    }
                    .padding(10)
                    .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
                }
            }
        }
    }
}

private struct RadarFrameCard: View {
    let frame: RadarFrame
    let isSelected: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: frame.isNowcast ? "sparkles" : "clock.fill")
                Text(WeatherFormatters.shortTime(frame.timestamp))
                    .font(.headline.monospacedDigit())
            }
            Text(frame.frameType.rawValue.capitalized)
                .font(.caption.weight(.semibold))
                .foregroundStyle(frame.isNowcast ? .purple : .blue)
            Text(frame.attribution)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background((isSelected ? Color.accentColor.opacity(0.16) : Color(nsColor: .controlBackgroundColor)), in: RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(isSelected ? Color.accentColor : Color.primary.opacity(0.08)))
    }
}

private struct AlertPolygonRow: View {
    let polygon: MapAlertPolygon

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(polygon.title)
                    .font(.headline)
                Spacer()
                RadarPill(text: polygon.severity, tint: alertTint(polygon.severity))
            }
            Text(polygon.description)
                .foregroundStyle(.secondary)
                .lineLimit(4)
            if let instruction = polygon.instruction, !instruction.isEmpty {
                Text(instruction)
                    .font(.caption.weight(.semibold))
            }
            RadarMetricPair(label: "Affected saved locations", value: polygon.affectedLocations.isEmpty ? "None matched" : polygon.affectedLocations.joined(separator: ", "))
        }
        .padding(10)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
    }
}

private struct AlertFallbackRow: View {
    let alert: WeatherAlert

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(alert.event)
                    .font(.headline)
                Spacer()
                RadarPill(text: alert.severity, tint: alertTint(alert.severity))
            }
            Text(alert.headline)
                .foregroundStyle(.secondary)
            Text("Polygon unavailable. Area: \(alert.area)")
                .font(.caption)
                .foregroundStyle(.orange)
        }
        .padding(10)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
    }
}

private struct RadarTimelineRow: View {
    let event: RadarTimelineEvent

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: event.isEstimated ? "questionmark.circle.fill" : "checkmark.circle.fill")
                .foregroundStyle(event.isEstimated ? .orange : .green)
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(WeatherFormatters.shortTime(event.timestamp))
                        .font(.headline.monospacedDigit())
                    Text(event.title)
                        .font(.headline)
                }
                Text(event.detail)
                    .foregroundStyle(.secondary)
                Text("\(event.source) - \(event.confidence)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if !event.affectedLocations.isEmpty {
                    Text("Affected: \(event.affectedLocations.joined(separator: ", "))")
                        .font(.caption)
                }
            }
            Spacer()
        }
        .padding(10)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
    }
}

private struct RadarLayerEditor: View {
    @Binding var layer: RadarLayer

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Toggle(layer.name, isOn: $layer.isEnabled)
                    .disabled(!layer.isSupported)
                    .font(.headline)
                Spacer()
                RadarPill(text: layer.isSupported ? "Supported" : "Unsupported", tint: layer.isSupported ? .green : .orange)
            }
            RadarMetricPair(label: "Source", value: layer.provider)
            RadarSlider(title: "Opacity", value: $layer.opacity, range: 0.05...1, format: "opacity")
            RadarMetricPair(label: "Last updated", value: WeatherFormatters.age(layer.lastUpdated))
            if let error = layer.errorMessage {
                Text(error)
                    .font(.caption)
                    .foregroundStyle(.orange)
            }
        }
        .padding(10)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
    }
}

private struct RadarSlider: View {
    let title: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    let format: String

    var body: some View {
        HStack {
            Text(title)
                .frame(width: 130, alignment: .leading)
            Slider(value: $value, in: range)
            Text(valueText)
                .frame(width: 76, alignment: .trailing)
                .font(.caption.monospacedDigit())
        }
    }

    private var valueText: String {
        switch format {
        case "opacity": "\(Int(value * 100))%"
        case "MB": "\(Int(value)) MB"
        case "min": "\(Int(value)) min"
        default: String(format: "%.1f", value)
        }
    }
}

private struct RadarPageShell<Content: View>: View {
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

private struct RadarPanel<Content: View>: View {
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

private struct RadarGlass<Content: View>: View {
    let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        content
            .padding(12)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Color.primary.opacity(0.10)))
            .shadow(color: .black.opacity(0.15), radius: 18, x: 0, y: 8)
    }
}

private struct RadarMetricPair: View {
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

private struct RadarPill: View {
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

private struct RadarEmptyInline: View {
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

private func radarWindow(_ start: Date?, _ end: Date?) -> String {
    guard let start else { return "Unavailable" }
    guard let end else { return WeatherFormatters.shortTime(start) }
    return "\(WeatherFormatters.shortTime(start)) - \(WeatherFormatters.shortTime(end))"
}

private func alertTint(_ severity: String) -> Color {
    let lower = severity.lowercased()
    if lower.contains("extreme") { return .purple }
    if lower.contains("severe") || lower.contains("warning") { return .red }
    if lower.contains("moderate") || lower.contains("watch") { return .orange }
    if lower.contains("minor") || lower.contains("advisory") { return .yellow }
    return .blue
}

private func riskTint(_ risk: String) -> Color {
    switch risk {
    case "Dangerous": .purple
    case "High Risk": .red
    case "Caution": .orange
    case "Watch": .yellow
    default: .green
    }
}

private func highestRisk(_ risks: [SavedLocationRisk]) -> SavedLocationRisk? {
    risks.max { riskRank($0.riskLabel) < riskRank($1.riskLabel) }
}

private func riskRank(_ label: String) -> Int {
    switch label {
    case "Dangerous": 5
    case "High Risk": 4
    case "Caution": 3
    case "Watch": 2
    default: 1
    }
}
