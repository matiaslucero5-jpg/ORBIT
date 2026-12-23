import Foundation

enum ImagerySource: String, CaseIterable {
    case copernicus = "Copernicus"
    case planet = "Planet"
}

struct BackendImageryProvider: ImageryProvider {
    let baseURL: URL
    var session: URLSession = .shared

    static var configuredURL: URL? {
        guard let value = Bundle.main.object(forInfoDictionaryKey: "ORBITBackendURL") as? String,
              let url = URL(string: value), url.scheme == "https", url.host != nil else { return nil }
        return url
    }

    private func endpoint(_ components: [String]) -> URL {
        components.reduce(baseURL) { $0.appendingPathComponent($1) }
    }

    private struct Response: Decodable {
        struct Ranked: Decodable { var image: OrbitImage }
        var selected: Ranked?
        var alternatives: [Ranked]
    }

    func search(_ query: ImageryQuery) async throws -> [OrbitImage] {
        guard query.isValid else { throw OrbitServiceError.invalidQuery }
        let b = query.bounds
        var url = URLComponents(url: endpoint(["api", "v1", "imagery", "search"]), resolvingAgainstBaseURL: false)
        url?.queryItems = [
            URLQueryItem(name: "bbox", value: "\(b.west),\(b.south),\(b.east),\(b.north)"),
            URLQueryItem(name: "start", value: OrbitDate.iso(query.start)),
            URLQueryItem(name: "end", value: OrbitDate.iso(query.end)),
            URLQueryItem(name: "cloud", value: String(query.maxCloud)),
            URLQueryItem(name: "limit", value: String(query.limit)),
            URLQueryItem(name: "provider", value: ImagerySource.planet.rawValue)
        ]
        guard let url = url?.url else { throw OrbitServiceError.invalidQuery }
        let (data, response) = try await session.data(from: url)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw OrbitServiceError.unavailable
        }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let value = try decoder.singleValueContainer().decode(String.self)
            guard let date = OrbitDate.parse(value) else { throw OrbitServiceError.response }
            return date
        }
        let result = try decoder.decode(Response.self, from: data)
        return ([result.selected].compactMap { $0 } + result.alternatives).compactMap { ranked in
            var image = ranked.image
            if image.preview != nil {
                image.preview = endpoint(["api", "v1", "imagery", image.id, "preview"])
            }
            return image.isValid ? image : nil
        }
    }
}
