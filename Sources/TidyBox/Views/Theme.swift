import AppKit
import SwiftUI
import TidyCore
import UniformTypeIdentifiers

/// Text formatting shared by the views, kept close to how Finder words things.
enum Format {
    static func size(_ bytes: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }

    static func added(_ date: Date) -> String {
        let calendar = Calendar.current
        let time = date.formatted(date: .omitted, time: .shortened)
        if calendar.isDateInToday(date) { return "Today at \(time)" }
        if calendar.isDateInYesterday(date) { return "Yesterday at \(time)" }
        return date.formatted(date: .abbreviated, time: .omitted)
    }

    static func shortAge(_ date: Date) -> String {
        let days = max(0, Int(Date().timeIntervalSince(date) / 86_400))
        if days == 0 { return "Today" }
        if days == 1 { return "Yesterday" }
        return "\(days)d"
    }

    static func items(_ n: Int) -> String {
        n == 1 ? "1 item" : "\(n) items"
    }
}

extension InboxItem {
    /// "PDF document", "Disk Image", "Folder": the same words Finder uses.
    var kindDescription: String {
        if isDirectory && url.pathExtension.lowercased() != "app" { return "Folder" }
        let friendly = ["docx": "Word document", "doc": "Word document", "xlsx": "Excel workbook",
                        "xls": "Excel workbook", "pptx": "PowerPoint deck", "ppt": "PowerPoint deck",
                        "csv": "CSV document"]
        if let name = friendly[url.pathExtension.lowercased()] { return name }
        if let type = UTType(filenameExtension: url.pathExtension), let text = type.localizedDescription {
            return text.prefix(1).uppercased() + text.dropFirst()
        }
        return url.pathExtension.isEmpty ? "Document" : url.pathExtension.uppercased() + " file"
    }

    var locationName: String { sourceFolder.lastPathComponent }
}

/// The file's own Finder icon.
struct FileIcon: View {
    let url: URL
    var size: CGFloat = 16

    var body: some View {
        Image(nsImage: NSWorkspace.shared.icon(forFile: url.path))
            .resizable()
            .interpolation(.high)
            .frame(width: size, height: size)
    }
}

extension View {
    /// A floating capsule: Liquid Glass on macOS 26, a material elsewhere.
    @ViewBuilder
    func floatingCapsule() -> some View {
        #if compiler(>=6.2)
        if #available(macOS 26.0, *) {
            self.glassEffect(.regular, in: .capsule)
        } else {
            self.materialCapsule()
        }
        #else
        self.materialCapsule()
        #endif
    }

    private func materialCapsule() -> some View {
        self.background(.regularMaterial, in: Capsule())
            .overlay(Capsule().strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.5))
            .shadow(color: .black.opacity(0.12), radius: 10, y: 4)
    }
}

/// Blurs whatever is behind the window (the desktop or other windows).
struct VisualEffectBackground: NSViewRepresentable {
    var material: NSVisualEffectView.Material = .underWindowBackground

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = .behindWindow
        view.state = .active
        return view
    }

    func updateNSView(_ view: NSVisualEffectView, context: Context) {
        view.material = material
    }
}
