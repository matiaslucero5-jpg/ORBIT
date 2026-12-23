import SwiftUI

private struct TimelineRequest: Equatable {
    var bounds: GeoBounds
    var days: Int
    var cloud: Double
    var refresh: Int
    var source: ImagerySource
    var customStart: Date
    var customEnd: Date
}

struct TimelineScreen: View {
    @ObservedObject var store: OrbitStore
    @ObservedObject var model: TimelineModel
    @State private var detail: OrbitImage?
    @State private var refresh = 0
    @State private var slider = false

    private var request: TimelineRequest {
        TimelineRequest(bounds: .around(store.selected.coordinate), days: model.days,
                        cloud: model.cloud, refresh: refresh, source: model.source,
                        customStart: model.customStart, customEnd: model.customEnd)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                OrbitSectionHeader(eyebrow: L10n.text("timeline.eyebrow"), title: L10n.text("nav.timeline"))
                OrbitGlassCard {
                    VStack(alignment: .leading, spacing: 10) {
                        Text(L10n.text("timeline.area")).font(.caption.weight(.semibold)).foregroundStyle(OrbitColor.cyan)
                            .accessibilityIdentifier("timelineAreaLabel")
                        HStack {
                            VStack(alignment: .leading) {
                                Text(store.selected.title).font(.headline)
                                Text(store.selected.coordinate.display).font(.caption.monospacedDigit())
                                    .foregroundStyle(OrbitColor.muted)
                            }
                            Spacer()
                            Button(L10n.text("action.change")) { store.openSearch(for: .timeline) }
                                .buttonStyle(.bordered).tint(OrbitColor.blue)
                        }
                        HStack {
                            Picker(L10n.text("timeline.period"), selection: $model.days) {
                                ForEach([30, 180, 365], id: \.self) { days in
                                    Text(L10n.format("timeline.days", days)).tag(days)
                                }
                                Text(L10n.text("timeline.custom")).tag(0)
                            }
                            Spacer()
                            Picker(L10n.text("image.cloud"), selection: $model.cloud) {
                                ForEach([10.0, 40.0, 100.0], id: \.self) { cloud in
                                    Text(L10n.format("image.percent", cloud)).tag(cloud)
                                }
                            }
                        }.font(.caption)
                        if model.days == 0 {
                            DatePicker(L10n.text("timeline.start"), selection: $model.customStart,
                                       in: ...min(model.customEnd, Date()), displayedComponents: .date)
                            DatePicker(L10n.text("timeline.end"), selection: $model.customEnd,
                                       in: model.customStart...Date(), displayedComponents: .date)
                        }
                        Picker(L10n.text("image.provider"), selection: $model.source) {
                            ForEach(ImagerySource.allCases, id: \.self) { source in
                                Text(source.rawValue).tag(source)
                            }
                        }.pickerStyle(.segmented)
                    }.padding(16)
                }
                HStack {
                    Text(L10n.text("timeline.acquisitions")).font(.title3.weight(.bold))
                    Spacer()
                    Button { refresh += 1 } label: {
                        Image(systemName: "arrow.clockwise").frame(width: 44, height: 44)
                    }.accessibilityLabel(L10n.text("action.retry"))
                }
                switch model.state {
                case .idle:
                    OrbitEmptyState(icon: "clock", title: L10n.text("timeline.ready"), message: L10n.text("timeline.help"))
                case .loading:
                    OrbitLoadingView()
                case .empty:
                    OrbitEmptyState(icon: "photo", title: L10n.text("image.empty"), message: L10n.text("timeline.noResults"))
                case .failed(let message):
                    OrbitErrorView(message: message) { refresh += 1 }
                case .results(let ranked):
                    if let first = model.first, let second = model.second {
                        Button {
                            model.comparing.toggle()
                        } label: {
                            Label(L10n.text(model.comparing ? "action.backToList" : "action.compare"),
                                  systemImage: "rectangle.split.2x1")
                        }.buttonStyle(.borderedProminent).tint(OrbitColor.blue)
                        if model.comparing {
                            ComparisonView(first: first, second: second, slider: $slider)
                        }
                    } else {
                        Text(L10n.text("timeline.selectHelp")).font(.footnote).foregroundStyle(OrbitColor.muted)
                    }
                    if !model.comparing {
                        ForEach(ranked) { item in
                            let selected = model.first?.id == item.id ? 1 : (model.second?.id == item.id ? 2 : nil)
                            OrbitImageMetadataCard(ranked: item, selection: selected,
                                                   select: { model.select(item.image) },
                                                   detail: { detail = item.image })
                        }
                    }
                }
                Text(L10n.text("image.attributionCopernicus"))
                    .font(.caption2).foregroundStyle(OrbitColor.muted)
            }.padding(.vertical, 8)
        }
        .accessibilityIdentifier("timelineScreen")
        .task(id: request) {
            if !ProcessInfo.processInfo.arguments.contains("-orbit-ui-tests") {
                await model.load(area: request.bounds)
            }
        }
        .sheet(item: $detail) { image in ImageDetailView(image: image, store: store) }
    }
}

struct ComparisonView: View {
    var first: OrbitImage
    var second: OrbitImage
    @Binding var slider: Bool
    @State private var fraction = 0.5

    private var mismatch: Bool {
        first.bounds != second.bounds || first.gsd != second.gsd || first.provider != second.provider
    }

    var body: some View {
        OrbitGlassCard {
            VStack(alignment: .leading, spacing: 12) {
                Picker(L10n.text("compare.mode"), selection: $slider) {
                    Text(L10n.text("compare.side")).tag(false)
                    Text(L10n.text("compare.slider")).tag(true)
                }.pickerStyle(.segmented)
                if slider {
                    GeometryReader { geometry in
                        ZStack(alignment: .leading) {
                            OrbitImagePreview(image: second)
                            OrbitImagePreview(image: first)
                                .frame(width: geometry.size.width, height: geometry.size.height)
                                .frame(width: geometry.size.width * fraction, alignment: .leading)
                                .clipped()
                            Rectangle().fill(OrbitColor.cyan).frame(width: 2)
                                .offset(x: max(0, geometry.size.width * fraction - 1))
                        }
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                    }.frame(height: 230)
                    Slider(value: $fraction, in: 0...1)
                        .tint(OrbitColor.cyan).accessibilityLabel(L10n.text("compare.slider"))
                } else {
                    HStack(alignment: .top, spacing: 8) {
                        OrbitImagePreview(image: first).frame(height: 130)
                        OrbitImagePreview(image: second).frame(height: 130)
                    }.clipShape(RoundedRectangle(cornerRadius: 12))
                }
                HStack(alignment: .top, spacing: 12) {
                    caption(first)
                    caption(second)
                }
                Text(L10n.text("compare.registrationWarning"))
                    .font(.footnote).foregroundStyle(OrbitColor.muted)
                if mismatch {
                    Label(L10n.text("compare.mismatch"), systemImage: "exclamationmark.triangle")
                        .font(.footnote).foregroundStyle(OrbitColor.error)
                }
            }.padding(14)
        }
    }

    private func caption(_ image: OrbitImage) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(OrbitDate.display(image.acquired)).font(.caption.weight(.bold))
            Text(image.provider).font(.caption).foregroundStyle(OrbitColor.cyan)
            Text(metadataLine(image)).font(.caption2).foregroundStyle(OrbitColor.muted)
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
}

