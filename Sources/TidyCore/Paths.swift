import Foundation

public enum Paths {
    /// Expands a leading `~` and returns a file URL.
    public static func expand(_ path: String) -> URL {
        URL(fileURLWithPath: (path as NSString).expandingTildeInPath).standardizedFileURL
    }

    /// Path to save in settings: `~/…` under the real home folder, otherwise absolute.
    public static func storagePath(_ url: URL) -> String {
        (url.standardizedFileURL.path as NSString).abbreviatingWithTildeInPath
    }

    /// In demo mode, paths under this folder are shown as if it were the home folder.
    public static var displayRoot: URL?

    /// Shortens a path under the home folder to `~/…` for display.
    public static func abbreviate(_ url: URL) -> String {
        let path = url.standardizedFileURL.path
        if let root = displayRoot?.standardizedFileURL.path, path.hasPrefix(root + "/") {
            return "~" + path.dropFirst(root.count)
        }
        return (path as NSString).abbreviatingWithTildeInPath
    }

    public static var home: URL { FileManager.default.homeDirectoryForCurrentUser }
    public static var downloads: URL { home.appendingPathComponent("Downloads", isDirectory: true) }
    public static var desktop: URL { home.appendingPathComponent("Desktop", isDirectory: true) }

    /// `~/Library/Application Support/TidyBox`, created on first use.
    public static func supportDirectory(fileManager: FileManager = .default) throws -> URL {
        let base = try fileManager.url(for: .applicationSupportDirectory, in: .userDomainMask,
                                       appropriateFor: nil, create: true)
        let dir = base.appendingPathComponent("TidyBox", isDirectory: true)
        try fileManager.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    /// Returns `dir/name`, or `dir/name 2`, `dir/name 3`… if that is taken (Finder style).
    public static func freeDestination(for name: String, in dir: URL,
                                       fileManager: FileManager = .default) -> URL {
        let first = dir.appendingPathComponent(name)
        if !fileManager.fileExists(atPath: first.path) { return first }
        let ext = (name as NSString).pathExtension
        let stem = (name as NSString).deletingPathExtension
        var n = 2
        while true {
            let candidate = ext.isEmpty ? "\(stem) \(n)" : "\(stem) \(n).\(ext)"
            let url = dir.appendingPathComponent(candidate)
            if !fileManager.fileExists(atPath: url.path) { return url }
            n += 1
        }
    }
}
