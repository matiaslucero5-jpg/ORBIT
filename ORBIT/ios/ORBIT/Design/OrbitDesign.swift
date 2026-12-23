import SwiftUI

enum OrbitColor {
    static let background = Color(red: 7/255, green: 10/255, blue: 18/255)
    static let surface = Color(red: 16/255, green: 23/255, blue: 37/255)
    static let elevated = Color(red: 23/255, green: 34/255, blue: 53/255)
    static let blue = Color(red: 102/255, green: 140/255, blue: 1)
    static let cyan = Color(red: 72/255, green: 216/255, blue: 232/255)
    static let text = Color(red: 244/255, green: 247/255, blue: 1)
    static let muted = Color(red: 146/255, green: 159/255, blue: 181/255)
    static let error = Color(red: 1, green: 102/255, blue: 122/255)
    static let success = Color(red: 85/255, green: 214/255, blue: 160/255)
    static let border = Color.white.opacity(0.11)
}

struct OrbitMark: View {
    var body: some View {
        ZStack {
            Circle().stroke(OrbitColor.blue, lineWidth: 1.6).padding(5)
            Ellipse().stroke(OrbitColor.cyan, lineWidth: 1.4)
                .rotationEffect(.degrees(-35)).scaleEffect(x: 1.12, y: 0.45)
            Circle().fill(OrbitColor.cyan).frame(width: 5, height: 5).offset(x: 11, y: -9)
        }
        .frame(width: 36, height: 36)
        .accessibilityHidden(true)
    }
}

struct OrbitGlassCard<Content: View>: View {
    var content: Content
    init(@ViewBuilder content: () -> Content) { self.content = content() }
    var body: some View {
        content
            .background {
                RoundedRectangle(cornerRadius: 20)
                    .fill(OrbitColor.surface.opacity(0.94))
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 20))
            }
            .overlay(RoundedRectangle(cornerRadius: 20).stroke(OrbitColor.border, lineWidth: 1))
    }
}

struct OrbitFloatingButton: View {
    var icon: String
    var label: String
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(OrbitColor.text)
                .frame(width: 46, height: 46)
                .background(OrbitColor.elevated.opacity(0.95), in: RoundedRectangle(cornerRadius: 15))
                .overlay(RoundedRectangle(cornerRadius: 15).stroke(OrbitColor.border, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

struct OrbitSearchBar: View {
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: "magnifyingglass").foregroundStyle(OrbitColor.cyan)
                Text(L10n.text("search.placeholder")).foregroundStyle(OrbitColor.muted)
                Spacer()
                Image(systemName: "arrow.up.right").font(.caption.weight(.semibold))
                    .foregroundStyle(OrbitColor.muted)
            }
            .font(.subheadline.weight(.medium))
            .padding(.horizontal, 16)
            .frame(minHeight: 48)
            .background(OrbitColor.surface, in: RoundedRectangle(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(OrbitColor.border, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("openSearch")
    }
}

struct OrbitBottomNavigation: View {
    @Binding var destination: Destination
    var body: some View {
        HStack(spacing: 4) {
            ForEach(Destination.allCases) { item in
                Button {
                    destination = item
                } label: {
                    VStack(spacing: 5) {
                        Image(systemName: item.icon)
                            .font(.system(size: 19, weight: .semibold))
                        Text(item.title).font(.caption2.weight(.semibold))
                    }
                    .foregroundStyle(destination == item ? OrbitColor.cyan : OrbitColor.muted)
                    .frame(maxWidth: .infinity, minHeight: 55)
                    .background {
                        if destination == item {
                            RoundedRectangle(cornerRadius: 15).fill(OrbitColor.cyan.opacity(0.10))
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(destination == item ? .isSelected : [])
                .accessibilityIdentifier("nav." + item.rawValue)
            }
        }
        .padding(6)
        .background(OrbitColor.surface, in: RoundedRectangle(cornerRadius: 22))
        .overlay(RoundedRectangle(cornerRadius: 22).stroke(OrbitColor.border, lineWidth: 1))
    }
}

struct OrbitSectionHeader: View {
    var eyebrow: String
    var title: String
    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(eyebrow.uppercased()).font(.caption2.weight(.bold)).tracking(2)
                .foregroundStyle(OrbitColor.cyan)
            Text(title).font(.largeTitle.weight(.bold)).foregroundStyle(OrbitColor.text)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

struct OrbitLoadingView: View {
    var body: some View {
        HStack(spacing: 12) {
            ProgressView().tint(OrbitColor.cyan)
            Text(L10n.text("state.loading")).foregroundStyle(OrbitColor.muted)
        }
        .frame(maxWidth: .infinity)
        .padding(24)
    }
}

struct OrbitEmptyState: View {
    var icon: String
    var title: String
    var message: String
    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: icon).font(.title2).foregroundStyle(OrbitColor.cyan)
            Text(title).font(.headline).foregroundStyle(OrbitColor.text)
            Text(message).font(.subheadline).foregroundStyle(OrbitColor.muted)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(22)
    }
}

struct OrbitErrorView: View {
    var message: String
    var retry: () -> Void
    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "exclamationmark.triangle").foregroundStyle(OrbitColor.error)
            Text(message).font(.subheadline).multilineTextAlignment(.center)
            Button(L10n.text("action.retry"), action: retry)
                .buttonStyle(.bordered).tint(OrbitColor.blue)
        }
        .frame(maxWidth: .infinity).padding(18)
    }
}

struct OrbitBackdrop: View {
    var body: some View {
        ZStack {
            OrbitColor.background
            RadialGradient(colors: [OrbitColor.blue.opacity(0.15), .clear],
                           center: .center, startRadius: 20, endRadius: 360)
            Canvas { context, size in
                for i in 0..<110 {
                    let x = CGFloat((i * 137 + 43) % 997) / 997 * size.width
                    let y = CGFloat((i * 263 + 71) % 991) / 991 * size.height
                    let r: CGFloat = i % 9 == 0 ? 1.4 : 0.7
                    context.fill(Path(ellipseIn: CGRect(x: x, y: y, width: r, height: r)),
                                 with: .color(.white.opacity(i % 9 == 0 ? 0.4 : 0.16)))
                }
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

