import AppKit
import Carbon.HIToolbox
import SwiftUI
import TidyCore

/// The system-wide Quick Sort shortcut, through the Carbon hot key API (no Accessibility permission needed).
/// ⌘Space belongs to Spotlight and ⌃Space switches keyboard languages, so ⌥Space is the default.
@MainActor
final class HotKeyCenter: ObservableObject {
    static let shared = HotKeyCenter()
    static let storageKey = "quickSortShortcut"
    /// The setting from before the recorder existed (a preset name such as "optionSpace").
    private static let legacyKey = "quickSortHotKey"

    var action: (@MainActor () -> Void)?
    /// The shortcut in use; `nil` when it's turned off.
    @Published private(set) var shortcut: Shortcut?
    private(set) var isRegistered = false
    /// True when macOS refused the shortcut, usually because another app has it.
    @Published private(set) var conflict = false
    private var hotKey: EventHotKeyRef?
    private var handler: EventHandlerRef?

    init() {
        let defaults = UserDefaults.standard
        if defaults.object(forKey: Self.storageKey) == nil,
           let old = defaults.string(forKey: Self.legacyKey), let migrated = Shortcut.fromPreset(old) {
            defaults.set(Shortcut.encode(migrated), forKey: Self.storageKey)
        }
        shortcut = Shortcut.decode(defaults.data(forKey: Self.storageKey))
    }

    /// "⌥Space", or nil when Quick Sort has no shortcut.
    var symbol: String? { shortcut?.symbol }

    /// Saves a new shortcut (nil turns it off) and registers it straight away.
    func set(_ new: Shortcut?) {
        shortcut = new
        UserDefaults.standard.set(Shortcut.encode(new), forKey: Self.storageKey)
        register()
    }

    func register() {
        unregister()
        conflict = false
        guard let shortcut else { return }
        if handler == nil {
            var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
            InstallEventHandler(GetApplicationEventTarget(), { _, _, _ in
                Task { @MainActor in HotKeyCenter.shared.action?() }
                return noErr
            }, 1, &spec, nil, &handler)
        }
        let id = EventHotKeyID(signature: OSType(0x5442_4F58), id: 1) // "TBOX"
        let status = RegisterEventHotKey(UInt32(shortcut.keyCode), Self.carbonModifiers(shortcut.modifiers), id,
                                         GetApplicationEventTarget(), 0, &hotKey)
        isRegistered = status == noErr
        conflict = !isRegistered
        if !isRegistered { print("Couldn't register \(shortcut.symbol) (status \(status))") }
    }

    /// Lets the recorder see keys that are currently a hot key.
    func pause() { unregister() }

    func unregister() {
        if let hotKey { UnregisterEventHotKey(hotKey) }
        hotKey = nil
        isRegistered = false
    }

    private static func carbonModifiers(_ m: Shortcut.Modifiers) -> UInt32 {
        var flags = 0
        if m.contains(.command) { flags |= cmdKey }
        if m.contains(.option) { flags |= optionKey }
        if m.contains(.control) { flags |= controlKey }
        if m.contains(.shift) { flags |= shiftKey }
        return UInt32(flags)
    }

    /// Turns a key press into a shortcut, naming the key as the current keyboard layout does.
    static func shortcut(from event: NSEvent) -> Shortcut {
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        var m: Shortcut.Modifiers = []
        if flags.contains(.command) { m.insert(.command) }
        if flags.contains(.option) { m.insert(.option) }
        if flags.contains(.control) { m.insert(.control) }
        if flags.contains(.shift) { m.insert(.shift) }
        return Shortcut(keyCode: event.keyCode, key: keyName(event), modifiers: m)
    }

    private static func keyName(_ event: NSEvent) -> String {
        let named: [Int: String] = [
            kVK_Space: "Space", kVK_Return: "↩", kVK_Tab: "⇥", kVK_Delete: "⌫", kVK_ForwardDelete: "⌦",
            kVK_Escape: "⎋", kVK_LeftArrow: "←", kVK_RightArrow: "→", kVK_UpArrow: "↑", kVK_DownArrow: "↓",
            kVK_Home: "↖", kVK_End: "↘", kVK_PageUp: "⇞", kVK_PageDown: "⇟",
            kVK_F1: "F1", kVK_F2: "F2", kVK_F3: "F3", kVK_F4: "F4", kVK_F5: "F5", kVK_F6: "F6",
            kVK_F7: "F7", kVK_F8: "F8", kVK_F9: "F9", kVK_F10: "F10", kVK_F11: "F11", kVK_F12: "F12",
        ]
        if let name = named[Int(event.keyCode)] { return name }
        // Ignoring modifiers keeps ⌥K from being written as "˚". A Thai layout gives Thai letters,
        // so fall back to the US key name for anything that isn't plain ASCII.
        let chars = (event.charactersIgnoringModifiers ?? "").uppercased()
        if let c = chars.unicodeScalars.first, chars.count == 1, c.isASCII, c.value > 32 { return chars }
        return usKeyNames[Int(event.keyCode)] ?? "Key \(event.keyCode)"
    }

    private static let usKeyNames: [Int: String] = [
        kVK_ANSI_A: "A", kVK_ANSI_B: "B", kVK_ANSI_C: "C", kVK_ANSI_D: "D", kVK_ANSI_E: "E", kVK_ANSI_F: "F",
        kVK_ANSI_G: "G", kVK_ANSI_H: "H", kVK_ANSI_I: "I", kVK_ANSI_J: "J", kVK_ANSI_K: "K", kVK_ANSI_L: "L",
        kVK_ANSI_M: "M", kVK_ANSI_N: "N", kVK_ANSI_O: "O", kVK_ANSI_P: "P", kVK_ANSI_Q: "Q", kVK_ANSI_R: "R",
        kVK_ANSI_S: "S", kVK_ANSI_T: "T", kVK_ANSI_U: "U", kVK_ANSI_V: "V", kVK_ANSI_W: "W", kVK_ANSI_X: "X",
        kVK_ANSI_Y: "Y", kVK_ANSI_Z: "Z", kVK_ANSI_0: "0", kVK_ANSI_1: "1", kVK_ANSI_2: "2", kVK_ANSI_3: "3",
        kVK_ANSI_4: "4", kVK_ANSI_5: "5", kVK_ANSI_6: "6", kVK_ANSI_7: "7", kVK_ANSI_8: "8", kVK_ANSI_9: "9",
        kVK_ANSI_Minus: "-", kVK_ANSI_Equal: "=", kVK_ANSI_LeftBracket: "[", kVK_ANSI_RightBracket: "]",
        kVK_ANSI_Semicolon: ";", kVK_ANSI_Quote: "'", kVK_ANSI_Comma: ",", kVK_ANSI_Period: ".",
        kVK_ANSI_Slash: "/", kVK_ANSI_Backslash: "\\", kVK_ANSI_Grave: "`",
    ]
}

extension Shortcut.Problem {
    var message: String {
        switch self {
        case .needsModifier: return "Use ⌘, ⌥ or ⌃ with the key, so it doesn't fire while you type."
        case .inputSources: return "macOS uses this to switch keyboard languages (Thai ⇄ English). Choose another."
        case .spotlight: return "Turn off Spotlight's ⌘Space first: System Settings › Keyboard › Keyboard Shortcuts › Spotlight."
        case .finderSearch: return "Finder uses this for its search window. TidyBox takes it over while running."
        }
    }
}

/// A click-to-record shortcut field, like the ones in System Settings › Keyboard.
/// Click it, press the new shortcut; esc cancels, ⌫ turns the shortcut off.
struct ShortcutRecorder: View {
    @ObservedObject var center = HotKeyCenter.shared
    @State private var recording = false
    @State private var monitor: Any?
    @State private var rejected: Shortcut.Problem?

    var body: some View {
        VStack(alignment: .trailing, spacing: 4) {
            HStack(spacing: 6) {
                Button(action: toggleRecording) {
                    Text(label)
                        .font(.body.monospaced())
                        .foregroundStyle(recording || center.shortcut == nil ? Color.secondary : Color.primary)
                        .frame(minWidth: 110)
                }
                .help(recording ? "Press the new shortcut. esc cancels, ⌫ turns it off." : "Click to record a new shortcut")
                if center.shortcut != Shortcut.optionSpace && !recording {
                    Button("Reset") { center.set(.optionSpace) }
                        .help("Go back to ⌥Space")
                }
            }
            if let problem = rejected ?? center.shortcut?.problem {
                Text(problem.message)
                    .font(.caption)
                    .foregroundStyle(problem.isBlocking ? Color.red : Color.secondary)
                    .multilineTextAlignment(.trailing)
                    .fixedSize(horizontal: false, vertical: true)
            } else if center.conflict && !recording {
                Text("Another app is using this shortcut. Choose another.")
                    .font(.caption)
                    .foregroundStyle(.red)
            }
        }
        .onDisappear(perform: stop)
    }

    private var label: String {
        if recording { return "Type Shortcut…" }
        return center.symbol ?? "None"
    }

    private func toggleRecording() {
        recording ? stop() : start()
    }

    private func start() {
        rejected = nil
        recording = true
        center.pause()
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            MainActor.assumeIsolated { record(event) }
            return nil
        }
    }

    private func record(_ event: NSEvent) {
        let flags = event.modifierFlags.intersection([.command, .option, .control, .shift])
        if flags.isEmpty && Int(event.keyCode) == kVK_Escape {
            stop()
            return
        }
        if flags.isEmpty && (Int(event.keyCode) == kVK_Delete || Int(event.keyCode) == kVK_ForwardDelete) {
            stopMonitor()
            center.set(nil)
            return
        }
        let new = HotKeyCenter.shortcut(from: event)
        if let problem = new.problem, problem.isBlocking {
            rejected = problem
            NSSound.beep()
            return
        }
        stopMonitor()
        center.set(new)
    }

    /// Stops recording and puts the saved shortcut back.
    private func stop() {
        guard recording else { return }
        stopMonitor()
        center.register()
    }

    private func stopMonitor() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        recording = false
        rejected = nil
    }
}
