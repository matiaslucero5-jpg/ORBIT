import SwiftUI

@MainActor
final class TimelineModel: ObservableObject {
    enum State {
        case idle, loading, results([RankedOrbitImage]), empty, failed(String)
    }

    @Published var state: State = .idle
    @Published var first: OrbitImage?
    @Published var second: OrbitImage?
    @Published var days = 180
    @Published var customStart = Calendar.current.date(byAdding: .day, value: -180, to: Date()) ?? Date()
    @Published var customEnd = Date()
    @Published var cloud = 40.0
    @Published var source: ImagerySource = .copernicus
    @Published var comparing = false
    private let provider: ImageryProvider

    init(provider: ImageryProvider = CopernicusImageryProvider()) { self.provider = provider }

    func load(area: GeoBounds) async {
        state = .loading
        first = nil
        second = nil
        comparing = false
        let now = Date()
        let calendar = Calendar.current
        let end = days == 0
            ? min(now, calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: customEnd)) ?? now)
            : now
        let start = days == 0 ? calendar.startOfDay(for: customStart) : end.addingTimeInterval(-Double(days) * 86400)
        guard start < end else {
            state = .failed(L10n.text("error.query"))
            return
        }
        let query = ImageryQuery(bounds: area, start: start, end: end, maxCloud: cloud, limit: 40)
        do {
            let active: ImageryProvider
            if source == .planet {
                guard let url = BackendImageryProvider.configuredURL else {
                    state = .failed(L10n.text("error.planet"))
                    return
                }
                active = BackendImageryProvider(baseURL: url)
            } else {
                active = provider
            }
            let images = try await active.search(query)
            try Task.checkCancellation()
            let ranked = ImageryRanker.rank(images, area: area)
            state = ranked.isEmpty ? .empty : .results(ranked)
        } catch is CancellationError {
            return
        } catch {
            if !Task.isCancelled {
                let message = (error as? OrbitServiceError)?.errorDescription ?? L10n.text("error.unavailable")
                state = .failed(message)
            }
        }
    }

    func select(_ image: OrbitImage) {
        if first?.id == image.id { first = nil; comparing = false; return }
        if second?.id == image.id { second = nil; comparing = false; return }
        if first == nil { first = image }
        else if second == nil { second = image }
        else { second = image }
    }
}

