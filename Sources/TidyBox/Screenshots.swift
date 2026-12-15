import AppKit
import SwiftUI

/// `TidyBox --screenshots <folder>` shows the main screens with demo data, captures them
/// from the screen (so Liquid Glass and translucency show), saves PNGs and quits.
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
        if let screen = NSScreen.main {
            print("Screen: \(screen.frame.size), scale \(screen.backingScaleFactor)")
        }
        let model = AppModel(demo: true)
        await waitFor { !model.inbox.isEmpty }

        await shoot(BoardView().environmentObject(model), size: CGSize(width: 1000, height: 690),
                    file: dir.appendingPathComponent("board.png"))
        await shoot(BoardView().environmentObject(model), size: CGSize(width: 1000, height: 690),
                    file: dir.appendingPathComponent("board-dark.png"), dark: true)

        await shoot(MenuPanel().environmentObject(model), size: CGSize(width: 340, height: 0),
                    file: dir.appendingPathComponent("menubar.png"), chrome: false)

        model.startReview()
        await waitFor { !model.toDecide.isEmpty }
        await shoot(BoardView().environmentObject(model), size: CGSize(width: 1000, height: 600),
                    file: dir.appendingPathComponent("review.png"))
        model.mode = .inbox

        model.planRules()
        await waitFor { !model.preview.isEmpty }
        model.showPreview = false
        await shoot(PreviewSheet().environmentObject(model), size: CGSize(width: 660, height: 500),
                    file: dir.appendingPathComponent("rule-preview.png"))

        await shoot(FoldersSettings().environmentObject(model), size: CGSize(width: 620, height: 440),
                    file: dir.appendingPathComponent("settings-folders.png"), opaque: true)
        await shoot(RulesSettings().environmentObject(model), size: CGSize(width: 620, height: 440),
                    file: dir.appendingPathComponent("settings-rules.png"), opaque: true)
        await shoot(GeneralSettings().environmentObject(model), size: CGSize(width: 620, height: 520),
                    file: dir.appendingPathComponent("settings-general.png"), opaque: true)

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

    /// Shows `view` in a real window over the desktop and captures it.
    /// `chrome: false` makes a borderless rounded panel (for the menu bar panel).
    /// `opaque: true` uses a normal window background (for Settings).
    private static func shoot<V: View>(_ view: V, size: CGSize, file: URL, dark: Bool = false,
                                       chrome: Bool = true, opaque: Bool = false) async {
        var frameSize = size
        if size.height == 0 {
            let probe = NSHostingView(rootView: view)
            frameSize.height = ceil(probe.fittingSize.height)
        }
        let style: NSWindow.StyleMask = chrome
            ? [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView]
            : [.borderless, .fullSizeContentView]
        let window = KeyableWindow(contentRect: NSRect(origin: .zero, size: frameSize), styleMask: style,
                                   backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = true
        window.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)

        let backdrop = NSVisualEffectView(frame: NSRect(origin: .zero, size: frameSize))
        backdrop.material = opaque ? .windowBackground : (chrome ? .underWindowBackground : .popover)
        backdrop.blendingMode = opaque ? .withinWindow : .behindWindow
        backdrop.state = .active
        backdrop.wantsLayer = true
        if !chrome {
            backdrop.layer?.cornerRadius = 18
            backdrop.layer?.masksToBounds = true
        }
        let host = NSHostingView(rootView: view.frame(width: frameSize.width, height: frameSize.height))
        host.frame = backdrop.bounds
        host.autoresizingMask = [.width, .height]
        backdrop.addSubview(host)
        window.contentView = backdrop

        let screen = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1920, height: 1080)
        window.setFrameOrigin(NSPoint(x: screen.minX + max(0, (screen.width - frameSize.width) / 2),
                                      y: screen.minY + max(0, (screen.height - frameSize.height) / 2)))
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        window.orderFrontRegardless()
        try? await Task.sleep(nanoseconds: 2_000_000_000)

        if !captureScreen(window, to: file) {
            renderOffscreen(window, to: file)
        }
        window.orderOut(nil)
    }

    private static func captureScreen(_ window: NSWindow, to file: URL) -> Bool {
        guard let screen = window.screen ?? NSScreen.main else { return false }
        let f = window.frame
        guard screen.frame.contains(f) else {
            print("Window does not fit on the screen; using offscreen rendering")
            return false
        }
        let top = screen.frame.maxY - f.maxY
        let rect = "\(Int(f.minX)),\(Int(top)),\(Int(f.width)),\(Int(f.height))"
        try? FileManager.default.removeItem(at: file)
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
        p.arguments = ["-x", "-R", rect, file.path]
        do { try p.run() } catch { return false }
        p.waitUntilExit()
        let attrs = try? FileManager.default.attributesOfItem(atPath: file.path)
        let bytes = (attrs?[.size] as? NSNumber)?.intValue ?? 0
        print("screencapture \(file.lastPathComponent): status \(p.terminationStatus), \(bytes) bytes")
        return p.terminationStatus == 0 && bytes > 10_000
    }

    private static func renderOffscreen(_ window: NSWindow, to file: URL) {
        guard let content = window.contentView else { return }
        let target = content.superview ?? content
        target.layoutSubtreeIfNeeded()
        guard let rep = target.bitmapImageRepForCachingDisplay(in: target.bounds) else { return }
        target.cacheDisplay(in: target.bounds, to: rep)
        try? rep.representation(using: .png, properties: [:])?.write(to: file)
        print("Rendered \(file.lastPathComponent) offscreen")
    }
}

/// A borderless window that can still become key, so controls draw as active in screenshots.
private final class KeyableWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}
