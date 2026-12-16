import AppKit
import SwiftUI
import TidyCore

/// The welcome window shown on first launch: what TidyBox does, which folders it uses,
/// the shortcuts, and "open at login". Closing it early counts as skipping; it can be
/// opened again from Settings › General.
@MainActor
final class SetupWindow: NSObject, NSWindowDelegate {
    static let shared = SetupWindow()
    static let size = CGSize(width: 620, height: 540)

    private var window: NSWindow?

    func showIfNeeded(_ model: AppModel) {
        if !model.state.settings.setupCompleted { show() }
    }

    func show() {
        if let window {
            NSApp.activate(ignoringOtherApps: true)
            window.makeKeyAndOrderFront(nil)
            return
        }
        let window = Self.makeWindow(SetupView(model: AppModel.shared) { [weak self] in self?.close() })
        window.delegate = self
        window.center()
        self.window = window
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    func close() {
        window?.close()
    }

    func windowWillClose(_ notification: Notification) {
        AppModel.shared.state.settings.setupCompleted = true
        AppModel.shared.saveNow()
        window = nil
    }

    /// A titled window whose title bar blends into the content, like Apple's own welcome windows.
    static func makeWindow<V: View>(_ view: V) -> NSWindow {
        let hosting = NSHostingController(rootView: view)
        hosting.sizingOptions = []
        let window = NSWindow(contentViewController: hosting)
        window.styleMask = [.titled, .closable, .fullSizeContentView]
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.isMovableByWindowBackground = true
        window.title = "Welcome to TidyBox"
        window.isReleasedWhenClosed = false
        window.setContentSize(size)
        return window
    }
}

struct SetupView: View {
    enum Page: Int, CaseIterable {
        case welcome, folders, ready
    }

    @ObservedObject var model: AppModel
    var finish: () -> Void
    @State private var page: Page
    @State private var openAtLogin = true
    @AppStorage("translucentWindow") private var translucent = true
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    init(model: AppModel, page: Page = .welcome, finish: @escaping () -> Void) {
        self.model = model
        self.finish = finish
        _page = State(initialValue: page)
    }

    var body: some View {
        VStack(spacing: 0) {
            Group {
                switch page {
                case .welcome: WelcomePage()
                case .folders: FoldersPage(model: model)
                case .ready: ReadyPage(openAtLogin: $openAtLogin)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .transition(.opacity)

            Divider()
            footer
        }
        .frame(width: SetupWindow.size.width, height: SetupWindow.size.height)
        .background {
            if translucent && !reduceTransparency {
                VisualEffectBackground(material: .underWindowBackground).ignoresSafeArea()
            }
        }
        .animation(.easeInOut(duration: 0.2), value: page)
    }

    private var footer: some View {
        HStack(spacing: 8) {
            HStack(spacing: 6) {
                ForEach(Page.allCases, id: \.self) { p in
                    Circle()
                        .fill(p == page ? Color.accentColor : Color.primary.opacity(0.18))
                        .frame(width: 6, height: 6)
                }
            }
            .accessibilityLabel("Step \(page.rawValue + 1) of \(Page.allCases.count)")
            Spacer()
            if page != .welcome {
                Button("Back") { go(-1) }
                    .keyboardShortcut(.cancelAction)
            }
            if page == .ready {
                Button("Start Using TidyBox") {
                    LoginItem.shared.set(openAtLogin)
                    model.state.settings.setupCompleted = true
                    finish()
                }
                .keyboardShortcut(.defaultAction)
                .buttonStyle(.borderedProminent)
            } else {
                Button("Continue") { go(1) }
                    .keyboardShortcut(.defaultAction)
                    .buttonStyle(.borderedProminent)
            }
        }
        .controlSize(.large)
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
    }

    private func go(_ delta: Int) {
        page = Page(rawValue: page.rawValue + delta) ?? page
    }
}

/// The big title at the top of each page.
private struct PageHeader: View {
    let symbol: String
    let title: String
    let subtitle: String

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: symbol)
                .font(.system(size: 30, weight: .medium))
                .foregroundStyle(.white)
                .frame(width: 64, height: 64)
                .background(RoundedRectangle(cornerRadius: 15, style: .continuous)
                    .fill(Color.accentColor.gradient))
                .shadow(color: Color.accentColor.opacity(0.3), radius: 8, y: 3)
            Text(title)
                .font(.title.weight(.semibold))
            Text(subtitle)
                .font(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 440)
        }
        .padding(.top, 34)
        .padding(.bottom, 22)
    }
}

private struct WelcomePage: View {
    var body: some View {
        VStack(spacing: 0) {
            PageHeader(symbol: "tray.full",
                       title: "Welcome to TidyBox",
                       subtitle: "Keep Downloads and Desktop tidy as a habit, a few files at a time.")
            VStack(alignment: .leading, spacing: 18) {
                Feature(symbol: "rectangle.and.text.magnifyingglass", title: "Quick Sort from anywhere",
                        detail: "Press \(HotKeyPreset.current == .off ? "the Quick Sort shortcut" : HotKeyPreset.current.symbol) in any app, pick a file and press a number to put it away.")
                Feature(symbol: "wand.and.stars", title: "Rules that ask first",
                        detail: "Every rule shows a preview. Nothing moves until you say so.")
                Feature(symbol: "arrow.uturn.backward", title: "Everything can be undone",
                        detail: "⌘Z puts files back. Nothing is ever deleted: unwanted files go to the macOS Trash.")
                Feature(symbol: "flame", title: "A weekly habit",
                        detail: "A short review each week keeps the pile small and your streak going.")
            }
            .frame(maxWidth: 440, alignment: .leading)
        }
    }
}

private struct Feature: View {
    let symbol: String
    let title: String
    let detail: String

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: symbol)
                .font(.system(size: 20))
                .foregroundStyle(.tint)
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.headline)
                Text(detail)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

private struct FoldersPage: View {
    @ObservedObject var model: AppModel
    @State private var watchedSelection: String?
    @State private var bucketSelection: UUID?

    var body: some View {
        VStack(spacing: 0) {
            PageHeader(symbol: "folder.badge.gearshape",
                       title: "Choose Your Folders",
                       subtitle: "New files land in your Inbox. You sort them into your own folders.")
                .padding(.top, -12)
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Watch for new files in")
                        .font(.headline)
                    List(selection: $watchedSelection) {
                        ForEach(model.state.settings.watchedFolders, id: \.self) { path in
                            FolderLine(symbol: AppModel.symbol(forWatched: Paths.expand(path)),
                                       name: Paths.expand(path).lastPathComponent,
                                       path: Paths.abbreviate(Paths.expand(path)))
                                .tag(path)
                        }
                    }
                    .listStyle(.bordered(alternatesRowBackgrounds: true))
                    .frame(height: 74)
                    EditableListFooter(add: { model.chooseWatchedFolder() },
                                       remove: removeWatched,
                                       canRemove: watchedSelection != nil && model.state.settings.watchedFolders.count > 1)
                }
                VStack(alignment: .leading, spacing: 6) {
                    Text("Sort into")
                        .font(.headline)
                    List(selection: $bucketSelection) {
                        ForEach(model.destinations) { bucket in
                            FolderLine(symbol: bucket.symbol, name: bucket.name, path: Paths.abbreviate(bucket.url))
                                .tag(bucket.id)
                        }
                    }
                    .listStyle(.bordered(alternatesRowBackgrounds: true))
                    .frame(height: 120)
                    EditableListFooter(add: { model.chooseBucketFolders() },
                                       remove: removeBucket,
                                       canRemove: bucketSelection != nil,
                                       note: "Missing folders are created when you first move a file there.")
                }
            }
            .padding(.horizontal, 40)
        }
    }

    private func removeWatched() {
        guard let path = watchedSelection else { return }
        model.state.settings.watchedFolders.removeAll { $0 == path }
        watchedSelection = nil
        model.restartWatching()
        model.refresh()
    }

    private func removeBucket() {
        guard let id = bucketSelection, let bucket = model.state.buckets.first(where: { $0.id == id }) else { return }
        model.removeBucket(bucket)
        bucketSelection = nil
    }
}

private struct FolderLine: View {
    let symbol: String
    let name: String
    let path: String

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: symbol)
                .foregroundStyle(.tint)
                .frame(width: 18)
            Text(name)
            Spacer()
            Text(path)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .truncationMode(.middle)
        }
    }
}

private struct ReadyPage: View {
    @Binding var openAtLogin: Bool
    @ObservedObject private var login = LoginItem.shared
    @State private var screenshotFolder = ScreenshotLocation.current

    private let shortcuts: [(String, String)] = [
        ("↑ ↓", "Choose a file"),
        ("⏎", "Accept the suggestion"),
        ("⌘1–9", "Move to a folder"),
        ("⌘0", "Move to To Decide"),
        ("⌘⌫", "Move to the Trash"),
        ("⌘Z", "Undo"),
        ("⌘Y", "Quick Look"),
        ("esc", "Close"),
    ]

    var body: some View {
        VStack(spacing: 0) {
            PageHeader(symbol: "keyboard",
                       title: "You're All Set",
                       subtitle: quickSortLine)
                .padding(.top, -12)
            VStack(alignment: .leading, spacing: 16) {
                Grid(alignment: .leading, horizontalSpacing: 28, verticalSpacing: 7) {
                    ForEach(0..<shortcuts.count / 2, id: \.self) { row in
                        GridRow {
                            shortcut(shortcuts[row * 2])
                            shortcut(shortcuts[row * 2 + 1])
                        }
                    }
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color.primary.opacity(0.05)))

                Toggle("Open TidyBox at login", isOn: $openAtLogin)
                    .disabled(!login.isAvailable)

                HStack(spacing: 8) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Save new screenshots to Pictures/Screenshots")
                        Text(screenshotFolder.map { "Now: \(Paths.abbreviate(Paths.expand($0)))" } ?? "Now: Desktop")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    if ScreenshotLocation.isPicturesScreenshots(screenshotFolder) {
                        Label("On", systemImage: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                    } else {
                        Button("Use This Folder") {
                            ScreenshotLocation.usePicturesScreenshots()
                            screenshotFolder = ScreenshotLocation.current
                        }
                    }
                }
            }
            .frame(maxWidth: 480)
        }
    }

    private var quickSortLine: String {
        let preset = HotKeyPreset.current
        if preset == .off { return "Open Quick Sort from the menu bar. These keys work there:" }
        return "Press \(preset.symbol) in any app to open Quick Sort. Then:"
    }

    private func shortcut(_ s: (String, String)) -> some View {
        HStack(spacing: 8) {
            Text(s.0)
                .font(.callout.weight(.medium).monospaced())
                .frame(width: 52, alignment: .trailing)
            Text(s.1)
                .foregroundStyle(.secondary)
        }
    }
}

/// Where macOS saves new screenshots (⇧⌘5 › Options). Demo mode only pretends, so trying
/// TidyBox never changes a system setting.
@MainActor
enum ScreenshotLocation {
    private static var simulated: String?
    static let target = "~/Pictures/Screenshots"

    static var current: String? {
        if AppModel.demoRequested { return simulated }
        return UserDefaults(suiteName: "com.apple.screencapture")?.string(forKey: "location")
    }

    static func isPicturesScreenshots(_ path: String?) -> Bool {
        guard let path else { return false }
        return Paths.expand(path).standardizedFileURL.path == Paths.expand(target).standardizedFileURL.path
    }

    static func usePicturesScreenshots() {
        if AppModel.demoRequested {
            simulated = target
            return
        }
        let folder = Paths.expand(target)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/defaults")
        p.arguments = ["write", "com.apple.screencapture", "location", "-string", folder.path]
        try? p.run()
        p.waitUntilExit()
    }
}
