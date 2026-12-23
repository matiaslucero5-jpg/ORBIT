import Foundation
import CoreLocation

struct Coordinate: Codable, Hashable {
    var latitude: Double
    var longitude: Double

    var location: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }

    var isValid: Bool {
        latitude.isFinite && longitude.isFinite &&
        (-90...90).contains(latitude) && (-180...180).contains(longitude)
    }

    var display: String {
        String(format: "%.4f°, %.4f°", latitude, longitude)
    }

    static func parse(_ text: String) -> Coordinate? {
        let parts = text.split(separator: ",", omittingEmptySubsequences: false)
        guard parts.count == 2,
              let lat = Double(String(parts[0]).trimmingCharacters(in: .whitespacesAndNewlines)),
              let lon = Double(String(parts[1]).trimmingCharacters(in: .whitespacesAndNewlines)) else { return nil }
        let coordinate = Coordinate(latitude: lat, longitude: lon)
        return coordinate.isValid ? coordinate : nil
    }
}

struct GeoBounds: Codable, Hashable {
    var west: Double
    var south: Double
    var east: Double
    var north: Double

    var isValid: Bool {
        [west, south, east, north].allSatisfy(\.isFinite) &&
        (-180...180).contains(west) && (-180...180).contains(east) &&
        (-90...90).contains(south) && (-90...90).contains(north) &&
        south < north && west != east && !(west == 180 && east == -180)
    }

    var parts: [GeoBounds] {
        guard isValid else { return [] }
        if west < east { return [self] }
        var result: [GeoBounds] = []
        if west < 180 { result.append(GeoBounds(west: west, south: south, east: 180, north: north)) }
        if east > -180 { result.append(GeoBounds(west: -180, south: south, east: east, north: north)) }
        return result
    }

    private var area: Double {
        parts.reduce(0) { sum, part in
            sum + (part.east - part.west) * .pi / 180 *
            (sin(part.north * .pi / 180) - sin(part.south * .pi / 180))
        }
    }

    func overlap(with other: GeoBounds) -> Double {
        guard area > 0 else { return 0 }
        var overlap = 0.0
        for a in parts {
            for b in other.parts {
                let intersection = GeoBounds(west: max(a.west, b.west), south: max(a.south, b.south),
                                             east: min(a.east, b.east), north: min(a.north, b.north))
                if intersection.west < intersection.east && intersection.south < intersection.north {
                    overlap += intersection.area
                }
            }
        }
        return min(1, overlap / area)
    }

    static func around(_ coordinate: Coordinate, radius: Double = 0.12) -> GeoBounds {
        func wrap(_ value: Double) -> Double {
            let n = (value + 180).truncatingRemainder(dividingBy: 360)
            return (n < 0 ? n + 360 : n) - 180
        }
        return GeoBounds(west: wrap(coordinate.longitude - radius),
                         south: max(-90, coordinate.latitude - radius),
                         east: wrap(coordinate.longitude + radius),
                         north: min(90, coordinate.latitude + radius))
    }
}

enum PlaceKind: String, Codable, CaseIterable {
    case city, country, landmark, address, coordinate
    var title: String { L10n.text("kind." + rawValue) }
}

struct OrbitPlace: Codable, Hashable, Identifiable {
    var id: String
    var name: String
    var nameEs: String?
    var region: String
    var kind: PlaceKind
    var latitude: Double
    var longitude: Double
    var coordinate: Coordinate { Coordinate(latitude: latitude, longitude: longitude) }
    var title: String { L10n.language == .spanish ? (nameEs ?? name) : name }

    static func point(_ coordinate: Coordinate) -> OrbitPlace {
        OrbitPlace(id: "point-\(coordinate.display)", name: coordinate.display, nameEs: nil,
                   region: "", kind: .coordinate, latitude: coordinate.latitude, longitude: coordinate.longitude)
    }
}

