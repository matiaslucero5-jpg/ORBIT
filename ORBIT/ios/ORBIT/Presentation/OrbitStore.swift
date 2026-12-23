import SwiftUI

enum Destination: String, CaseIterable, Identifiable {
    case globe, discover, timeline, saved
    var id: String { rawValue }
    var title: String { L10n.text("nav." + rawValue) }
    var icon: String {
        switch self {
        case .globe: return "globe.americas.fill"
        case .discover: return "sparkle.magnifyingglass"
        case .timeline: return "clock.arrow.circlepath"
        case .saved: return "bookmark.fill"
        }
    }
}

struct CameraCommand: Equatable {
    var id = UUID()
    var coordinate: Coordinate
    var zoom: Double
    var zoomDelta: Double? = nil
}

@MainActor
final class OrbitStore: ObservableObject {
    @Published var destination: Destination = .globe
    @Published var selected = OrbitPlace(id: "city-1159151559", name: "Buenos Aires", nameEs: "Buenos Aires",
                                         region: "Argentina", kind: .city,
                                         latitude: -34.610715, longitude: -58.432513)
    @Published var command = CameraCommand(coordinate: Coordinate(latitude: -24, longitude: -48), zoom: 1)
    @Published var selectedImage: OrbitImage?
    @Published var saved: SavedState
    @Published var language: OrbitLanguage
    @Published var notice: String?
    @Published var showSearch = false
    @Published var layer: GlobeLayer = MapboxService.isConfigured ? .satellite : .earth
    private var searchDestination: Destination = .globe

    let search: any PlaceSearching
    private let persistence: OrbitPersistence

    init(persistence: OrbitPersistence = DefaultsPersistence(), search: (any PlaceSearching)? = nil) {
        self.persistence = persistence
        self.search = search ?? PlaceSearchService()
        saved = persistence.load()
        language = L10n.language
    }

    func setLanguage(_ value: OrbitLanguage) {
        L10n.language = value
        language = value
    }

    func open(_ place: OrbitPlace, navigate: Bool = true) {
        let target = showSearch ? searchDestination : .globe
        selected = place
        selectedImage = nil
        command = CameraCommand(coordinate: place.coordinate, zoom: place.kind == .country ? 2 : 5)
        saved.history.removeAll { $0.id == place.id }
        saved.history.insert(place, at: 0)
        saved.history = Array(saved.history.prefix(30))
        persist()
        showSearch = false
        if navigate { destination = target }
    }

    func openSearch(for destination: Destination = .globe) {
        searchDestination = destination
        showSearch = true
    }

    func inspect(_ coordinate: Coordinate) {
        guard coordinate.isValid else { return }
        selected = .point(coordinate)
        selectedImage = nil
    }

    func showOnGlobe(_ image: OrbitImage) {
        let b = image.bounds
        let lon = b.west <= b.east ? (b.west + b.east) / 2 : (b.west + b.east + 360) / 2
        let coordinate = Coordinate(latitude: (b.south + b.north) / 2, longitude: lon > 180 ? lon - 360 : lon)
        selected = .point(coordinate)
        selectedImage = image
        command = CameraCommand(coordinate: coordinate, zoom: 5)
        destination = .globe
    }

    func zoom(_ delta: Double) {
        command = CameraCommand(coordinate: command.coordinate, zoom: min(8, max(0, command.zoom + delta)),
                                zoomDelta: delta)
    }

    func center(_ coordinate: Coordinate) {
        selected = .point(coordinate)
        selectedImage = nil
        command = CameraCommand(coordinate: coordinate, zoom: 5)
        destination = .globe
    }

    func contains(place: OrbitPlace) -> Bool { saved.items.contains { $0.id == "place:" + place.id } }
    func contains(image: OrbitImage) -> Bool { saved.items.contains { $0.id == "image:" + image.provider + ":" + image.id } }

    func toggle(place: OrbitPlace) {
        let id = "place:" + place.id
        if contains(place: place) { remove(id) }
        else {
            saved.items.insert(SavedItem(id: id, place: place, image: nil, collection: "", created: Date()), at: 0)
            persist()
        }
    }

    func toggle(image: OrbitImage) {
        let id = "image:" + image.provider + ":" + image.id
        if contains(image: image) { remove(id) }
        else {
            saved.items.insert(SavedItem(id: id, place: nil, image: image, collection: "", created: Date()), at: 0)
            persist()
        }
    }

    func remove(_ id: String) {
        saved.items.removeAll { $0.id == id }
        persist()
    }

    func organize(_ id: String, collection: String) {
        guard let index = saved.items.firstIndex(where: { $0.id == id }) else { return }
        saved.items[index].collection = String(collection.trimmingCharacters(in: .whitespacesAndNewlines).prefix(60))
        persist()
    }

    func clearHistory() { saved.history = []; persist() }
    private func persist() { persistence.save(saved) }
}

enum GlobeLayer: String, CaseIterable, Identifiable {
    case earth, map, satellite
    var id: String { rawValue }
    var title: String { L10n.text("layer." + rawValue) }
}

