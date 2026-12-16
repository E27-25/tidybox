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

            footer
        }
        .frame(width: SetupWindow.size.width, height: SetupWindow.size.height)
        .background(Color(nsColor: .windowBackgroundColor))
        .animation(.easeInOut(duration: 0.2), value: page)
    }

    private var footer: some View {
        HStack(spacing: 10) {
            if page != .ready {
                Button("Set Up Later") { finish() }
                    .buttonStyle(.link)
                    .foregroundStyle(.secondary)
            }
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
        .padding(.horizontal, 24)
        .padding(.bottom, 20)
        .padding(.top, 8)
    }

    private func go(_ delta: Int) {
        page = Page(rawValue: page.rawValue + delta) ?? page
    }
}

/// The app's own icon, or a plain symbol when running unbundled (`swift run`).
struct AppIconImage: View {
    var size: CGFloat = 96

    var body: some View {
        if Bundle.main.bundleURL.pathExtension == "app", let icon = NSApp.applicationIconImage {
            Image(nsImage: icon)
                .resizable()
                .interpolation(.high)
                .frame(width: size, height: size)
        } else {
            Image(systemName: "tray.full.fill")
                .font(.system(size: size * 0.42, weight: .medium))
                .foregroundStyle(.white)
                .frame(width: size * 0.8, height: size * 0.8)
                .background(RoundedRectangle(cornerRadius: size * 0.18, style: .continuous).fill(Color.accentColor.gradient))
                .frame(width: size, height: size)
        }
    }
}

/// Title and one line of explanation at the top of a page.
private struct PageTitle: View {
    let title: String
    let subtitle: String

    var body: some View {
        VStack(spacing: 6) {
            Text(title)
                .font(.system(size: 22, weight: .semibold))
            Text(subtitle)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 460)
        }
    }
}

/// A rounded group, the way System Settings groups related rows.
private struct GroupedBox<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) { content }
            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(.quinary))
            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(.separator.opacity(0.6), lineWidth: 0.5))
    }
}

private struct WelcomePage: View {
    var body: some View {
        VStack(spacing: 0) {
            AppIconImage(size: 104)
                .padding(.top, 34)
            PageTitle(title: "Welcome to TidyBox",
                      subtitle: "Keep Downloads and Desktop tidy as a habit, a few files at a time.")
                .padding(.top, 6)
                .padding(.bottom, 26)
            VStack(alignment: .leading, spacing: 18) {
                Feature(symbol: "rectangle.and.text.magnifyingglass", title: "Quick Sort from anywhere",
                        detail: "Press \(HotKeyCenter.shared.symbol ?? "the Quick Sort shortcut") in any app, pick a file and press a number to put it away.")
                Feature(symbol: "eye", title: "Rules that ask first",
                        detail: "Every rule shows a preview. Nothing moves until you say so.")
                Feature(symbol: "arrow.uturn.backward", title: "Everything can be undone",
                        detail: "⌘Z puts files back. Nothing is deleted: unwanted files go to the Trash.")
                Feature(symbol: "calendar", title: "A weekly habit",
                        detail: "A short review each week keeps the pile small.")
            }
            .frame(width: 430, alignment: .leading)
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
                .font(.system(size: 19, weight: .regular))
                .foregroundStyle(.tint)
                .frame(width: 30, height: 24)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .fontWeight(.semibold)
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
            PageTitle(title: "Choose Your Folders",
                      subtitle: "New files in these folders show up in your Inbox. You sort them into your own folders.")
                .padding(.top, 40)
                .padding(.bottom, 22)
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Watch for new files")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.secondary)
                    List(selection: $watchedSelection) {
                        ForEach(model.state.settings.watchedFolders, id: \.self) { path in
                            FolderLine(symbol: AppModel.symbol(forWatched: Paths.expand(path)),
                                       name: Paths.expand(path).lastPathComponent,
                                       path: Paths.abbreviate(Paths.expand(path)))
                                .tag(path)
                        }
                    }
                    .listStyle(.bordered(alternatesRowBackgrounds: true))
                    .frame(height: 76)
                    EditableListFooter(add: { model.chooseWatchedFolder() },
                                       remove: removeWatched,
                                       canRemove: watchedSelection != nil && model.state.settings.watchedFolders.count > 1)
                }
                VStack(alignment: .leading, spacing: 6) {
                    Text("Sort into")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.secondary)
                    List(selection: $bucketSelection) {
                        ForEach(model.destinations) { bucket in
                            FolderLine(symbol: bucket.symbol, name: bucket.name, path: Paths.abbreviate(bucket.url))
                                .tag(bucket.id)
                        }
                    }
                    .listStyle(.bordered(alternatesRowBackgrounds: true))
                    .frame(height: 136)
                    EditableListFooter(add: { model.chooseBucketFolders() },
                                       remove: removeBucket,
                                       canRemove: bucketSelection != nil,
                                       note: "Missing folders are created the first time you move a file there.")
                }
            }
            .padding(.horizontal, 44)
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
        ("↑↓", "Choose a file"),
        ("↩", "Accept the suggestion"),
        ("⌘1–9", "Move to a folder"),
        ("⌘0", "Move to To Decide"),
        ("⌘⌫", "Move to the Trash"),
        ("⌘Z", "Undo"),
        ("⌘Y", "Quick Look"),
        ("esc", "Close"),
    ]

    var body: some View {
        VStack(spacing: 0) {
            PageTitle(title: "You're All Set", subtitle: quickSortLine)
                .padding(.top, 40)
                .padding(.bottom, 22)
            VStack(alignment: .leading, spacing: 16) {
                GroupedBox {
                    Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 9) {
                        ForEach(0..<shortcuts.count / 2, id: \.self) { row in
                            GridRow {
                                key(shortcuts[row * 2].0)
                                Text(shortcuts[row * 2].1)
                                    .padding(.trailing, 18)
                                key(shortcuts[row * 2 + 1].0)
                                Text(shortcuts[row * 2 + 1].1)
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 14)
                }

                GroupedBox {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Open TidyBox at login")
                            Text("Stays in the menu bar, ready for the shortcut.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Toggle("", isOn: $openAtLogin)
                            .toggleStyle(.switch)
                            .labelsHidden()
                            .disabled(!login.isAvailable)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    Divider().padding(.leading, 14)
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Save new screenshots to Pictures › Screenshots")
                            Text(screenshotFolder.map { "Now saving to \(Paths.abbreviate(Paths.expand($0)))" }
                                 ?? "Now saving to the Desktop")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        if ScreenshotLocation.isPicturesScreenshots(screenshotFolder) {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(.green)
                                .font(.title3)
                        } else {
                            Button("Change") {
                                ScreenshotLocation.usePicturesScreenshots()
                                screenshotFolder = ScreenshotLocation.current
                            }
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                }
            }
            .frame(width: 520)
        }
    }

    private var quickSortLine: String {
        guard let symbol = HotKeyCenter.shared.symbol else {
            return "Open Quick Sort from the menu bar. These keys work there."
        }
        return "Press \(symbol) in any app to open Quick Sort. These keys work there."
    }

    private func key(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 12, weight: .medium))
            .padding(.horizontal, 6)
            .frame(minWidth: 26, minHeight: 20)
            .background(RoundedRectangle(cornerRadius: 5, style: .continuous).fill(Color(nsColor: .controlBackgroundColor)))
            .overlay(RoundedRectangle(cornerRadius: 5, style: .continuous).strokeBorder(.separator, lineWidth: 0.5))
            .shadow(color: .black.opacity(0.08), radius: 0, y: 1)
            .gridColumnAlignment(.trailing)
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
