import MapKit
import SwiftUI

struct RadarMapView: NSViewRepresentable {
    var centerLocation: WeatherLocation?
    var savedLocations: [WeatherLocation]
    var risks: [SavedLocationRisk]
    var selectedFrame: RadarFrame?
    var radarOpacity: Double
    var radarLayerEnabled: Bool
    var savedLocationsEnabled: Bool
    var currentLocationEnabled: Bool
    var alertLayerEnabled: Bool
    var alertPolygons: [MapAlertPolygon]
    var terrainEnabled: Bool

    func makeNSView(context: Context) -> MKMapView {
        let mapView = MKMapView(frame: .zero)
        mapView.delegate = context.coordinator
        mapView.showsZoomControls = true
        mapView.showsScale = true
        mapView.pointOfInterestFilter = .includingAll
        mapView.mapType = terrainEnabled ? .hybrid : .standard
        if let centerLocation {
            mapView.setRegion(region(for: centerLocation), animated: false)
        }
        return mapView
    }

    func updateNSView(_ mapView: MKMapView, context: Context) {
        context.coordinator.radarOpacity = radarOpacity
        mapView.mapType = terrainEnabled ? .hybrid : .standard
        mapView.removeOverlays(mapView.overlays)
        mapView.removeAnnotations(mapView.annotations)

        if radarLayerEnabled, let selectedFrame {
            let overlay = MKTileOverlay(urlTemplate: selectedFrame.tileURLTemplate)
            overlay.canReplaceMapContent = false
            mapView.addOverlay(overlay, level: .aboveRoads)
        }

        if alertLayerEnabled {
            for polygon in alertPolygons {
                for ring in polygon.coordinates where ring.count > 2 {
                    var coords = ring.map { CLLocationCoordinate2D(latitude: $0.latitude, longitude: $0.longitude) }
                    let overlay = AlertPolygonOverlay(coordinates: &coords, count: coords.count)
                    overlay.alertSeverity = polygon.severity
                    mapView.addOverlay(overlay, level: .aboveLabels)
                }
            }
        }

        if savedLocationsEnabled {
            for location in savedLocations {
                let annotation = MKPointAnnotation()
                annotation.coordinate = CLLocationCoordinate2D(latitude: location.latitude, longitude: location.longitude)
                let risk = risks.first { $0.locationId == location.id }
                annotation.title = location.isHome ? "Home: \(location.displayName)" : location.displayName
                annotation.subtitle = risk.map { "\($0.riskLabel) - \($0.explanation)" } ?? "Saved location"
                mapView.addAnnotation(annotation)
            }
        }

        if currentLocationEnabled, let centerLocation {
            let annotation = MKPointAnnotation()
            annotation.coordinate = CLLocationCoordinate2D(latitude: centerLocation.latitude, longitude: centerLocation.longitude)
            annotation.title = "Selected: \(centerLocation.displayName)"
            annotation.subtitle = "Current weather focus"
            mapView.addAnnotation(annotation)
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    private func region(for location: WeatherLocation) -> MKCoordinateRegion {
        MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: location.latitude, longitude: location.longitude),
            span: MKCoordinateSpan(latitudeDelta: 2.2, longitudeDelta: 2.2)
        )
    }

    final class Coordinator: NSObject, MKMapViewDelegate {
        var radarOpacity: Double = 0.68

        func mapView(_ mapView: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
            if let tileOverlay = overlay as? MKTileOverlay {
                let renderer = MKTileOverlayRenderer(tileOverlay: tileOverlay)
                renderer.alpha = CGFloat(radarOpacity)
                return renderer
            }
            if let polygon = overlay as? AlertPolygonOverlay {
                let renderer = MKPolygonRenderer(polygon: polygon)
                let color = polygon.severityNSColor
                renderer.strokeColor = color.withAlphaComponent(0.95)
                renderer.fillColor = color.withAlphaComponent(0.20)
                renderer.lineWidth = 2
                return renderer
            }
            return MKOverlayRenderer(overlay: overlay)
        }
    }
}

final class AlertPolygonOverlay: MKPolygon {
    var alertSeverity: String = "Unknown"

    var severityNSColor: NSColor {
        let lower = alertSeverity.lowercased()
        if lower.contains("extreme") { return .systemPurple }
        if lower.contains("severe") || lower.contains("warning") { return .systemRed }
        if lower.contains("moderate") || lower.contains("watch") { return .systemOrange }
        if lower.contains("minor") || lower.contains("advisory") { return .systemYellow }
        return .systemBlue
    }
}
