import Foundation

/// Broad file type, worked out from the file extension.
public enum FileKind: String, Codable, CaseIterable, Sendable {
    case image, document, archive, video, audio, installer, code, folder, other

    static let table: [String: FileKind] = {
        var t: [String: FileKind] = [:]
        let groups: [(FileKind, String)] = [
            (.image, "jpg jpeg png gif heic heif webp svg bmp tif tiff dng ico avif raw"),
            (.document, "pdf doc docx xls xlsx csv ppt pptx key pages numbers txt md rtf odt ods odp tex bib epub"),
            (.archive, "zip rar 7z tar gz tgz bz2 xz"),
            (.video, "mp4 mov mkv avi webm m4v wmv"),
            (.audio, "mp3 wav m4a aac flac ogg opus aiff"),
            (.installer, "dmg pkg mpkg exe msi apk iso"),
            (.code, "py ipynb js ts swift json yaml yml html htm css sh rb go rs java c cpp h ino sql"),
        ]
        for (kind, exts) in groups {
            for e in exts.split(separator: " ") { t[String(e)] = kind }
        }
        return t
    }()

    public static func of(_ url: URL, isDirectory: Bool) -> FileKind {
        if url.pathExtension.lowercased() == "app" { return .installer }
        if isDirectory { return .folder }
        return table[url.pathExtension.lowercased()] ?? .other
    }

    public var symbol: String {
        switch self {
        case .image: return "photo"
        case .document: return "doc.text"
        case .archive: return "archivebox"
        case .video: return "film"
        case .audio: return "waveform"
        case .installer: return "shippingbox"
        case .code: return "chevron.left.forwardslash.chevron.right"
        case .folder: return "folder"
        case .other: return "doc"
        }
    }
}

/// A destination folder that items can be dragged into.
public struct Bucket: Codable, Identifiable, Hashable, Sendable {
    public var id: UUID
    public var name: String
    /// Absolute path or a path starting with `~`.
    public var path: String
    /// SF Symbol name.
    public var symbol: String

    public init(id: UUID = UUID(), name: String, path: String, symbol: String = "folder") {
        self.id = id
        self.name = name
        self.path = path
        self.symbol = symbol
    }

    public var url: URL { Paths.expand(path) }
}

/// One file or folder sitting in a watched folder (the "inbox").
public struct InboxItem: Identifiable, Hashable, Sendable {
    public let url: URL
    public let isDirectory: Bool
    public let size: Int64
    public let created: Date
    public let modified: Date
    public let kind: FileKind

    public var id: String { url.path }
    public var name: String { url.lastPathComponent }
    public var sourceFolder: URL { url.deletingLastPathComponent() }

    public init(url: URL, isDirectory: Bool, size: Int64, created: Date, modified: Date) {
        self.url = url
        self.isDirectory = isDirectory
        self.size = size
        self.created = created
        self.modified = modified
        self.kind = FileKind.of(url, isDirectory: isDirectory)
    }

    /// Whole days since the item arrived on this Mac.
    public func ageDays(now: Date = Date()) -> Int {
        max(0, Int(now.timeIntervalSince(created) / 86_400))
    }
}

/// A test a rule makes on an item. All conditions of a rule must hold.
public enum Condition: Codable, Hashable, Sendable {
    case extensionIn(extensions: [String])
    case kindIs(kind: FileKind)
    case nameContains(text: String)
    case nameMatches(pattern: String)
    case olderThanDays(days: Int)
    case inFolder(path: String)
    case isFolder(value: Bool)

    public var summary: String {
        switch self {
        case .extensionIn(let e): return "type is " + e.map { "." + $0 }.joined(separator: ", ")
        case .kindIs(let k): return "kind is \(k.rawValue)"
        case .nameContains(let t): return "name contains \"\(t)\""
        case .nameMatches(let p): return "name matches /\(p)/"
        case .olderThanDays(let d): return "older than \(d) days"
        case .inFolder(let p): return "in \(Paths.abbreviate(Paths.expand(p)))"
        case .isFolder(let v): return v ? "is a folder" : "is a file"
        }
    }
}

public enum RuleAction: Codable, Hashable, Sendable {
    case moveToBucket(id: UUID)
    case moveToPath(path: String)
    case trash
}

public enum RuleOrigin: String, Codable, Sendable {
    case builtIn, user, learned
}

public struct Rule: Codable, Identifiable, Hashable, Sendable {
    public var id: UUID
    public var name: String
    public var enabled: Bool
    public var conditions: [Condition]
    public var action: RuleAction
    public var origin: RuleOrigin

    public init(id: UUID = UUID(), name: String, enabled: Bool = true,
                conditions: [Condition], action: RuleAction, origin: RuleOrigin = .user) {
        self.id = id
        self.name = name
        self.enabled = enabled
        self.conditions = conditions
        self.action = action
        self.origin = origin
    }
}

/// One move a rule (or the duplicate cleaner) wants to make. Nothing happens until it is applied.
public struct PlannedMove: Identifiable, Hashable, Sendable {
    public enum Destination: Hashable, Sendable {
        case folder(URL)
        case trash
    }

    public let item: InboxItem
    public let destination: Destination
    public let reason: String

    public var id: String { item.id }

    public init(item: InboxItem, destination: Destination, reason: String) {
        self.item = item
        self.destination = destination
        self.reason = reason
    }
}
