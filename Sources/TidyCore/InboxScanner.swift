import Foundation

/// Lists what sits at the top level of the watched folders.
/// Hidden files, downloads still in progress and TidyBox's own folders are skipped.
public struct InboxScanner: Sendable {
    public static let partialExtensions: Set<String> = ["crdownload", "download", "part", "partial", "tmp"]

    /// Folder names to leave out, for example the `_To Decide` folder inside Downloads.
    public var excludedNames: Set<String>

    public init(excludedNames: Set<String> = []) {
        self.excludedNames = excludedNames
    }

    private var fileManager: FileManager { .default }

    public func scan(_ folders: [URL]) -> [InboxItem] {
        folders.flatMap { scan(folder: $0) }
            .sorted { $0.created > $1.created }
    }

    public func scan(folder: URL) -> [InboxItem] {
        let keys: [URLResourceKey] = [.isDirectoryKey, .fileSizeKey, .creationDateKey,
                                      .contentModificationDateKey, .isHiddenKey, .isPackageKey]
        guard let urls = try? fileManager.contentsOfDirectory(
            at: folder, includingPropertiesForKeys: keys, options: [.skipsHiddenFiles]) else {
            return []
        }
        return urls.compactMap { url in
            let name = url.lastPathComponent
            if name.hasPrefix(".") || excludedNames.contains(name) { return nil }
            if Self.partialExtensions.contains(url.pathExtension.lowercased()) { return nil }
            guard let v = try? url.resourceValues(forKeys: Set(keys)) else { return nil }
            if v.isHidden == true { return nil }
            let isDir = (v.isDirectory ?? false) && !(v.isPackage ?? false)
            let size = isDir ? folderSize(url) : Int64(v.fileSize ?? 0)
            let created = v.creationDate ?? v.contentModificationDate ?? Date()
            let modified = v.contentModificationDate ?? created
            return InboxItem(url: url, isDirectory: isDir || (v.isPackage ?? false),
                             size: size, created: created, modified: modified)
        }
    }

    /// Size of a folder, counting at most `limit` files so huge folders stay fast.
    public func folderSize(_ url: URL, limit: Int = 5_000) -> Int64 {
        guard let e = fileManager.enumerator(at: url, includingPropertiesForKeys: [.fileSizeKey],
                                             options: [.skipsHiddenFiles]) else { return 0 }
        var total: Int64 = 0
        var count = 0
        for case let f as URL in e {
            total += Int64((try? f.resourceValues(forKeys: [.fileSizeKey]))?.fileSize ?? 0)
            count += 1
            if count >= limit { break }
        }
        return total
    }
}
