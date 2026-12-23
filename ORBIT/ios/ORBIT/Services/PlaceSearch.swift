import Foundation
import MapKit

@MainActor
protocol PlaceSearching {
    func search(_ query: String) async throws -> [OrbitPlace]
    func featured(_ kind: PlaceKind?) -> [OrbitPlace]
}

@MainActor
final class PlaceSearchService: PlaceSearching {
    private let places: [OrbitPlace]
    private let offlineOnly: Bool

    init(bundle: Bundle = .main, offlineOnly: Bool = false) {
        self.offlineOnly = offlineOnly
        if let url = bundle.url(forResource: "places", withExtension: "json"),
           let data = try? Data(contentsOf: url),
           let decoded = try? JSONDecoder().decode([OrbitPlace].self, from: data) {
            places = decoded
        } else {
            places = []
        }
    }

    func featured(_ kind: PlaceKind? = nil) -> [OrbitPlace] {
        let featuredIDs = ["city-1159151559", "landmark-iguazu", "landmark-los-glaciares",
                           "landmark-grand-canyon", "country-ARG", "city-1159151609"]
        if let kind { return Array(places.filter { $0.kind == kind }.prefix(30)) }
        return featuredIDs.compactMap { id in places.first { $0.id == id } }
    }

    private func normalized(_ string: String) -> String {
        string.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    func search(_ query: String) async throws -> [OrbitPlace] {
        let text = normalized(query)
        guard !text.isEmpty else { return [] }
        if let coordinate = Coordinate.parse(query) { return [.point(coordinate)] }
        let local = places.filter {
            normalized($0.name).contains(text) || normalized($0.nameEs ?? "").contains(text)
        }.sorted {
            normalized($0.name).hasPrefix(text) && !normalized($1.name).hasPrefix(text)
        }
        let exact = local.contains { normalized($0.name) == text || normalized($0.nameEs ?? "") == text }
        if text.count < 3 || offlineOnly || exact { return Array(local.prefix(20)) }
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = query
        let search = MKLocalSearch(request: request)
        do {
            let response = try await withTaskCancellationHandler(operation: {
                try await search.start()
            }, onCancel: {
                Task { @MainActor in search.cancel() }
            })
            try Task.checkCancellation()
            let remote = response.mapItems.compactMap { item -> OrbitPlace? in
                let c = item.placemark.coordinate
                let coordinate = Coordinate(latitude: c.latitude, longitude: c.longitude)
                guard coordinate.isValid, let name = item.name, !name.isEmpty else { return nil }
                let region = [item.placemark.locality, item.placemark.country]
                    .compactMap { $0 }.joined(separator: ", ")
                let id = String(format: "mapkit-%.5f-%.5f", c.latitude, c.longitude)
                return OrbitPlace(id: id, name: name, nameEs: nil, region: region,
                                  kind: item.pointOfInterestCategory == nil ? .address : .landmark,
                                  latitude: c.latitude, longitude: c.longitude)
            }
            var seen = Set<String>()
            return Array((local + remote).filter {
                let key = String(format: "%.3f,%.3f", $0.latitude, $0.longitude)
                return seen.insert(key).inserted
            }.prefix(25))
        } catch {
            try Task.checkCancellation()
            if !local.isEmpty { return Array(local.prefix(20)) }
            throw error
        }
    }
}

