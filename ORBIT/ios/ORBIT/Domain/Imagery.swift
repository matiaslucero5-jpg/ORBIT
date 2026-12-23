import Foundation

struct OrbitImage: Codable, Hashable, Identifiable {
    var id: String
    var provider: String
    var acquired: Date
    var processed: Date?
    var retrieved: Date
    var sensor: String?
    var gsd: Double?
    var cloud: Double?
    var bounds: GeoBounds
    var bands: [String]
    var preview: URL?
    var attribution: String
    var source: URL?

    var isValid: Bool {
        !id.isEmpty && bounds.isValid && acquired <= retrieved &&
        (gsd == nil || (gsd?.isFinite == true && gsd! > 0)) &&
        (cloud == nil || (cloud?.isFinite == true && (0...100).contains(cloud!))) &&
        (preview == nil || preview?.scheme == "https")
    }
}

struct ImageryQuery: Hashable {
    var bounds: GeoBounds
    var start: Date
    var end: Date
    var maxCloud: Double
    var limit: Int

    var isValid: Bool {
        bounds.isValid && start < end && (0...100).contains(maxCloud) && (1...100).contains(limit)
    }
}

struct RankedOrbitImage: Identifiable {
    var image: OrbitImage
    var score: Double
    var coverage: Double
    var id: String { image.id }
}

struct RankingWeights {
    var recency = 0.30
    var cloud = 0.25
    var resolution = 0.20
    var coverage = 0.15
    var availability = 0.05
    var reliability = 0.05
}

enum ImageryRanker {
    static func rank(_ images: [OrbitImage], area: GeoBounds, now: Date = Date(),
                     weights: RankingWeights = RankingWeights()) -> [RankedOrbitImage] {
        let total = weights.recency + weights.cloud + weights.resolution + weights.coverage +
            weights.availability + weights.reliability
        guard total > 0, [weights.recency, weights.cloud, weights.resolution, weights.coverage,
                          weights.availability, weights.reliability].allSatisfy({ $0 >= 0 }) else { return [] }
        return images.compactMap { image -> RankedOrbitImage? in
            let age = now.timeIntervalSince(image.acquired) / 86400
            let coverage = area.overlap(with: image.bounds)
            guard image.isValid, image.preview != nil, age >= 0, coverage > 0 else { return nil }
            let cloud = image.cloud.map { 1 - $0 / 100 } ?? 0
            let resolution = image.gsd.map { 10 / (10 + $0) } ?? 0
            let reliability = image.provider == "Copernicus" ? 1.0 : 0.5
            let score = (weights.recency / (1 + age / 30) + weights.cloud * cloud +
                         weights.resolution * resolution + weights.coverage * coverage +
                         weights.availability + weights.reliability * reliability) / total
            return RankedOrbitImage(image: image, score: score, coverage: coverage)
        }.sorted { a, b in
            a.score == b.score ? a.image.acquired > b.image.acquired : a.score > b.score
        }
    }
}

enum OrbitDate {
    static func parse(_ value: String?) -> Date? {
        guard let value else { return nil }
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = formatter.date(from: value) { return date }
        formatter.formatOptions = [.withInternetDateTime]
        return formatter.date(from: value)
    }

    static func iso(_ date: Date) -> String {
        ISO8601DateFormatter().string(from: date)
    }

    static func display(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: L10n.language.rawValue)
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        return formatter.string(from: date) + " UTC"
    }
}

