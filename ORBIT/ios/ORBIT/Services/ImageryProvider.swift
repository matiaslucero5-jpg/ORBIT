import Foundation

protocol ImageryProvider {
    func search(_ query: ImageryQuery) async throws -> [OrbitImage]
}

enum OrbitServiceError: LocalizedError {
    case invalidQuery
    case unavailable
    case response

    var errorDescription: String? {
        switch self {
        case .invalidQuery: return L10n.text("error.query")
        case .unavailable: return L10n.text("error.unavailable")
        case .response: return L10n.text("error.response")
        }
    }
}

actor ImageSearchCache {
    private var entries: [ImageryQuery: (Date, [OrbitImage])] = [:]
    private let ttl: TimeInterval
    private let capacity: Int
    init(ttl: TimeInterval = 300, capacity: Int = 32) {
        self.ttl = ttl
        self.capacity = max(1, capacity)
    }

    func get(_ query: ImageryQuery, now: Date = Date()) -> [OrbitImage]? {
        guard let (date, images) = entries[query], now.timeIntervalSince(date) < ttl else {
            entries.removeValue(forKey: query)
            return nil
        }
        return images
    }

    func put(_ images: [OrbitImage], for query: ImageryQuery, now: Date = Date()) {
        if entries.count >= capacity, entries[query] == nil,
           let oldest = entries.min(by: { $0.value.0 < $1.value.0 })?.key {
            entries.removeValue(forKey: oldest)
        }
        entries[query] = (now, images)
    }
}

struct CopernicusImageryProvider: ImageryProvider {
    var session: URLSession = .shared
    var cache = ImageSearchCache()

    func search(_ query: ImageryQuery) async throws -> [OrbitImage] {
        guard query.isValid else { throw OrbitServiceError.invalidQuery }
        if let cached = await cache.get(query) { return cached }
        var images: [OrbitImage] = []
        for box in query.bounds.parts {
            try Task.checkCancellation()
            var url = URLComponents(string: "https://stac.dataspace.copernicus.eu/v1/search")!
            url.queryItems = [
                URLQueryItem(name: "collections", value: "sentinel-2-l2a"),
                URLQueryItem(name: "bbox", value: "\(box.west),\(box.south),\(box.east),\(box.north)"),
                URLQueryItem(name: "datetime", value: OrbitDate.iso(query.start) + "/" + OrbitDate.iso(query.end)),
                URLQueryItem(name: "filter", value: "eo:cloud_cover <= \(query.maxCloud)"),
                URLQueryItem(name: "sortby", value: "-properties.datetime"),
                URLQueryItem(name: "limit", value: String(query.limit))
            ]
            guard let endpoint = url.url else { throw OrbitServiceError.invalidQuery }
            let (data, response) = try await session.data(from: endpoint)
            guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
                throw OrbitServiceError.unavailable
            }
            let result = try JSONDecoder().decode(STACCollection.self, from: data)
            let retrieved = Date()
            images += result.features.compactMap { $0.image(retrieved: retrieved) }
        }
        var seen = Set<String>()
        let unique = images.filter { seen.insert($0.id).inserted }
            .sorted { $0.acquired > $1.acquired }
        let limited = Array(unique.prefix(query.limit))
        await cache.put(limited, for: query)
        return limited
    }
}

struct STACCollection: Decodable {
    var features: [STACItem]
}

struct STACItem: Decodable {
    struct Properties: Decodable {
        var datetime: String?
        var processing: String?
        var platform: String?
        var gsd: Double?
        var cloud: Double?
        enum CodingKeys: String, CodingKey {
            case datetime, platform, gsd
            case processing = "processing:datetime"
            case cloud = "eo:cloud_cover"
        }
    }
    struct Asset: Decodable { var href: String? }
    var id: String
    var bbox: [Double]
    var properties: Properties
    var assets: [String: Asset]

    func image(retrieved: Date) -> OrbitImage? {
        guard let acquired = OrbitDate.parse(properties.datetime), bbox.count == 4 || bbox.count == 6 else { return nil }
        let eastIndex = bbox.count == 6 ? 3 : 2
        let bounds = GeoBounds(west: bbox[0], south: bbox[1], east: bbox[eastIndex], north: bbox[eastIndex + 1])
        let preview = assets["thumbnail"]?.href.flatMap(URL.init(string:))
        let source = URL(string: "https://stac.dataspace.copernicus.eu/v1/collections/sentinel-2-l2a/items/" + id)
        let image = OrbitImage(id: id, provider: "Copernicus", acquired: acquired,
                               processed: OrbitDate.parse(properties.processing), retrieved: retrieved,
                               sensor: properties.platform, gsd: properties.gsd, cloud: properties.cloud,
                               bounds: bounds, bands: ["B04", "B03", "B02"].filter { assets[$0 + "_10m"] != nil },
                               preview: preview, attribution: "Contains modified Copernicus Sentinel data", source: source)
        return image.isValid ? image : nil
    }
}

