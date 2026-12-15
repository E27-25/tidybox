import AppKit
import Carbon.HIToolbox

/// Shortcuts offered for opening Quick Sort from any app.
/// ⌘Space belongs to Spotlight and ⌃Space switches keyboard languages, so ⌥Space is the default.
enum HotKeyPreset: String, CaseIterable, Identifiable {
    case optionSpace
    case commandSpace
    case shiftCommandSpace
    case optionCommandSpace
    case controlOptionSpace
    case off

    static let storageKey = "quickSortHotKey"
    static let fallback = HotKeyPreset.optionSpace

    var id: String { rawValue }

    static var current: HotKeyPreset {
        UserDefaults.standard.string(forKey: storageKey).flatMap(HotKeyPreset.init(rawValue:)) ?? fallback
    }

    /// How the shortcut is written in menus, e.g. "⌥Space".
    var symbol: String {
        switch self {
        case .optionSpace: return "⌥Space"
        case .commandSpace: return "⌘Space"
        case .shiftCommandSpace: return "⇧⌘Space"
        case .optionCommandSpace: return "⌥⌘Space"
        case .controlOptionSpace: return "⌃⌥Space"
        case .off: return "Off"
        }
    }

    var note: String? {
        switch self {
        case .commandSpace: return "Turn off Spotlight's ⌘Space first in System Settings › Keyboard › Keyboard Shortcuts › Spotlight."
        case .optionCommandSpace: return "Finder uses ⌥⌘Space for its search window. TidyBox takes it over while running."
        default: return nil
        }
    }

    fileprivate var carbonModifiers: UInt32 {
        switch self {
        case .optionSpace: return UInt32(optionKey)
        case .commandSpace: return UInt32(cmdKey)
        case .shiftCommandSpace: return UInt32(cmdKey | shiftKey)
        case .optionCommandSpace: return UInt32(cmdKey | optionKey)
        case .controlOptionSpace: return UInt32(controlKey | optionKey)
        case .off: return 0
        }
    }
}

/// A system-wide shortcut through the Carbon hot key API, which needs no Accessibility permission.
@MainActor
final class HotKeyCenter {
    static let shared = HotKeyCenter()

    var action: (@MainActor () -> Void)?
    private(set) var isRegistered = false
    private var hotKey: EventHotKeyRef?
    private var handler: EventHandlerRef?

    func register(_ preset: HotKeyPreset = .current) {
        unregister()
        guard preset != .off else { return }
        if handler == nil {
            var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
            InstallEventHandler(GetApplicationEventTarget(), { _, _, _ in
                Task { @MainActor in HotKeyCenter.shared.action?() }
                return noErr
            }, 1, &spec, nil, &handler)
        }
        let id = EventHotKeyID(signature: OSType(0x5442_4F58), id: 1) // "TBOX"
        let status = RegisterEventHotKey(UInt32(kVK_Space), preset.carbonModifiers, id,
                                         GetApplicationEventTarget(), 0, &hotKey)
        isRegistered = status == noErr
        if !isRegistered { print("Couldn't register \(preset.symbol) (status \(status))") }
    }

    func unregister() {
        if let hotKey { UnregisterEventHotKey(hotKey) }
        hotKey = nil
        isRegistered = false
    }
}
