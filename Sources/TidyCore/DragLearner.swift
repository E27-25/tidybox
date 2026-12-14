import Foundation

/// A drag the person made by hand: this file went into that bucket.
public struct DragEvent: Codable, Hashable, Sendable {
    public var name: String
    public var bucketID: UUID
    public var date: Date

    public init(name: String, bucketID: UUID, date: Date = Date()) {
        self.name = name
        self.bucketID = bucketID
        self.date = date
    }
}

/// "You keep putting files like this in the same place. Make it a rule?"
public struct RuleSuggestion: Identifiable, Hashable, Sendable {
    public enum Feature: Hashable, Sendable {
        case word(String)
        case fileExtension(String)

        public var key: String {
            switch self {
            case .word(let w): return "word:\(w)"
            case .fileExtension(let e): return "ext:\(e)"
            }
        }
    }

    public let feature: Feature
    public let bucketID: UUID
    public let count: Int

    public var id: String { "\(feature.key)>\(bucketID.uuidString)" }

    public func rule(bucketName: String) -> Rule {
        switch feature {
        case .word(let w):
            return Rule(name: "Names with \"\(w)\" go to \(bucketName)",
                        conditions: [.nameContains(text: w)],
                        action: .moveToBucket(id: bucketID), origin: .learned)
        case .fileExtension(let e):
            return Rule(name: ".\(e) files go to \(bucketName)",
                        conditions: [.extensionIn(extensions: [e])],
                        action: .moveToBucket(id: bucketID), origin: .learned)
        }
    }
}

/// Learns from drags and proposes rules once a pattern repeats.
public struct DragLearner: Codable, Hashable, Sendable {
    public var events: [DragEvent]
    public var dismissed: Set<String>
    /// A word must send files to the same bucket this many times.
    public var minWordCount: Int
    /// A file extension needs more evidence than a word.
    public var minExtensionCount: Int
    /// Share of that word's drags that went to the same bucket.
    public var minShare: Double
    public var maxEvents: Int

    public static let stopWords: Set<String> = [
        "the", "and", "for", "with", "copy", "final", "new", "untitled", "img", "image", "screenshot",
        "screen", "recording", "document", "file", "download", "page", "part", "draft", "version",
    ]

    public init(events: [DragEvent] = [], dismissed: Set<String> = [], minWordCount: Int = 3,
                minExtensionCount: Int = 5, minShare: Double = 0.8, maxEvents: Int = 1_000) {
        self.events = events
        self.dismissed = dismissed
        self.minWordCount = minWordCount
        self.minExtensionCount = minExtensionCount
        self.minShare = minShare
        self.maxEvents = maxEvents
    }

    public mutating func record(name: String, bucketID: UUID, date: Date = Date()) {
        events.append(DragEvent(name: name, bucketID: bucketID, date: date))
        if events.count > maxEvents { events.removeFirst(events.count - maxEvents) }
    }

    public mutating func dismiss(_ suggestion: RuleSuggestion) {
        dismissed.insert(suggestion.id)
    }

    /// Words in a file name that are worth learning from: 3+ characters, not only digits.
    public static func words(in name: String) -> Set<String> {
        let stem = (name as NSString).deletingPathExtension.lowercased()
        let parts = stem.components(separatedBy: CharacterSet.alphanumerics.inverted)
        return Set(parts.filter { p in
            p.count >= 3 && !stopWords.contains(p) && !p.allSatisfy(\.isNumber)
        })
    }

    public func suggestions(existing rules: [Rule], buckets: [Bucket]) -> [RuleSuggestion] {
        let bucketIDs = Set(buckets.map(\.id))
        var counts: [RuleSuggestion.Feature: [UUID: Int]] = [:]
        for e in events where bucketIDs.contains(e.bucketID) {
            for w in Self.words(in: e.name) {
                counts[.word(w), default: [:]][e.bucketID, default: 0] += 1
            }
            let ext = (e.name as NSString).pathExtension.lowercased()
            if !ext.isEmpty {
                counts[.fileExtension(ext), default: [:]][e.bucketID, default: 0] += 1
            }
        }
        var out: [RuleSuggestion] = []
        for (feature, perBucket) in counts {
            let total = perBucket.values.reduce(0, +)
            guard let best = perBucket.max(by: { $0.value < $1.value }) else { continue }
            let bucket = best.key
            let n = best.value
            let needed: Int
            if case .fileExtension = feature { needed = minExtensionCount } else { needed = minWordCount }
            guard n >= needed, Double(n) / Double(total) >= minShare else { continue }
            let s = RuleSuggestion(feature: feature, bucketID: bucket, count: n)
            guard !dismissed.contains(s.id), !Self.isCovered(s, by: rules) else { continue }
            out.append(s)
        }
        return out.sorted { ($0.count, $0.id) > ($1.count, $1.id) }
    }

    static func isCovered(_ s: RuleSuggestion, by rules: [Rule]) -> Bool {
        rules.contains { rule in
            guard case .moveToBucket(let id) = rule.action, id == s.bucketID else { return false }
            return rule.conditions.contains { c in
                switch (s.feature, c) {
                case (.word(let w), .nameContains(let t)): return t.lowercased() == w
                case (.fileExtension(let e), .extensionIn(let list)): return list.map { $0.lowercased() }.contains(e)
                default: return false
                }
            }
        }
    }
}
