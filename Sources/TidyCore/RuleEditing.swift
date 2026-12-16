import Foundation

/// Helpers for editing rules by hand: what each condition is about, sensible starting values,
/// and what's wrong with an unfinished rule.
extension Condition {
    /// The part of a file a condition looks at; the editor shows one row per condition.
    public enum Field: String, CaseIterable, Identifiable, Sendable {
        case kind, fileExtension, nameContains, nameMatches, age, folder, itemType

        public var id: String { rawValue }

        public var title: String {
            switch self {
            case .kind: return "Kind"
            case .fileExtension: return "File extension"
            case .nameContains: return "Name contains"
            case .nameMatches: return "Name matches pattern"
            case .age: return "Waiting for"
            case .folder: return "Location"
            case .itemType: return "Item is"
            }
        }
    }

    public var field: Field {
        switch self {
        case .kindIs: return .kind
        case .extensionIn: return .fileExtension
        case .nameContains: return .nameContains
        case .nameMatches: return .nameMatches
        case .olderThanDays: return .age
        case .inFolder: return .folder
        case .isFolder: return .itemType
        }
    }

    /// A starting value when the user picks a field. `folder` is the first watched folder.
    public static func starting(_ field: Field, folder: String) -> Condition {
        switch field {
        case .kind: return .kindIs(kind: .document)
        case .fileExtension: return .extensionIn(extensions: [])
        case .nameContains: return .nameContains(text: "")
        case .nameMatches: return .nameMatches(pattern: "")
        case .age: return .olderThanDays(days: 7)
        case .folder: return .inFolder(path: folder)
        case .itemType: return .isFolder(value: false)
        }
    }

    /// Why the condition can't be saved yet, or nil when it's fine.
    public var problem: String? {
        switch self {
        case .extensionIn(let e):
            return e.isEmpty ? "Type at least one file extension, such as pdf." : nil
        case .nameContains(let t):
            return t.trimmingCharacters(in: .whitespaces).isEmpty ? "Type the text the name should contain." : nil
        case .nameMatches(let p):
            if p.isEmpty { return "Type a pattern, such as ^IMG_." }
            return (try? NSRegularExpression(pattern: p)) == nil ? "That pattern isn't a valid regular expression." : nil
        case .olderThanDays(let d):
            return d < 0 ? "Days can't be negative." : nil
        case .inFolder(let p):
            return p.isEmpty ? "Choose a folder." : nil
        case .kindIs, .isFolder:
            return nil
        }
    }

    /// "pdf, .DOCX  key" → ["pdf", "docx", "key"]
    public static func parseExtensions(_ text: String) -> [String] {
        var seen: Set<String> = []
        return text.split(whereSeparator: { $0 == "," || $0 == " " || $0 == ";" })
            .map { $0.trimmingCharacters(in: CharacterSet(charactersIn: ". ")).lowercased() }
            .filter { !$0.isEmpty && seen.insert($0).inserted }
    }
}

extension Rule {
    /// The first reason the rule can't be saved, or nil.
    public var problem: String? {
        if name.trimmingCharacters(in: .whitespaces).isEmpty { return "Give the rule a name." }
        if conditions.isEmpty { return "Add at least one condition." }
        return conditions.lazy.compactMap(\.problem).first
    }
}

extension RuleEngine {
    /// The items one rule would pick up on its own (whether or not it's enabled or first), for a live preview.
    public func matching(_ rule: Rule, in items: [InboxItem]) -> [InboxItem] {
        items.filter { matches(rule, $0) }
    }
}
