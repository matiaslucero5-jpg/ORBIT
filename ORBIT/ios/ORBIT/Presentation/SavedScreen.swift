import SwiftUI

struct SavedScreen: View {
    @ObservedObject var store: OrbitStore
    @State private var editingID: String?
    @State private var collection = ""
    @State private var detail: OrbitImage?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                OrbitSectionHeader(eyebrow: L10n.text("saved.eyebrow"), title: L10n.text("nav.saved"))
                if store.saved.items.isEmpty {
                    OrbitGlassCard {
                        OrbitEmptyState(icon: "bookmark", title: L10n.text("saved.empty"),
                                        message: L10n.text("saved.help"))
                    }
                } else {
                    let groups = Array(Set(store.saved.items.map(\.collection))).sorted()
                    ForEach(groups, id: \.self) { group in
                        Text(group.isEmpty ? L10n.text("saved.items") : group)
                            .font(.headline)
                        ForEach(store.saved.items.filter { $0.collection == group }) { item in
                            OrbitGlassCard {
                                HStack {
                                    Button {
                                        if let place = item.place { store.open(place) }
                                        else if let image = item.image { detail = image }
                                    } label: {
                                        if let place = item.place {
                                            PlaceRow(place: place)
                                        } else if let image = item.image {
                                            Label(image.id, systemImage: "photo")
                                                .font(.caption).lineLimit(2)
                                        }
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityIdentifier("savedItem." + item.id)
                                    Spacer(minLength: 0)
                                    Menu {
                                        Button(L10n.text("action.organize")) {
                                            collection = item.collection
                                            editingID = item.id
                                        }
                                        Button(L10n.text("action.remove"), role: .destructive) {
                                            store.remove(item.id)
                                        }
                                    } label: {
                                        Image(systemName: "ellipsis.circle").font(.title3)
                                            .frame(width: 44, height: 44)
                                    }
                                    .accessibilityLabel(L10n.text("action.more"))
                                }.padding(12)
                            }
                        }
                    }
                }
                if !store.saved.history.isEmpty {
                    HStack {
                        Text(L10n.text("search.recent")).font(.headline)
                        Spacer()
                        Button(L10n.text("action.clear")) { store.clearHistory() }
                            .font(.caption).foregroundStyle(OrbitColor.cyan)
                    }
                    ForEach(store.saved.history) { place in
                        Button { store.open(place) } label: {
                            OrbitGlassCard { PlaceRow(place: place).padding(12) }
                        }.buttonStyle(.plain)
                    }
                }
                Text(L10n.text("settings.language")).font(.headline)
                Picker(L10n.text("settings.language"), selection: Binding(
                    get: { store.language }, set: { store.setLanguage($0) }
                )) {
                    ForEach(OrbitLanguage.allCases, id: \.self) { language in
                        Text(language.name).tag(language)
                    }
                }
                .pickerStyle(.segmented)
            }
            .padding(.vertical, 8)
        }
        .accessibilityIdentifier("savedScreen")
        .alert(L10n.text("action.organize"), isPresented: Binding(
            get: { editingID != nil }, set: { if !$0 { editingID = nil } }
        )) {
            TextField(L10n.text("saved.collection"), text: $collection)
            Button(L10n.text("action.save")) {
                if let editingID { store.organize(editingID, collection: collection) }
                editingID = nil
            }
            Button(L10n.text("action.cancel"), role: .cancel) { editingID = nil }
        }
        .sheet(item: $detail) { image in ImageDetailView(image: image, store: store) }
    }
}

