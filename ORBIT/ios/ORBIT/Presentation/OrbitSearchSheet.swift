import SwiftUI

struct OrbitSearchSheet: View {
    @ObservedObject var store: OrbitStore
    @State private var query = ""
    @State private var results: [OrbitPlace] = []
    @State private var loading = false
    @State private var error: String?
    @State private var retry = 0
    @Environment(\.dismiss) private var dismiss
    @FocusState private var focused: Bool

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                HStack {
                    Image(systemName: "magnifyingglass").foregroundStyle(OrbitColor.cyan)
                    TextField(L10n.text("search.placeholder"), text: $query)
                        .focused($focused).submitLabel(.search)
                        .accessibilityIdentifier("searchField")
                        .autocorrectionDisabled()
                    if !query.isEmpty {
                        Button { query = "" } label: {
                            Image(systemName: "xmark.circle.fill").foregroundStyle(OrbitColor.muted)
                        }.accessibilityLabel(L10n.text("action.clear"))
                    }
                }
                .padding(14).background(OrbitColor.elevated, in: RoundedRectangle(cornerRadius: 15))

                if loading { OrbitLoadingView() }
                if let error {
                    OrbitErrorView(message: error) { retry += 1 }
                }
                List {
                    let displayed = query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                        ? (store.saved.history.isEmpty ? store.search.featured(nil) : store.saved.history)
                        : results
                    if !displayed.isEmpty {
                        Section(query.isEmpty ? L10n.text("search.suggestions") : L10n.text("search.results")) {
                            ForEach(displayed) { place in
                                Button {
                                    store.open(place)
                                    dismiss()
                                } label: {
                                    PlaceRow(place: place)
                                }
                                .buttonStyle(.plain)
                                .accessibilityIdentifier("searchResult." + place.id)
                                .listRowBackground(OrbitColor.surface)
                            }
                        }
                    } else if !loading && error == nil {
                        OrbitEmptyState(icon: "magnifyingglass", title: L10n.text("search.empty"),
                                        message: L10n.text("search.help"))
                            .listRowBackground(Color.clear)
                    }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
            }
            .padding(16)
            .background(OrbitColor.background)
            .navigationTitle(L10n.text("search.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.text("action.close")) { dismiss() }
                }
            }
            .task(id: query + "|" + String(retry)) {
                let current = query.trimmingCharacters(in: .whitespacesAndNewlines)
                error = nil
                results = []
                loading = !current.isEmpty
                guard !current.isEmpty else { return }
                do {
                    try await Task.sleep(nanoseconds: 300_000_000)
                    let found = try await store.search.search(current)
                    try Task.checkCancellation()
                    results = found
                    loading = false
                } catch is CancellationError {
                    return
                } catch {
                    if !Task.isCancelled {
                        self.error = L10n.text("search.failure")
                        loading = false
                    }
                }
            }
        }
        .tint(OrbitColor.cyan)
        .preferredColorScheme(.dark)
    }
}

struct PlaceRow: View {
    var place: OrbitPlace
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.headline).foregroundStyle(OrbitColor.cyan)
                .frame(width: 40, height: 40)
                .background(OrbitColor.elevated, in: RoundedRectangle(cornerRadius: 12))
            VStack(alignment: .leading, spacing: 3) {
                Text(place.title).font(.subheadline.weight(.semibold)).foregroundStyle(OrbitColor.text)
                Text(place.region.isEmpty ? place.coordinate.display : place.region)
                    .font(.caption).foregroundStyle(OrbitColor.muted)
            }
            Spacer(minLength: 0)
        }
        .frame(minHeight: 48)
        .accessibilityElement(children: .combine)
    }

    private var icon: String {
        switch place.kind {
        case .city: return "building.2"
        case .country: return "globe"
        case .landmark: return "mountain.2"
        case .address: return "mappin"
        case .coordinate: return "location"
        }
    }
}

