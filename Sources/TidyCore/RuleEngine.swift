import Foundation

/// Works out what the rules would do. It never touches the disk:
/// the result is a preview that `FileMover.apply` carries out.
public struct RuleEngine: Sendable {
    public var rules: [Rule]
    public var buckets: [Bucket]
    public var now: Date

    public init(rules: [Rule], buckets: [Bucket], now: Date = Date()) {
        self.rules = rules
        self.buckets = buckets
        self.now = now
    }

    /// The first enabled rule that matches an item decides where it goes.
    public func plan(for items: [InboxItem]) -> [PlannedMove] {
        items.compactMap { item in
            for rule in rules where rule.enabled && matches(rule, item) {
                guard let dest = destination(for: rule.action) else { continue }
                if case .folder(let dir) = dest,
                   dir.standardizedFileURL.path == item.sourceFolder.standardizedFileURL.path {
                    continue
                }
                return PlannedMove(item: item, destination: dest, reason: rule.name)
            }
            return nil
        }
    }

    public func matches(_ rule: Rule, _ item: InboxItem) -> Bool {
        !rule.conditions.isEmpty && rule.conditions.allSatisfy { holds($0, item) }
    }

    public func holds(_ condition: Condition, _ item: InboxItem) -> Bool {
        switch condition {
        case .extensionIn(let exts):
            let e = item.url.pathExtension.lowercased()
            return exts.contains { $0.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: ".")) == e }
        case .kindIs(let kind):
            return item.kind == kind
        case .nameContains(let text):
            return item.name.range(of: text, options: [.caseInsensitive, .diacriticInsensitive]) != nil
        case .nameMatches(let pattern):
            guard let re = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { return false }
            let range = NSRange(item.name.startIndex..., in: item.name)
            return re.firstMatch(in: item.name, range: range) != nil
        case .olderThanDays(let days):
            return item.ageDays(now: now) >= days
        case .inFolder(let path):
            return Paths.expand(path).path == item.sourceFolder.standardizedFileURL.path
        case .isFolder(let value):
            return item.isDirectory == value
        }
    }

    public func destination(for action: RuleAction) -> PlannedMove.Destination? {
        switch action {
        case .trash:
            return .trash
        case .moveToPath(let path):
            return .folder(Paths.expand(path))
        case .moveToBucket(let id):
            guard let b = buckets.first(where: { $0.id == id }) else { return nil }
            return .folder(b.url)
        }
    }
}
