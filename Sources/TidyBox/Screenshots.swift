import AppKit
import SwiftUI

/// `TidyBox --screenshots <folder>` renders the main screens with demo data to PNG files, then quits.
/// CI uses it to keep the README pictures up to date.
@MainActor
enum Screenshots {
    static var outputDirectory: URL? {
        let args = CommandLine.arguments
        guard let i = args.firstIndex(of: "--screenshots"), i + 1 < args.count else { return nil }
        return URL(fileURLWithPath: args[i + 1], isDirectory: true)
    }

    static func run(to dir: URL) async {
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let model = AppModel(demo: true)
        await waitFor { !model.inbox.isEmpty }

        await shoot(BoardView().environmentObject(model), size: CGSize(width: 1080, height: 660),
                    title: "TidyBox", file: dir.appendingPathComponent("board.png"))
        await shoot(BoardView().environmentObject(model), size: CGSize(width: 1080, height: 660),
                    title: "TidyBox", file: dir.appendingPathComponent("board-dark.png"), dark: true)

        model.startReview()
        await waitFor { !model.toDecide.isEmpty }
        await shoot(BoardView().environmentObject(model), size: CGSize(width: 1080, height: 560),
                    title: "TidyBox", file: dir.appendingPathComponent("review.png"))
        model.mode = .inbox

        model.planRules()
        await waitFor { !model.preview.isEmpty }
        model.showPreview = false
        await shoot(PreviewSheet().environmentObject(model), size: CGSize(width: 640, height: 480),
                    title: "Run rules", file: dir.appendingPathComponent("rule-preview.png"))

        await shoot(FoldersSettings().environmentObject(model), size: CGSize(width: 620, height: 440),
                    title: "Settings · Folders", file: dir.appendingPathComponent("settings-folders.png"))
        await shoot(RulesSettings().environmentObject(model), size: CGSize(width: 620, height: 440),
                    title: "Settings · Rules", file: dir.appendingPathComponent("settings-rules.png"))
        await shoot(GeneralSettings().environmentObject(model), size: CGSize(width: 620, height: 520),
                    title: "Settings · General", file: dir.appendingPathComponent("settings-general.png"))

        print("Saved screenshots to \(dir.path)")
        exit(0)
    }

    private static func waitFor(_ condition: () -> Bool) async {
        for _ in 0..<100 {
            if condition() { break }
            try? await Task.sleep(nanoseconds: 100_000_000)
        }
        try? await Task.sleep(nanoseconds: 300_000_000)
    }

    private static func shoot<V: View>(_ view: V, size: CGSize, title: String, file: URL, dark: Bool = false) async {
        let window = NSWindow(contentRect: NSRect(origin: .zero, size: size),
                              styleMask: [.titled, .closable, .miniaturizable, .resizable],
                              backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.title = title
        window.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
        window.contentView = NSHostingView(rootView: view.frame(width: size.width, height: size.height))
        window.setFrameOrigin(NSPoint(x: 60, y: 60))
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        window.orderFrontRegardless()
        try? await Task.sleep(nanoseconds: 1_500_000_000)

        guard let content = window.contentView else { return }
        let target = content.superview ?? content
        target.layoutSubtreeIfNeeded()
        if let rep = target.bitmapImageRepForCachingDisplay(in: target.bounds) {
            target.cacheDisplay(in: target.bounds, to: rep)
            if let png = rep.representation(using: .png, properties: [:]) {
                try? png.write(to: file)
                print("Saved \(file.lastPathComponent)")
            }
        }
        window.orderOut(nil)
    }
}
