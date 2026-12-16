import Foundation

/// A global keyboard shortcut, such as ⌥Space, stored independently of AppKit and Carbon.
public struct Shortcut: Codable, Hashable, Sendable {
    public struct Modifiers: OptionSet, Codable, Hashable, Sendable {
        public let rawValue: Int
        public init(rawValue: Int) { self.rawValue = rawValue }

        public static let control = Modifiers(rawValue: 1 << 0)
        public static let option = Modifiers(rawValue: 1 << 1)
        public static let shift = Modifiers(rawValue: 1 << 2)
        public static let command = Modifiers(rawValue: 1 << 3)
    }

    /// Why a shortcut can't be used, or what to watch out for.
    public enum Problem: Equatable, Sendable {
        /// Needs ⌘, ⌥ or ⌃, or it would fire while typing.
        case needsModifier
        /// ⌃Space and ⌃⌥Space switch keyboard input sources (Thai ⇄ English).
        case inputSources
        /// ⌘Space opens Spotlight unless its shortcut is turned off.
        case spotlight
        /// ⌥⌘Space opens a Finder search window.
        case finderSearch

        /// Problems that stop the shortcut from being saved.
        public var isBlocking: Bool {
            switch self {
            case .needsModifier, .inputSources: return true
            case .spotlight, .finderSearch: return false
            }
        }
    }

    /// The hardware key code (kVK_… in Carbon), so the shortcut follows the key, not the letter.
    public var keyCode: UInt16
    /// How the key is written, e.g. "Space" or "K".
    public var key: String
    public var modifiers: Modifiers

    public static let spaceKeyCode: UInt16 = 49
    public static let optionSpace = Shortcut(keyCode: spaceKeyCode, key: "Space", modifiers: .option)

    public init(keyCode: UInt16, key: String, modifiers: Modifiers) {
        self.keyCode = keyCode
        self.key = key
        self.modifiers = modifiers
    }

    /// Written the way macOS menus write it: ⌃⌥⇧⌘ then the key.
    public var symbol: String {
        var s = ""
        if modifiers.contains(.control) { s += "⌃" }
        if modifiers.contains(.option) { s += "⌥" }
        if modifiers.contains(.shift) { s += "⇧" }
        if modifiers.contains(.command) { s += "⌘" }
        return s + key
    }

    public var problem: Problem? {
        if modifiers.isDisjoint(with: [.command, .option, .control]) { return .needsModifier }
        guard keyCode == Self.spaceKeyCode else { return nil }
        if modifiers == .control || modifiers == [.control, .option] { return .inputSources }
        if modifiers == .command { return .spotlight }
        if modifiers == [.command, .option] { return .finderSearch }
        return nil
    }

    /// Reads a saved shortcut. `nil` data means "never set", which gives the default.
    /// Data that can't be read also gives the default rather than turning Quick Sort off.
    public static func decode(_ data: Data?) -> Shortcut? {
        guard let data else { return .optionSpace }
        if data.isEmpty { return nil }
        return (try? JSONDecoder().decode(Shortcut.self, from: data)) ?? .optionSpace
    }

    /// Saved form; an empty value means the shortcut is turned off.
    public static func encode(_ shortcut: Shortcut?) -> Data {
        guard let shortcut else { return Data() }
        return (try? JSONEncoder().encode(shortcut)) ?? Data()
    }

    /// The shortcut the old preset setting ("optionSpace", "off"…) stood for.
    public static func fromPreset(_ name: String) -> Shortcut?? {
        let space = { (m: Modifiers) in Shortcut(keyCode: spaceKeyCode, key: "Space", modifiers: m) }
        switch name {
        case "optionSpace": return .some(space(.option))
        case "commandSpace": return .some(space(.command))
        case "shiftCommandSpace": return .some(space([.shift, .command]))
        case "optionCommandSpace": return .some(space([.option, .command]))
        case "controlOptionSpace": return .some(space([.control, .option]))
        case "off": return .some(nil)
        default: return .none
        }
    }
}
