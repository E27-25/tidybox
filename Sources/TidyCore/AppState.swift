import Foundation

public struct TidySettings: Codable, Hashable, Sendable {
    /// Folders whose top level is the inbox.
    public var watchedFolders: [String]
    /// Where things wait when you are not sure yet.
    public var toDecidePath: String
    /// Run the rules by themselves when something new arrives, and once an hour.
    public var autoRun: Bool
    /// Include exact duplicates in "Run rules".
    public var trashDuplicates: Bool
    /// 1 = Sunday … 7 = Saturday.
    public var reviewWeekday: Int
    public var reviewHour: Int
    public var notifications: Bool
    /// Whether the welcome window has been finished (or skipped) once.
    public var setupCompleted: Bool

    public init(watchedFolders: [String] = ["~/Downloads", "~/Desktop"],
                toDecidePath: String = "~/Downloads/_To Decide",
                autoRun: Bool = false, trashDuplicates: Bool = true,
                reviewWeekday: Int = 6, reviewHour: Int = 17, notifications: Bool = true,
                setupCompleted: Bool = false) {
        self.watchedFolders = watchedFolders
        self.toDecidePath = toDecidePath
        self.autoRun = autoRun
        self.trashDuplicates = trashDuplicates
        self.reviewWeekday = reviewWeekday
        self.reviewHour = reviewHour
        self.notifications = notifications
        self.setupCompleted = setupCompleted
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = TidySettings()
        watchedFolders = try c.decodeIfPresent([String].self, forKey: .watchedFolders) ?? d.watchedFolders
        toDecidePath = try c.decodeIfPresent(String.self, forKey: .toDecidePath) ?? d.toDecidePath
        autoRun = try c.decodeIfPresent(Bool.self, forKey: .autoRun) ?? d.autoRun
        trashDuplicates = try c.decodeIfPresent(Bool.self, forKey: .trashDuplicates) ?? d.trashDuplicates
        reviewWeekday = try c.decodeIfPresent(Int.self, forKey: .reviewWeekday) ?? d.reviewWeekday
        reviewHour = try c.decodeIfPresent(Int.self, forKey: .reviewHour) ?? d.reviewHour
        notifications = try c.decodeIfPresent(Bool.self, forKey: .notifications) ?? d.notifications
        setupCompleted = try c.decodeIfPresent(Bool.self, forKey: .setupCompleted) ?? d.setupCompleted
    }

    public var watchedURLs: [URL] { watchedFolders.map(Paths.expand) }
    public var toDecideURL: URL { Paths.expand(toDecidePath) }
}

/// Everything TidyBox remembers, saved as one JSON file.
public struct AppState: Codable, Hashable, Sendable {
    public var buckets: [Bucket]
    public var rules: [Rule]
    public var settings: TidySettings
    public var learner: DragLearner
    public var review: ReviewTracker

    public init(buckets: [Bucket], rules: [Rule], settings: TidySettings = TidySettings(),
                learner: DragLearner = DragLearner(), review: ReviewTracker = ReviewTracker()) {
        self.buckets = buckets
        self.rules = rules
        self.settings = settings
        self.learner = learner
        self.review = review
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = AppState.defaults()
        buckets = try c.decodeIfPresent([Bucket].self, forKey: .buckets) ?? d.buckets
        rules = try c.decodeIfPresent([Rule].self, forKey: .rules) ?? d.rules
        settings = try c.decodeIfPresent(TidySettings.self, forKey: .settings) ?? d.settings
        learner = try c.decodeIfPresent(DragLearner.self, forKey: .learner) ?? d.learner
        review = try c.decodeIfPresent(ReviewTracker.self, forKey: .review) ?? d.review
    }

    /// Folder names inside the watched folders that belong to TidyBox, so they stay out of the inbox.
    public var managedFolderNames: Set<String> {
        let watched = Set(settings.watchedURLs.map { $0.standardizedFileURL.path })
        var names: Set<String> = []
        let managed = buckets.map(\.url) + [settings.toDecideURL]
        for url in managed where watched.contains(url.deletingLastPathComponent().standardizedFileURL.path) {
            names.insert(url.lastPathComponent)
        }
        return names
    }

    public static func defaults() -> AppState {
        let buckets = [
            Bucket(name: "Current work", path: "~/Documents/01 Current work", symbol: "hammer"),
            Bucket(name: "Ongoing", path: "~/Documents/02 Ongoing", symbol: "arrow.triangle.2.circlepath"),
            Bucket(name: "Reference", path: "~/Documents/03 Reference", symbol: "books.vertical"),
            Bucket(name: "Archive", path: "~/Documents/04 Archive", symbol: "archivebox"),
            Bucket(name: "Pictures", path: "~/Pictures", symbol: "photo.on.rectangle"),
            Bucket(name: "To Decide", path: "~/Downloads/_To Decide", symbol: "questionmark.folder"),
        ]
        let rules = [
            Rule(name: "Installers older than 7 days go to the Trash",
                 conditions: [.kindIs(kind: .installer), .olderThanDays(days: 7)],
                 action: .trash, origin: .builtIn),
            Rule(name: "Screenshots on the Desktop go to Pictures/Screenshots",
                 conditions: [.inFolder(path: "~/Desktop"),
                              .nameMatches(pattern: "^(Screenshot|Screen Recording|ภาพหน้าจอ|การบันทึกหน้าจอ)")],
                 action: .moveToPath(path: "~/Pictures/Screenshots"), origin: .builtIn),
            Rule(name: "Anything waiting 30 days goes to To Decide",
                 conditions: [.olderThanDays(days: 30)],
                 action: .moveToPath(path: "~/Downloads/_To Decide"), origin: .builtIn),
        ]
        return AppState(buckets: buckets, rules: rules)
    }
}

/// Loads and saves `AppState` in Application Support.
public final class StateStore {
    public let fileURL: URL

    public init(fileURL: URL) {
        self.fileURL = fileURL
    }

    public static func standard() throws -> StateStore {
        StateStore(fileURL: try Paths.supportDirectory().appendingPathComponent("state.json"))
    }

    /// Returns the saved state, or the defaults. A file that cannot be read is kept aside, never overwritten.
    public func load() -> AppState {
        guard let data = try? Data(contentsOf: fileURL) else { return .defaults() }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        if let state = try? decoder.decode(AppState.self, from: data) { return state }
        let backup = fileURL.deletingPathExtension().appendingPathExtension("unreadable-\(Int(Date().timeIntervalSince1970)).json")
        try? FileManager.default.copyItem(at: fileURL, to: backup)
        return .defaults()
    }

    public func save(_ state: AppState) throws {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try encoder.encode(state).write(to: fileURL, options: .atomic)
    }
}
