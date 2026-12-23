import SwiftUI
import UIKit

private final class PreviewCache {
    static let shared = PreviewCache()
    let images = NSCache<NSURL, UIImage>()
    private init() { images.countLimit = 80 }
}

struct OrbitImagePreview: View {
    var image: OrbitImage
    @State private var picture: UIImage?
    @State private var failed = false
    @State private var retry = 0

    var body: some View {
        Group {
            if let picture {
                Image(uiImage: picture).resizable().scaledToFit().frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if failed {
                VStack(spacing: 6) {
                    Image(systemName: "photo.badge.exclamationmark").foregroundStyle(OrbitColor.muted)
                    Button(L10n.text("action.retry")) { retry += 1 }
                        .font(.caption).foregroundStyle(OrbitColor.cyan)
                }.frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if image.preview == nil {
                placeholder
            } else {
                ProgressView().tint(OrbitColor.cyan).frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .background(OrbitColor.background)
        .accessibilityLabel(L10n.text("image.preview"))
        .task(id: (image.preview?.absoluteString ?? "") + "|" + String(retry)) {
            picture = nil
            failed = false
            guard let url = image.preview else { return }
            if let cached = PreviewCache.shared.images.object(forKey: url as NSURL) {
                picture = cached
                return
            }
            do {
                let (data, response) = try await URLSession.shared.data(from: url)
                try Task.checkCancellation()
                guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode),
                      let decoded = UIImage(data: data) else {
                    failed = true
                    return
                }
                PreviewCache.shared.images.setObject(decoded, forKey: url as NSURL)
                picture = decoded
            } catch {
                if !Task.isCancelled { failed = true }
            }
        }
    }

    private var placeholder: some View {
        Image(systemName: "photo.badge.exclamationmark")
            .font(.title2).foregroundStyle(OrbitColor.muted)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .accessibilityLabel(L10n.text("image.previewUnavailable"))
    }
}

struct OrbitImageMetadataCard: View {
    var ranked: RankedOrbitImage
    var selection: Int?
    var select: () -> Void
    var detail: () -> Void

    var body: some View {
        OrbitGlassCard {
            VStack(alignment: .leading, spacing: 10) {
                OrbitImagePreview(image: ranked.image)
                    .frame(height: 145).clipShape(RoundedRectangle(cornerRadius: 13))
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(OrbitDate.display(ranked.image.acquired)).font(.headline)
                        Text(ranked.image.provider).font(.caption.weight(.semibold))
                            .foregroundStyle(OrbitColor.cyan)
                    }
                    Spacer()
                    Button(action: detail) {
                        Image(systemName: "info.circle").font(.title3)
                            .frame(width: 44, height: 44)
                    }.accessibilityLabel(L10n.text("action.details"))
                }
                Text(metadataLine(ranked.image)).font(.caption).foregroundStyle(OrbitColor.muted)
                HStack {
                    Text(L10n.format("image.coverageScore", ranked.coverage * 100))
                        .font(.caption).foregroundStyle(OrbitColor.muted)
                    Spacer()
                    Button(action: select) {
                        Label(selection.map { L10n.text("action.selected") + " " + String($0) } ?? L10n.text("action.compareSelect"),
                              systemImage: selection == nil ? "square.on.square" : "checkmark.circle.fill")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(OrbitColor.cyan)
                            .frame(minHeight: 44)
                    }
                }
                Text(L10n.format("image.rank", ranked.score * 100))
                    .font(.caption).foregroundStyle(OrbitColor.muted)
                Text(L10n.text("image.rankExplanation"))
                    .font(.caption2).foregroundStyle(OrbitColor.muted)
            }.padding(14)
        }
    }
}

func metadataLine(_ image: OrbitImage) -> String {
    let resolution = image.gsd.map { L10n.format("image.meters", $0) } ?? L10n.text("value.unknown")
    let cloud = image.cloud.map { L10n.format("image.percent", $0) } ?? L10n.text("value.unknown")
    return L10n.format("image.summary", resolution, cloud)
}

struct ImageDetailView: View {
    var image: OrbitImage
    @ObservedObject var store: OrbitStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    OrbitImagePreview(image: image)
                        .frame(height: 260).clipShape(RoundedRectangle(cornerRadius: 18))
                    OrbitGlassCard {
                        VStack(alignment: .leading, spacing: 12) {
                            row("image.provider", image.provider)
                            row("image.acquired", OrbitDate.display(image.acquired))
                            row("image.processed", image.processed.map(OrbitDate.display) ?? L10n.text("value.unknown"))
                            row("image.retrieved", OrbitDate.display(image.retrieved))
                            row("image.sensor", image.sensor ?? L10n.text("value.unknown"))
                            row("image.resolution", image.gsd.map { L10n.format("image.meters", $0) } ?? L10n.text("value.unknown"))
                            row("image.cloud", image.cloud.map { L10n.format("image.percent", $0) } ?? L10n.text("value.unknown"))
                            row("image.bounds", String(format: "%.4f, %.4f, %.4f, %.4f",
                                                       image.bounds.west, image.bounds.south,
                                                       image.bounds.east, image.bounds.north))
                            row("image.bands", image.bands.isEmpty ? L10n.text("value.unknown") : image.bands.joined(separator: ", "))
                            row("image.identifier", image.id)
                            row("image.attribution", image.attribution)
                        }.padding(16)
                    }
                    if let source = image.source {
                        Link(L10n.text("action.source"), destination: source)
                    }
                    Button {
                        store.toggle(image: image)
                    } label: {
                        Label(L10n.text(store.contains(image: image) ? "action.remove" : "action.saveImage"),
                              systemImage: "bookmark")
                    }.buttonStyle(.bordered).tint(OrbitColor.blue)
                    Button {
                        store.showOnGlobe(image)
                        dismiss()
                    } label: {
                        Label(L10n.text("action.showGlobe"), systemImage: "globe")
                    }.buttonStyle(.bordered).tint(OrbitColor.cyan)
                    Text(L10n.text("image.previewNote")).font(.footnote).foregroundStyle(OrbitColor.muted)
                }.padding(16)
            }
            .background(OrbitColor.background)
            .navigationTitle(L10n.text("action.details"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.text("action.close")) { dismiss() }
                }
            }
        }.tint(OrbitColor.cyan).preferredColorScheme(.dark)
    }

    private func row(_ key: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(L10n.text(key)).font(.caption.weight(.semibold)).foregroundStyle(OrbitColor.muted)
            Text(value).font(.subheadline).textSelection(.enabled)
        }
        .accessibilityElement(children: .combine)
    }
}

