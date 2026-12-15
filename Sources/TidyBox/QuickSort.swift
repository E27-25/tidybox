import AppKit
import Carbon.HIToolbox
import SwiftUI
import TidyCore

/// What the Quick Sort overlay is showing.
@MainActor
final class QuickSortState: ObservableObject {
    enum Scope: String, CaseIterable {
        case inbox = "Inbox"
        case toDecide = "To Decide"
    }

    @Published var query = ""
    @Published var scope: Scope = .inbox
    @Published var selectedID: InboxItem.ID?
    @Published var quickLook: URL?
    /// Changes each time the overlay opens, so the search field takes focus again.
    @Published var openCount = 0

    func items(in model: AppModel) -> [InboxItem] {
        let base = scope == .inbox ? model.inbox : model.toDecide
        let q = query.trimmingCharacters(in: .whitespaces)
        return base
            .filter { q.isEmpty || $0.name.localizedCaseInsensitiveContains(q) }
            .sorted { $0.created > $1.created }
    }

    func selected(in model: AppModel) -> InboxItem? {
        let list = items(in: model)
        return list.first { $0.id == selectedID } ?? list.first
    }
}

/// A Spotlight-style floating panel: it can take keyboard focus without bringing the whole app forward.
final class QuickSortPanel: NSPanel {
    var onResignKey: (() -> Void)?

    init(size: CGSize) {
        super.init(contentRect: NSRect(origin: .zero, size: size),
                   styleMask: [.borderless, .nonactivatingPanel, .fullSizeContentView],
                   backing: .buffered, defer: false)
        isFloatingPanel = true
        level = .floating
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        isMovableByWindowBackground = true
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    override func resignKey() {
        super.resignKey()
        onResignKey?()
    }
}

/// Opens and closes the overlay and turns key presses into actions.
@MainActor
final class QuickSortController {
    static let shared = QuickSortController()
    static let size = CGSize(width: 780, height: 470)

    let state = QuickSortState()
    private var panel: QuickSortPanel?
    private var monitor: Any?
    private weak var model: AppModel?

    var isVisible: Bool { panel?.isVisible == true }

    func attach(_ model: AppModel) {
        self.model = model
    }

    func toggle() {
        isVisible ? close() : show()
    }

    /// Shows the overlay in the upper middle of the screen with the mouse, like Spotlight.
    /// `center` places it somewhere else (used for screenshots).
    func show(center: NSPoint? = nil) {
        guard let model else { return }
        let panel = self.panel ?? makePanel(model)
        model.refresh()
        state.query = ""
        state.selectedID = state.items(in: model).first?.id
        state.openCount += 1

        let size = panel.frame.size
        if let center {
            panel.setFrameOrigin(NSPoint(x: center.x - size.width / 2, y: center.y - size.height / 2))
        } else {
            let mouse = NSEvent.mouseLocation
            let screen = NSScreen.screens.first { $0.frame.contains(mouse) } ?? NSScreen.main
            let area = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
            panel.setFrameOrigin(NSPoint(x: area.midX - size.width / 2,
                                         y: area.minY + area.height * 0.62 - size.height / 2))
        }
        panel.makeKeyAndOrderFront(nil)
        panel.invalidateShadow()
        installMonitor()
    }

    func close() {
        removeMonitor()
        state.quickLook = nil
        panel?.orderOut(nil)
    }

    private func makePanel(_ model: AppModel) -> QuickSortPanel {
        let panel = QuickSortPanel(size: Self.size)
        let host = NSHostingView(rootView: QuickSortView(model: model, state: state, controller: self))
        host.frame = NSRect(origin: .zero, size: Self.size)
        host.autoresizingMask = [.width, .height]
        panel.contentView = Self.glass(around: host, cornerRadius: 26)
        panel.onResignKey = { [weak self] in
            Task { @MainActor in
                guard let self, self.state.quickLook == nil else { return }
                self.close()
            }
        }
        self.panel = panel
        return panel
    }

    /// Liquid Glass on macOS 26; a blurred material before that.
    private static func glass(around content: NSView, cornerRadius: CGFloat) -> NSView {
        #if compiler(>=6.2)
        if #available(macOS 26.0, *) {
            let glass = NSGlassEffectView(frame: content.frame)
            glass.cornerRadius = cornerRadius
            glass.contentView = content
            return glass
        }
        #endif
        let blur = NSVisualEffectView(frame: content.frame)
        blur.material = .hudWindow
        blur.blendingMode = .behindWindow
        blur.state = .active
        blur.wantsLayer = true
        blur.layer?.cornerRadius = cornerRadius
        blur.layer?.masksToBounds = true
        blur.addSubview(content)
        return blur
    }

    // MARK: - Keyboard

    private func installMonitor() {
        guard monitor == nil else { return }
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            let handled = MainActor.assumeIsolated {
                QuickSortController.shared.handle(event)
            }
            return handled ? nil : event
        }
    }

    private func removeMonitor() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
    }

    /// Returns true when the key was used. Typing still goes to the search field.
    private func handle(_ event: NSEvent) -> Bool {
        guard let panel, event.window === panel else { return false }
        let command = event.modifierFlags.contains(.command)
        switch Int(event.keyCode) {
        case kVK_DownArrow: step(1); return true
        case kVK_UpArrow: step(-1); return true
        case kVK_Return, kVK_ANSI_KeypadEnter:
            command ? open() : acceptSuggestion()
            return true
        case kVK_Escape:
            if state.quickLook != nil {
                state.quickLook = nil
            } else if !state.query.isEmpty {
                state.query = ""
            } else {
                close()
            }
            return true
        case kVK_Tab:
            switchScope()
            return true
        case kVK_Delete where command:
            trash()
            return true
        default:
            break
        }
        guard command, let key = event.charactersIgnoringModifiers?.lowercased() else { return false }
        if let n = Int(key) {
            n == 0 ? moveToDecide() : move(toDestination: n - 1)
            return true
        }
        switch key {
        case "z": model?.undo()
        case "y": toggleQuickLook()
        case "o": open()
        case "r": reveal()
        case "w": close()
        default: return false
        }
        return true
    }

    // MARK: - Actions

    var selected: InboxItem? {
        guard let model else { return nil }
        return state.selected(in: model)
    }

    func step(_ delta: Int) {
        guard let model else { return }
        let list = state.items(in: model)
        guard !list.isEmpty else { return }
        let current = list.firstIndex { $0.id == state.selectedID } ?? 0
        state.selectedID = list[min(max(current + delta, 0), list.count - 1)].id
    }

    func switchScope() {
        state.scope = state.scope == .inbox ? .toDecide : .inbox
        if let model { state.selectedID = state.items(in: model).first?.id }
    }

    func move(toDestination index: Int) {
        guard let model, model.destinations.indices.contains(index) else { return }
        let bucket = model.destinations[index]
        advance { model.move([$0], to: bucket) }
    }

    func move(_ urls: [URL], to bucket: Bucket) {
        model?.move(urls, to: bucket)
    }

    func moveToDecide() {
        guard let model else { return }
        advance { model.moveToDecide([$0]) }
    }

    func trash() {
        guard let model else { return }
        advance { model.trash([$0]) }
    }

    func acceptSuggestion() {
        guard let model, let item = selected, let move = model.suggestedMove(for: item) else {
            NSSound.beep()
            return
        }
        advance { _ in model.apply([move]) }
    }

    func open() {
        if let item = selected { model?.open(item.url) }
    }

    func reveal() {
        guard let item = selected else { return }
        close()
        model?.reveal(item.url)
    }

    func toggleQuickLook() {
        state.quickLook = state.quickLook == nil ? selected?.url : nil
    }

    /// Acts on the selected file, then selects the next one so you can keep going.
    private func advance(_ action: (URL) -> Void) {
        guard let model, let item = selected else { return }
        let list = state.items(in: model)
        let index = list.firstIndex(of: item) ?? 0
        let next = index + 1 < list.count ? list[index + 1] : (index > 0 ? list[index - 1] : nil)
        action(item.url)
        state.selectedID = next?.id
    }
}
