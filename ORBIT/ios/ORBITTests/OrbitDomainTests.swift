import XCTest
@testable import ORBIT

final class OrbitDomainTests: XCTestCase {
    func testCoordinateAndBounds() {
        XCTAssertNotNil(Coordinate.parse("-34.6, -58.4"))
        XCTAssertNil(Coordinate.parse("91, 0"))
        let area = GeoBounds(west: 175, south: -10, east: -175, north: 10)
        XCTAssertEqual(area.parts.count, 2)
        XCTAssertEqual(area.overlap(with: area), 1, accuracy: 0.0001)
        XCTAssertFalse(GeoBounds(west: 0, south: 1, east: 1, north: 0).isValid)
    }

    func testDatesAndRanking() throws {
        let now = try XCTUnwrap(OrbitDate.parse("2026-01-10T12:00:00Z"))
        XCTAssertNotNil(OrbitDate.parse("2026-01-10T12:00:00.123Z"))
        let bounds = GeoBounds(west: -60, south: -35, east: -58, north: -33)
        func image(_ id: String, age: Double, cloud: Double, gsd: Double) -> OrbitImage {
            OrbitImage(id: id, provider: "Copernicus", acquired: now.addingTimeInterval(-age * 86400),
                       processed: nil, retrieved: now, sensor: nil, gsd: gsd, cloud: cloud, bounds: bounds,
                       bands: [], preview: URL(string: "https://example.org/test.jpg"),
                       attribution: "Test fixture", source: nil)
        }
        let result = ImageryRanker.rank([image("new", age: 1, cloud: 99, gsd: 100),
                                         image("clear", age: 10, cloud: 0, gsd: 10)], area: bounds, now: now)
        XCTAssertEqual(result.first?.id, "clear")
        var invalid = image("invalid", age: 1, cloud: 101, gsd: 10)
        XCTAssertFalse(invalid.isValid)
        invalid.cloud = 0
        invalid.preview = nil
        XCTAssertTrue(ImageryRanker.rank([invalid], area: bounds, now: now).isEmpty)
    }

    func testSTACParsing() throws {
        let json = #"{"id":"fixture","bbox":[0,0,1,1],"properties":{"datetime":"2026-01-01T12:00:00Z","platform":"sentinel-2a","gsd":10,"eo:cloud_cover":12},"assets":{"thumbnail":{"href":"https://example.org/a.jpg"},"B04_10m":{"href":"https://example.org/b"}}}"#
        let item = try JSONDecoder().decode(STACItem.self, from: Data(json.utf8))
        let image = try XCTUnwrap(item.image(retrieved: Date()))
        XCTAssertEqual(image.cloud, 12)
        XCTAssertEqual(image.bands, ["B04"])
    }

    func testCacheExpires() async throws {
        let cache = ImageSearchCache(ttl: 5, capacity: 1)
        let now = Date()
        let query = ImageryQuery(bounds: GeoBounds(west: 0, south: 0, east: 1, north: 1),
                                 start: now.addingTimeInterval(-100), end: now, maxCloud: 40, limit: 5)
        await cache.put([], for: query, now: now)
        let hit = await cache.get(query, now: now.addingTimeInterval(4))
        let expired = await cache.get(query, now: now.addingTimeInterval(6))
        XCTAssertNotNil(hit)
        XCTAssertNil(expired)
    }

    @MainActor
    func testLocalSearchAndPersistence() async throws {
        let search = PlaceSearchService(offlineOnly: true)
        let results = try await search.search("Buenos Aires")
        XCTAssertFalse(results.isEmpty)
        let coordinates = try await search.search("-34.6, -58.4")
        XCTAssertEqual(coordinates.first?.kind, .coordinate)
        let name = "orbit.test." + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let persistence = DefaultsPersistence(defaults: defaults)
        let store = OrbitStore(persistence: persistence, search: search)
        let place = try XCTUnwrap(results.first)
        store.toggle(place: place)
        let restored = OrbitStore(persistence: persistence, search: search)
        XCTAssertTrue(restored.contains(place: place))
        restored.toggle(place: place)
        XCTAssertTrue(persistence.load().items.isEmpty)
    }
}

