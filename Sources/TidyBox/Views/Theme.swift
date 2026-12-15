import SwiftUI
import TidyCore

/// Colours and Liquid Glass helpers. On macOS 26 (built with Xcode 26) the real Liquid Glass
/// APIs are used; on macOS 14 and 15 the same views fall back to frosted materials.
enum Theme {
    static let bucketPalette: [Color] = [.blue, .purple, .pink, .orange, .green, .teal, .indigo, .mint, .yellow, .red, .cyan, .brown]

    static func bucketColor(_ index: Int) -> Color {
        bucketPalette[index % bucketPalette.count]
    }

    static func kindColor(_ kind: FileKind) -> Color {
        switch kind {
        case .image: return .pink
        case .document: return .blue
        case .archive: return .brown
        case .video: return .purple
        case .audio: return .red
        case .installer: return .gray
        case .code: return .green
        case .folder: return .cyan
        case .other: return .secondary
        }
    }

    static func kindLabel(_ item: InboxItem) -> String {
        if item.isDirectory { return "FOLDER" }
        let ext = item.url.pathExtension.uppercased()
        return ext.isEmpty ? "FILE" : String(ext.prefix(5))
    }

    static let flame = LinearGradient(colors: [.yellow, .orange, .red], startPoint: .top, endPoint: .bottom)
    static let brand = LinearGradient(colors: [Color(red: 0.36, green: 0.55, blue: 1.0), Color(red: 0.62, green: 0.38, blue: 1.0)],
                                      startPoint: .topLeading, endPoint: .bottomTrailing)
}

extension View {
    /// A Liquid Glass surface (frosted material before macOS 26).
    @ViewBuilder
    func glassSurface(cornerRadius: CGFloat = 20, tint: Color? = nil, interactive: Bool = false) -> some View {
        #if compiler(>=6.2)
        if #available(macOS 26.0, *) {
            self.glassEffect(Self.liquidGlass(tint: tint, interactive: interactive), in: .rect(cornerRadius: cornerRadius))
        } else {
            self.frosted(cornerRadius: cornerRadius, tint: tint)
        }
        #else
        self.frosted(cornerRadius: cornerRadius, tint: tint)
        #endif
    }

    /// Capsule-shaped glass, for chips and pills.
    @ViewBuilder
    func glassCapsule(tint: Color? = nil, interactive: Bool = false) -> some View {
        #if compiler(>=6.2)
        if #available(macOS 26.0, *) {
            self.glassEffect(Self.liquidGlass(tint: tint, interactive: interactive), in: .capsule)
        } else {
            self.background(.ultraThinMaterial, in: Capsule())
                .background((tint ?? .clear).opacity(0.18), in: Capsule())
                .overlay(Capsule().strokeBorder(.white.opacity(0.22), lineWidth: 0.5))
        }
        #else
        self.background(.ultraThinMaterial, in: Capsule())
            .background((tint ?? .clear).opacity(0.18), in: Capsule())
            .overlay(Capsule().strokeBorder(.white.opacity(0.22), lineWidth: 0.5))
        #endif
    }

    /// Glass button styles, with bordered styles before macOS 26.
    @ViewBuilder
    func glassButton(prominent: Bool = false) -> some View {
        #if compiler(>=6.2)
        if #available(macOS 26.0, *) {
            if prominent { self.buttonStyle(.glassProminent) } else { self.buttonStyle(.glass) }
        } else {
            if prominent { self.buttonStyle(.borderedProminent) } else { self.buttonStyle(.bordered) }
        }
        #else
        if prominent { self.buttonStyle(.borderedProminent) } else { self.buttonStyle(.bordered) }
        #endif
    }

    /// Makes the whole window see-through (blurred desktop behind) on macOS 15 and later.
    @ViewBuilder
    func translucentWindow() -> some View {
        if #available(macOS 15.0, *) {
            self.containerBackground(.ultraThinMaterial, for: .window)
        } else {
            self.background(.ultraThinMaterial)
        }
    }

    private func frosted(cornerRadius: CGFloat, tint: Color?) -> some View {
        self.background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .background((tint ?? .clear).opacity(0.16), in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .strokeBorder(LinearGradient(colors: [.white.opacity(0.45), .white.opacity(0.08)],
                                             startPoint: .top, endPoint: .bottom), lineWidth: 0.8))
    }

    #if compiler(>=6.2)
    @available(macOS 26.0, *)
    fileprivate static func liquidGlass(tint: Color?, interactive: Bool) -> Glass {
        var glass = Glass.regular
        if let tint { glass = glass.tint(tint.opacity(0.35)) }
        if interactive { glass = glass.interactive() }
        return glass
    }
    #endif
}

/// Soft coloured light behind the glass, so the panels have something to refract.
struct AuroraBackground: View {
    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            ZStack {
                Circle().fill(Color.blue.opacity(0.32)).frame(width: w * 0.55).blur(radius: 90)
                    .position(x: w * 0.12, y: h * 0.18)
                Circle().fill(Color.purple.opacity(0.28)).frame(width: w * 0.5).blur(radius: 100)
                    .position(x: w * 0.85, y: h * 0.12)
                Circle().fill(Color.pink.opacity(0.22)).frame(width: w * 0.45).blur(radius: 110)
                    .position(x: w * 0.7, y: h * 0.95)
                Circle().fill(Color.teal.opacity(0.22)).frame(width: w * 0.4).blur(radius: 100)
                    .position(x: w * 0.25, y: h * 0.9)
            }
        }
        .allowsHitTesting(false)
        .ignoresSafeArea()
    }
}
