import Foundation

struct SavedItem: Codable, Identifiable {
    var id: String
    var place: OrbitPlace?
    var image: OrbitImage?
    var collection: String
    var created: Date
}

struct SavedState: Codable {
    var items: [SavedItem] = []
    var history: [OrbitPlace] = []
}

protocol OrbitPersistence {
    func load() -> SavedState
    func save(_ state: SavedState)
}

struct DefaultsPersistence: OrbitPersistence {
    var defaults: UserDefaults = .standard
    var key = "orbit.saved.v1"

    func load() -> SavedState {
        guard let data = defaults.data(forKey: key),
              let state = try? JSONDecoder().decode(SavedState.self, from: data) else { return SavedState() }
        return state
    }

    func save(_ state: SavedState) {
        guard let data = try? JSONEncoder().encode(state) else { return }
        defaults.set(data, forKey: key)
    }
}

