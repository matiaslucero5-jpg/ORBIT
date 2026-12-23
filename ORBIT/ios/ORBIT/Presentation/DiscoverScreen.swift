import SwiftUI

struct DiscoverScreen: View {
    @ObservedObject var store: OrbitStore
    @State private var kind: PlaceKind?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                OrbitSectionHeader(eyebrow: L10n.text("discover.eyebrow"), title: L10n.text("nav.discover"))
                OrbitSearchBar { store.openSearch() }
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        chip(L10n.text("filter.all"), selected: kind == nil) { kind = nil }
                        ForEach([PlaceKind.city, .country, .landmark], id: \.self) { value in
                            chip(value.title, selected: kind == value) { kind = value }
                        }
                    }
                }
                Text(L10n.text(kind == nil ? "discover.featured" : "discover.category"))
                    .font(.title3.weight(.bold))
                ForEach(store.search.featured(kind)) { place in
                    Button { store.open(place) } label: {
                        OrbitGlassCard { PlaceRow(place: place).padding(12) }
                    }.buttonStyle(.plain)
                }
                if !store.saved.history.isEmpty {
                    Text(L10n.text("search.recent")).font(.title3.weight(.bold))
                    ForEach(store.saved.history.prefix(5)) { place in
                        Button { store.open(place) } label: {
                            OrbitGlassCard { PlaceRow(place: place).padding(12) }
                        }.buttonStyle(.plain)
                    }
                }
            }
            .padding(.vertical, 8)
        }
        .accessibilityIdentifier("discoverScreen")
    }

    private func chip(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(.caption.weight(.semibold))
                .padding(.horizontal, 14).frame(minHeight: 40)
                .foregroundStyle(selected ? OrbitColor.cyan : OrbitColor.muted)
                .background(selected ? OrbitColor.cyan.opacity(0.12) : OrbitColor.surface, in: Capsule())
        }
    }
}

