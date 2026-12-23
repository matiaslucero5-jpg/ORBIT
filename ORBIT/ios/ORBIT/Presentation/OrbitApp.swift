import SwiftUI

@main
@MainActor
struct OrbitApp: App {
    @StateObject private var store: OrbitStore

    init() {
        let testing = ProcessInfo.processInfo.arguments.contains("-orbit-ui-tests")
        let suite = testing ? UserDefaults(suiteName: "orbit.ui-tests") : nil
        if testing && ProcessInfo.processInfo.arguments.contains("-orbit-reset") {
            suite?.removePersistentDomain(forName: "orbit.ui-tests")
        }
        let persistence = DefaultsPersistence(defaults: suite ?? .standard)
        _store = StateObject(wrappedValue: OrbitStore(
            persistence: persistence, search: PlaceSearchService(offlineOnly: testing)))
    }

    var body: some Scene {
        WindowGroup {
            OrbitRoot(store: store)
                .preferredColorScheme(.dark)
                .environment(\.locale, Locale(identifier: store.language.rawValue))
                .id(store.language)
        }
    }
}

struct OrbitRoot: View {
    @ObservedObject var store: OrbitStore
    @StateObject private var timeline = TimelineModel()

    var body: some View {
        ZStack {
            OrbitBackdrop()
            VStack(spacing: 12) {
                Group {
                    switch store.destination {
                    case .globe: GlobeScreen(store: store)
                    case .discover: DiscoverScreen(store: store)
                    case .timeline: TimelineScreen(store: store, model: timeline)
                    case .saved: SavedScreen(store: store)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                OrbitBottomNavigation(destination: $store.destination)
            }
            .padding(.horizontal, 16)
            .padding(.top, 6)
            .padding(.bottom, 4)
        }
        .foregroundStyle(OrbitColor.text)
        .sheet(isPresented: $store.showSearch) {
            OrbitSearchSheet(store: store)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
        .alert(L10n.text("notice.title"), isPresented: Binding(
            get: { store.notice != nil },
            set: { if !$0 { store.notice = nil } }
        )) {
            Button(L10n.text("action.ok"), role: .cancel) { store.notice = nil }
        } message: {
            Text(store.notice ?? "")
        }
    }
}

