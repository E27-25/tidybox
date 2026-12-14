import Foundation
import CryptoKit

/// Finds files whose contents are byte-for-byte the same.
public enum DuplicateFinder {
    /// Groups of identical files, oldest first. Folders and empty files are ignored.
    public static func groups(_ items: [InboxItem]) -> [[InboxItem]] {
        let files = items.filter { !$0.isDirectory && $0.size > 0 }
        let sameSize = Dictionary(grouping: files, by: { $0.size }).values.filter { $0.count > 1 }
        var result: [[InboxItem]] = []
        for group in sameSize {
            var byHash: [String: [InboxItem]] = [:]
            for item in group {
                guard let h = sha256(of: item.url) else { continue }
                byHash[h, default: []].append(item)
            }
            for g in byHash.values where g.count > 1 {
                result.append(g.sorted { ($0.created, $0.name) < ($1.created, $1.name) })
            }
        }
        return result.sorted { $0[0].name < $1[0].name }
    }

    /// Keeps the oldest copy of each group and plans the rest for the Trash.
    public static func plan(_ items: [InboxItem]) -> [PlannedMove] {
        groups(items).flatMap { group in
            group.dropFirst().map {
                PlannedMove(item: $0, destination: .trash, reason: "Duplicate of \(group[0].name)")
            }
        }
    }

    public static func sha256(of url: URL) -> String? {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? handle.close() }
        var hasher = SHA256()
        do {
            // read(upToCount:) returns nil or empty data at the end of the file.
            while let chunk = try handle.read(upToCount: 1 << 20), !chunk.isEmpty {
                hasher.update(data: chunk)
            }
        } catch {
            return nil
        }
        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }
}
