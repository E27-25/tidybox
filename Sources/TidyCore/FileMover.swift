import Foundation

/// One step that can be undone.
public struct JournalEntry: Codable, Identifiable, Hashable, Sendable {
    public enum Kind: String, Codable, Sendable { case move, trash }

    public var id: UUID
    public var batch: UUID
    public var date: Date
    public var kind: Kind
    public var from: String
    public var to: String

    public init(id: UUID = UUID(), batch: UUID, date: Date = Date(), kind: Kind, from: String, to: String) {
        self.id = id
        self.batch = batch
        self.date = date
        self.kind = kind
        self.from = from
        self.to = to
    }
}

/// Append-only log of every move, one JSON object per line. Undo reads it back.
public final class Journal {
    public let fileURL: URL
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder

    public init(fileURL: URL) {
        self.fileURL = fileURL
        encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
    }

    public func append(_ entries: [JournalEntry]) throws {
        guard !entries.isEmpty else { return }
        var data = Data()
        for e in entries {
            data.append(try encoder.encode(e))
            data.append(0x0A)
        }
        let fm = FileManager.default
        try fm.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        if !fm.fileExists(atPath: fileURL.path) {
            try data.write(to: fileURL, options: .atomic)
            return
        }
        let handle = try FileHandle(forWritingTo: fileURL)
        defer { try? handle.close() }
        try handle.seekToEnd()
        try handle.write(contentsOf: data)
    }

    public func load() -> [JournalEntry] {
        guard let text = try? String(contentsOf: fileURL, encoding: .utf8) else { return [] }
        return text.split(separator: "\n").compactMap {
            try? decoder.decode(JournalEntry.self, from: Data($0.utf8))
        }
    }

    /// Entries of the most recent batch, in the order they happened.
    public func lastBatch() -> [JournalEntry] {
        let all = load()
        guard let last = all.last else { return [] }
        return all.filter { $0.batch == last.batch }
    }

    public func removeBatch(_ batch: UUID) throws {
        let kept = load().filter { $0.batch != batch }
        var data = Data()
        for e in kept {
            data.append(try encoder.encode(e))
            data.append(0x0A)
        }
        try data.write(to: fileURL, options: .atomic)
    }
}

public struct ApplyResult: Sendable {
    public struct Failure: Hashable, Sendable {
        public let url: URL
        public let message: String
    }

    public var batch: UUID
    public var moved: Int = 0
    public var trashed: Int = 0
    public var failures: [Failure] = []
}

/// Moves files and records every move so it can be undone. It never deletes:
/// "trash" uses the macOS Trash, where items can still be put back.
public final class FileMover {
    public let journal: Journal
    private let fm: FileManager

    public init(journal: Journal, fileManager: FileManager = .default) {
        self.journal = journal
        self.fm = fileManager
    }

    /// Moves each URL into `directory` (created if needed). Name clashes get " 2", " 3"…
    @discardableResult
    public func move(_ urls: [URL], into directory: URL, batch: UUID = UUID()) -> ApplyResult {
        var result = ApplyResult(batch: batch)
        var entries: [JournalEntry] = []
        for src in urls {
            do {
                let dest = try moveOne(src, into: directory)
                entries.append(JournalEntry(batch: batch, kind: .move, from: src.path, to: dest.path))
                result.moved += 1
            } catch {
                result.failures.append(.init(url: src, message: error.localizedDescription))
            }
        }
        record(entries, into: &result)
        return result
    }

    @discardableResult
    public func trash(_ urls: [URL], batch: UUID = UUID()) -> ApplyResult {
        var result = ApplyResult(batch: batch)
        var entries: [JournalEntry] = []
        for src in urls {
            do {
                let dest = try trashOne(src)
                entries.append(JournalEntry(batch: batch, kind: .trash, from: src.path, to: dest.path))
                result.trashed += 1
            } catch {
                result.failures.append(.init(url: src, message: error.localizedDescription))
            }
        }
        record(entries, into: &result)
        return result
    }

    /// Carries out a preview from `RuleEngine` or `DuplicateFinder` as one undoable batch.
    @discardableResult
    public func apply(_ plan: [PlannedMove], batch: UUID = UUID()) -> ApplyResult {
        var result = ApplyResult(batch: batch)
        var entries: [JournalEntry] = []
        for move in plan {
            let src = move.item.url
            do {
                switch move.destination {
                case .folder(let dir):
                    let dest = try moveOne(src, into: dir)
                    entries.append(JournalEntry(batch: batch, kind: .move, from: src.path, to: dest.path))
                    result.moved += 1
                case .trash:
                    let dest = try trashOne(src)
                    entries.append(JournalEntry(batch: batch, kind: .trash, from: src.path, to: dest.path))
                    result.trashed += 1
                }
            } catch {
                result.failures.append(.init(url: src, message: error.localizedDescription))
            }
        }
        record(entries, into: &result)
        return result
    }

    /// Puts the last batch back where it came from. Returns how many items came back.
    @discardableResult
    public func undoLastBatch() throws -> Int {
        let entries = journal.lastBatch()
        guard let batch = entries.first?.batch else { return 0 }
        var restored = 0
        for e in entries.reversed() {
            let current = URL(fileURLWithPath: e.to)
            let original = URL(fileURLWithPath: e.from)
            guard fm.fileExists(atPath: current.path) else { continue }
            let parent = original.deletingLastPathComponent()
            try? fm.createDirectory(at: parent, withIntermediateDirectories: true)
            let target = fm.fileExists(atPath: original.path)
                ? Paths.freeDestination(for: original.lastPathComponent, in: parent, fileManager: fm)
                : original
            do {
                try fm.moveItem(at: current, to: target)
                restored += 1
            } catch {
                continue
            }
        }
        try journal.removeBatch(batch)
        return restored
    }

    // MARK: - Private

    private func moveOne(_ src: URL, into dir: URL) throws -> URL {
        try fm.createDirectory(at: dir, withIntermediateDirectories: true)
        if src.deletingLastPathComponent().standardizedFileURL.path == dir.standardizedFileURL.path { return src }
        let dest = Paths.freeDestination(for: src.lastPathComponent, in: dir, fileManager: fm)
        try fm.moveItem(at: src, to: dest)
        return dest
    }

    private func trashOne(_ src: URL) throws -> URL {
        var resulting: NSURL?
        try fm.trashItem(at: src, resultingItemURL: &resulting)
        return (resulting as URL?) ?? src
    }

    private func record(_ entries: [JournalEntry], into result: inout ApplyResult) {
        do {
            try journal.append(entries)
        } catch {
            result.failures.append(.init(url: journal.fileURL, message: "Could not save undo history: \(error.localizedDescription)"))
        }
    }
}
