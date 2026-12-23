import SwiftUI
import CoreLocation
import MapboxMaps

enum MapboxService {
    static var isConfigured: Bool {
        Bundle.main.object(forInfoDictionaryKey: "MBXAccessToken") != nil
    }

    static func style(satellite: Bool) -> MapboxMaps.MapStyle {
        satellite ? .standardSatellite : .standard
    }
}

private final class MapCameraMemory {
    var center: CLLocationCoordinate2D?
    var zoom: CGFloat = 1
}

struct MapboxGlobe: View {
    var command: CameraCommand
    var selected: Coordinate
    var satellite: Bool
    var inspect: (Coordinate) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var viewport: Viewport = .styleDefault
    @State private var camera = MapCameraMemory()

    var body: some View {
        Map(viewport: $viewport) {
            StyleProjection(name: .globe)
            MapViewAnnotation(coordinate: selected.location) {
                Image(systemName: "location.north.circle.fill")
                    .font(.title2)
                    .foregroundStyle(OrbitColor.cyan)
                    .background(Circle().fill(OrbitColor.surface))
                    .accessibilityHidden(true)
            }
        }
        .mapStyle(MapboxService.style(satellite: satellite))
        .onMapTapGesture { context in
            let c = context.coordinate
            inspect(Coordinate(latitude: c.latitude, longitude: c.longitude))
        }
        .onCameraChanged { event in
            camera.center = event.cameraState.center
            camera.zoom = event.cameraState.zoom
        }
        .onAppear { move(animated: false) }
        .onChange(of: command) { _ in move(animated: !reduceMotion) }
        .accessibilityLabel(L10n.text("globe.interactive"))
    }

    private func move(animated: Bool) {
        let target: Viewport
        if let delta = command.zoomDelta {
            target = .camera(center: camera.center ?? command.coordinate.location,
                             zoom: min(20, max(0, camera.zoom + CGFloat(delta))))
        } else {
            target = .camera(center: command.coordinate.location, zoom: command.zoom)
        }
        if animated {
            withViewportAnimation(.easeIn(duration: 0.8)) { viewport = target }
        } else {
            viewport = target
        }
    }
}

