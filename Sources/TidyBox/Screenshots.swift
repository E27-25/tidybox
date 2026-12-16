import AppKit
import Metal
import SwiftUI
import TidyCore

/// `TidyBox --screenshots <folder>` shows the main screens with demo data, captures them
/// from the screen (so translucency and Liquid Glass show), saves PNGs and quits.
/// CI uses it to keep the README pictures up to date.
@MainActor
enum Screenshots {
    static var outputDirectory: URL? {
        let args = CommandLine.arguments
        guard let i = args.firstIndex(of: "--screenshots"), i + 1 < args.count else { return nil }
        return URL(fileURLWithPath: args[i + 1], isDirectory: true)
    }

    private enum Frame {
        /// A normal window with a title bar and toolbar.
        case window
        /// A borderless panel with rounded corners and a material behind it (menus, sheets).
        case panel(NSVisualEffectView.Material, radius: CGFloat)
        /// The welcome window: a title bar that blends into the content.
        case setup
    }

    static func run(to dir: URL) async {
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        if let screen = NSScreen.main {
            print("Screen: \(screen.frame.size), visible \(screen.visibleFrame.size), scale \(screen.backingScaleFactor)")
        }
        print("Reduce Transparency: \(NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency)")
        print("GPU: \(MTLCreateSystemDefaultDevice()?.name ?? "none")")
        await useSystemWallpaperOnCI()
        let model = AppModel.shared
        await waitFor { !model.inbox.isEmpty }

        let board = CGSize(width: 1000, height: 640)
        select(model, named: "Screenshot")
        await shoot(MainWindow().environmentObject(model), size: board, frame: .window,
                    file: dir.appendingPathComponent("board.png"), title: model.title)
        await shoot(MainWindow().environmentObject(model), size: board, frame: .window,
                    file: dir.appendingPathComponent("board-dark.png"), dark: true, title: model.title)

        await shootQuickSort(model, over: board, file: dir.appendingPathComponent("quicksort.png"))
        await shootQuickSort(model, over: board, file: dir.appendingPathComponent("quicksort-dark.png"), dark: true)

        await shoot(MenuPanel().environmentObject(model), size: CGSize(width: 290, height: 0),
                    frame: .panel(.menu, radius: 12), file: dir.appendingPathComponent("menubar.png"))

        model.startReview()
        await waitFor { !model.toDecide.isEmpty }
        select(model, named: "old-resume")
        await shoot(MainWindow().environmentObject(model), size: CGSize(width: 1000, height: 560), frame: .window,
                    file: dir.appendingPathComponent("review.png"), title: model.title)
        model.finishReview()

        model.planRules()
        await waitFor { !model.preview.isEmpty }
        model.showPreview = false
        await shoot(PreviewSheet().environmentObject(model), size: CGSize(width: 760, height: 440),
                    frame: .panel(.windowBackground, radius: 14), file: dir.appendingPathComponent("rule-preview.png"))

        await shoot(FoldersSettings().environmentObject(model), size: CGSize(width: 620, height: 420),
                    frame: .window, file: dir.appendingPathComponent("settings-folders.png"), title: "Folders")
        await shoot(RulesSettings().environmentObject(model), size: CGSize(width: 620, height: 460),
                    frame: .window, file: dir.appendingPathComponent("settings-rules.png"), title: "Rules")
        if let rule = model.state.rules.first(where: { $0.name.hasPrefix("Screenshots") }) {
            await shoot(RuleEditor(rule: rule, title: "Edit Rule", save: { _ in }, cancel: {}).environmentObject(model),
                        size: CGSize(width: 640, height: 420), frame: .panel(.windowBackground, radius: 14),
                        file: dir.appendingPathComponent("rule-editor.png"))
        }
        await shoot(GeneralSettings().environmentObject(model), size: CGSize(width: 620, height: 520),
                    frame: .window, file: dir.appendingPathComponent("settings-general.png"), title: "General")

        let setupPages: [(SetupView.Page, String)] = [(.welcome, "setup-welcome"), (.folders, "setup-folders"),
                                                       (.ready, "setup-ready")]
        for (page, name) in setupPages {
            await shoot(SetupView(model: model, page: page) {}, size: SetupWindow.size, frame: .setup,
                        file: dir.appendingPathComponent("\(name).png"))
        }

        print("Saved screenshots to \(dir.path)")
        exit(0)
    }

    /// CI Macs start with a plain desktop, which hides any translucency. On CI only
    /// (never on your own Mac) use one of the built-in desktop pictures instead.
    private static func useSystemWallpaperOnCI() async {
        guard ProcessInfo.processInfo.environment["CI"] == "true", let screen = NSScreen.main else { return }
        let dir = URL(fileURLWithPath: "/System/Library/Desktop Pictures", isDirectory: true)
        let files = (try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)) ?? []
        let pictures = files.filter { ["heic", "jpg", "jpeg", "png"].contains($0.pathExtension.lowercased()) }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
        print("Desktop pictures: \(pictures.map(\.lastPathComponent).prefix(20))")
        let preferred = ["Tahoe", "Sequoia", "Sonoma", "Ventura"]
        let pick = preferred.lazy.compactMap { name in pictures.first { $0.lastPathComponent.contains(name) } }.first
            ?? pictures.first
        guard let pick else { return }
        do {
            try NSWorkspace.shared.setDesktopImageURL(pick, for: screen, options: [:])
            print("Wallpaper: \(pick.lastPathComponent)")
        } catch {
            print("Couldn't set wallpaper: \(error.localizedDescription)")
        }
        try? await Task.sleep(nanoseconds: 2_000_000_000)
    }

    private static func select(_ model: AppModel, named prefix: String) {
        if let item = model.currentItems.first(where: { $0.name.hasPrefix(prefix) }) {
            model.selection = [item.id]
        }
    }

    private static func waitFor(_ condition: () -> Bool) async {
        for _ in 0..<100 {
            if condition() { break }
            try? await Task.sleep(nanoseconds: 100_000_000)
        }
        try? await Task.sleep(nanoseconds: 300_000_000)
    }

    /// Opens the main window, then the Quick Sort overlay on top of it, and captures both.
    private static func shootQuickSort(_ model: AppModel, over size: CGSize, file: URL, dark: Bool = false) async {
        NSApp.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
        model.section = .inbox(nil)
        select(model, named: "Screenshot")
        let backdrop = await present(MainWindow().environmentObject(model), size: size, frame: .window,
                                     dark: dark, title: model.title)
        let overlay = QuickSortController.shared
        overlay.show(center: NSPoint(x: backdrop.frame.midX, y: backdrop.frame.midY - 10))
        if let item = model.inbox.first(where: { $0.name.hasPrefix("Screenshot") }) {
            overlay.state.selectedID = item.id
        }
        try? await Task.sleep(nanoseconds: 2_500_000_000)
        if !captureScreen(backdrop.frame, on: backdrop.screen, to: file) {
            renderOffscreen(backdrop, to: file)
        }
        overlay.close()
        backdrop.orderOut(nil)
        NSApp.appearance = nil
    }

    /// Shows `view` in a real window over the desktop and captures it.
    private static func shoot<V: View>(_ view: V, size: CGSize, frame: Frame, file: URL, dark: Bool = false,
                                       title: String = "TidyBox") async {
        let window = await present(view, size: size, frame: frame, dark: dark, title: title)
        if !captureScreen(window.frame, on: window.screen, to: file) {
            renderOffscreen(window, to: file)
        }
        window.orderOut(nil)
    }

    private static func present<V: View>(_ view: V, size: CGSize, frame: Frame, dark: Bool,
                                         title: String) async -> NSWindow {
        var contentSize = size
        if size.height == 0 {
            let probe = NSHostingView(rootView: view.frame(width: size.width))
            contentSize.height = ceil(probe.fittingSize.height)
        }

        let window: NSWindow
        switch frame {
        case .window:
            let hosting = NSHostingController(rootView: view)
            hosting.sizingOptions = []
            hosting.sceneBridgingOptions = .all
            window = NSWindow(contentViewController: hosting)
            window.styleMask = [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView]
            window.toolbarStyle = .unified
            window.title = title
            window.setContentSize(contentSize)
        case .setup:
            window = SetupWindow.makeWindow(view)
        case .panel(let material, let radius):
            window = KeyableWindow(contentRect: NSRect(origin: .zero, size: contentSize),
                                   styleMask: [.borderless, .fullSizeContentView], backing: .buffered, defer: false)
            window.isOpaque = false
            window.backgroundColor = .clear
            let backdrop = NSVisualEffectView(frame: NSRect(origin: .zero, size: contentSize))
            backdrop.material = material
            backdrop.blendingMode = .behindWindow
            backdrop.state = .active
            backdrop.wantsLayer = true
            backdrop.layer?.cornerRadius = radius
            backdrop.layer?.masksToBounds = true
            let host = NSHostingView(rootView: view.frame(width: contentSize.width, height: contentSize.height))
            host.frame = backdrop.bounds
            host.autoresizingMask = [.width, .height]
            backdrop.addSubview(host)
            window.contentView = backdrop
        }
        window.isReleasedWhenClosed = false
        window.hasShadow = true
        window.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)

        let screen = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1920, height: 1080)
        let windowSize = window.frame.size
        window.setFrameOrigin(NSPoint(x: screen.minX + max(0, (screen.width - windowSize.width) / 2),
                                      y: screen.minY + max(0, (screen.height - windowSize.height) / 2)))
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        window.orderFrontRegardless()
        try? await Task.sleep(nanoseconds: 2_500_000_000)
        return window
    }

    private static func captureScreen(_ f: NSRect, on windowScreen: NSScreen?, to file: URL) -> Bool {
        guard let screen = windowScreen ?? NSScreen.main else { return false }
        guard screen.frame.contains(f) else {
            print("Window \(f) does not fit on the screen; using offscreen rendering")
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
        print("screencapture \(file.lastPathComponent): status \(p.terminationStatus), \(bytes) bytes, frame \(f)")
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
