import CoreLocation
import Combine
import Foundation

@MainActor
final class LocationService: NSObject, ObservableObject, CLLocationManagerDelegate {
    enum State { case idle, requesting, denied, unavailable, located(Coordinate) }
    @Published private(set) var state: State = .idle
    private let manager = CLLocationManager()
    private var pending = false

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyKilometer
    }

    func locate() {
        pending = true
        switch manager.authorizationStatus {
        case .notDetermined:
            state = .requesting
            manager.requestWhenInUseAuthorization()
        case .authorizedWhenInUse, .authorizedAlways:
            state = .requesting
            manager.requestLocation()
        case .denied, .restricted:
            pending = false
            state = .denied
        @unknown default:
            pending = false
            state = .unavailable
        }
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        guard pending else { return }
        switch manager.authorizationStatus {
        case .authorizedAlways, .authorizedWhenInUse:
            manager.requestLocation()
        case .denied, .restricted:
            pending = false
            state = .denied
        default: break
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        pending = false
        guard let location = locations.last else { state = .unavailable; return }
        let c = Coordinate(latitude: location.coordinate.latitude, longitude: location.coordinate.longitude)
        state = c.isValid ? .located(c) : .unavailable
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        pending = false
        state = .unavailable
    }

    func reset() { state = .idle }
}

