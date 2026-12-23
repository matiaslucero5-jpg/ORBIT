import SwiftUI

struct GlobeScreen: View {
    @ObservedObject var store: OrbitStore
    @StateObject private var location = LocationService()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 9) {
                OrbitMark()
                Text("ORBIT").font(.system(size: 25, weight: .bold, design: .default)).tracking(3)
                    .foregroundStyle(OrbitColor.text)
                Spacer()
                Text(L10n.text("brand.descriptor").uppercased())
                    .font(.caption2.weight(.bold)).tracking(1.4).foregroundStyle(OrbitColor.muted)
            }
            OrbitSearchBar { store.openSearch() }
            ZStack {
                if store.layer == .earth || !MapboxService.isConfigured {
                    OfflineGlobe(command: store.command, selected: store.selected.coordinate,
                                 reduceMotion: reduceMotion, inspect: store.inspect)
                        .accessibilityIdentifier("offlineGlobe")
                } else {
                    MapboxGlobe(command: store.command, selected: store.selected.coordinate,
                                satellite: store.layer == .satellite, inspect: store.inspect)
                        .accessibilityIdentifier("mapboxGlobe")
                }
                VStack {
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 5) {
                            layerMenu
                            if store.layer != .earth {
                                Text(L10n.text(store.layer == .satellite ? "credit.mapboxSatellite" : "credit.mapbox"))
                                    .font(.caption2).foregroundStyle(OrbitColor.muted)
                                    .padding(5).background(OrbitColor.background.opacity(0.8), in: Capsule())
                            }
                        }
                        Spacer()
                        VStack(spacing: 8) {
                            OrbitFloatingButton(icon: "location", label: L10n.text("action.location")) {
                                location.locate()
                            }
                            .accessibilityIdentifier("locationButton")
                            OrbitFloatingButton(icon: "plus", label: L10n.text("action.zoomIn")) { store.zoom(1) }
                            OrbitFloatingButton(icon: "minus", label: L10n.text("action.zoomOut")) { store.zoom(-1) }
                        }
                    }
                    Spacer()
                    if store.layer == .earth {
                        HStack {
                            Text(L10n.text("credit.naturalEarth"))
                                .font(.caption2).foregroundStyle(OrbitColor.muted)
                                .padding(5).background(OrbitColor.background.opacity(0.72), in: Capsule())
                            Spacer()
                        }
                    }
                }
                .padding(8)
            }
            .frame(minHeight: 235, maxHeight: .infinity)
            .clipShape(RoundedRectangle(cornerRadius: 22))
            selectionCard
        }
        .onReceive(location.$state) { state in
            switch state {
            case .located(let coordinate):
                store.center(coordinate)
                location.reset()
            case .denied:
                store.notice = L10n.text("location.denied")
                location.reset()
            case .unavailable:
                store.notice = L10n.text("location.unavailable")
                location.reset()
            default: break
            }
        }
    }

    private var layerMenu: some View {
        Menu {
            ForEach(GlobeLayer.allCases) { layer in
                Button {
                    if layer != .earth && !MapboxService.isConfigured {
                        store.notice = L10n.text("mapbox.unavailable")
                    } else {
                        store.layer = layer
                    }
                } label: {
                    if store.layer == layer { Label(layer.title, systemImage: "checkmark") }
                    else { Text(layer.title) }
                }
                .accessibilityIdentifier("layer." + layer.rawValue)
            }
        } label: {
            Label(L10n.text("action.layers"), systemImage: "square.3.layers.3d")
                .font(.caption.weight(.semibold))
                .foregroundStyle(OrbitColor.text)
                .padding(.horizontal, 12).frame(minHeight: 42)
                .background(OrbitColor.elevated.opacity(0.95), in: RoundedRectangle(cornerRadius: 14))
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(OrbitColor.border))
        }
        .accessibilityIdentifier("layerMenu")
    }

    private var selectionCard: some View {
        OrbitGlassCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(L10n.text("globe.selected").uppercased()).font(.caption2.weight(.bold))
                            .tracking(1.5).foregroundStyle(OrbitColor.cyan)
                        Text(store.selected.title).font(.title3.weight(.bold)).foregroundStyle(OrbitColor.text)
                        Text(store.selected.coordinate.display).font(.caption.monospacedDigit())
                            .foregroundStyle(OrbitColor.muted)
                    }
                    Spacer()
                    Button {
                        store.toggle(place: store.selected)
                    } label: {
                        Image(systemName: store.contains(place: store.selected) ? "bookmark.fill" : "bookmark")
                            .font(.title3).foregroundStyle(OrbitColor.blue)
                            .frame(width: 44, height: 44)
                    }
                    .accessibilityLabel(L10n.text("action.savePlace"))
                    .accessibilityIdentifier("savePlace")
                }
                if let image = store.selectedImage {
                    Label(image.provider + " · " + OrbitDate.display(image.acquired), systemImage: "calendar")
                        .font(.caption).foregroundStyle(OrbitColor.cyan)
                    Text(L10n.text("globe.basemapNote")).font(.caption2).foregroundStyle(OrbitColor.muted)
                }
                Button {
                    store.destination = .timeline
                } label: {
                    HStack {
                        Label(L10n.text("action.imagery"), systemImage: "clock.arrow.circlepath")
                        Spacer()
                        Image(systemName: "chevron.right").font(.caption.weight(.bold))
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(OrbitColor.text)
                    .padding(.horizontal, 12).frame(minHeight: 42)
                    .background(OrbitColor.elevated, in: RoundedRectangle(cornerRadius: 12))
                }
                .accessibilityIdentifier("openTimeline")
            }
            .padding(14)
        }
    }
}

