import Foundation
import TidyCore

/// Sample files for trying TidyBox without touching your own folders, and for screenshots.
enum DemoData {
    static func make(now: Date = Date()) -> (root: URL, state: AppState) {
        let fm = FileManager.default
        let root = URL(fileURLWithPath: NSTemporaryDirectory()).resolvingSymlinksInPath()
            .appendingPathComponent("TidyBoxDemo-\(UUID().uuidString.prefix(8))", isDirectory: true)
        let downloads = root.appendingPathComponent("Downloads", isDirectory: true)
        let desktop = root.appendingPathComponent("Desktop", isDirectory: true)
        let documents = root.appendingPathComponent("Documents", isDirectory: true)
        let toDecide = downloads.appendingPathComponent("_To Decide", isDirectory: true)
        for dir in [downloads, desktop, toDecide] {
            try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        }

        var seed: UInt8 = 1
        func put(_ dir: URL, _ name: String, kb: Int, days: Double, content: Data? = nil) {
            let url = dir.appendingPathComponent(name)
            if name.hasSuffix("/") {
                try? fm.createDirectory(at: url, withIntermediateDirectories: true)
                try? Data("notes".utf8).write(to: url.appendingPathComponent("README.md"))
            } else {
                seed &+= 37
                let body = content ?? (Data(name.utf8) + Data(repeating: seed, count: kb * 1_024))
                try? body.write(to: url)
            }
            let date = now.addingTimeInterval(-days * 86_400 - 600)
            try? fm.setAttributes([.creationDate: date, .modificationDate: date], ofItemAtPath: url.path)
        }

        let receipt = Data("receipt".utf8) + Data(repeating: 7, count: 180 * 1_024)
        put(downloads, "thesis_draft_v3.docx", kb: 840, days: 0)
        put(downloads, "invoice-2026-12.pdf", kb: 96, days: 1)
        put(downloads, "receipt_apple (1).pdf", kb: 0, days: 1, content: receipt)
        put(downloads, "lecture-07-notes.pdf", kb: 2_300, days: 2)
        put(downloads, "dataset_train.csv", kb: 5_100, days: 3)
        put(downloads, "project-notes/", kb: 0, days: 4)
        put(downloads, "receipt_apple.pdf", kb: 0, days: 5, content: receipt)
        put(downloads, "IMG_2041.HEIC", kb: 3_200, days: 6)
        put(downloads, "slides_final.key", kb: 7_800, days: 8)
        put(downloads, "Figma-124.5.dmg", kb: 9_000, days: 10)
        put(downloads, "trip-photos.zip", kb: 12_000, days: 45)
        put(downloads, "podcast_ep12.mp3", kb: 6_400, days: 52)
        put(desktop, "Screenshot 2026-12-14 at 10.02.11.png", kb: 410, days: 0)
        put(desktop, "todo.txt", kb: 2, days: 3)
        put(toDecide, "old-resume.pdf", kb: 120, days: 40)
        put(toDecide, "conference-poster.png", kb: 2_600, days: 35)
        put(toDecide, "random-notes.md", kb: 4, days: 33)

        let finance = Bucket(name: "Finance", path: documents.appendingPathComponent("Finance").path, symbol: "banknote")
        let buckets = [
            Bucket(name: "Projects", path: documents.appendingPathComponent("Projects").path, symbol: "hammer"),
            Bucket(name: "Study", path: documents.appendingPathComponent("Study").path, symbol: "graduationcap"),
            finance,
            Bucket(name: "Reference", path: documents.appendingPathComponent("Reference").path, symbol: "books.vertical"),
            Bucket(name: "Archive", path: documents.appendingPathComponent("Archive").path, symbol: "archivebox"),
            Bucket(name: "Pictures", path: root.appendingPathComponent("Pictures").path, symbol: "photo.on.rectangle"),
            Bucket(name: "To Decide", path: toDecide.path, symbol: "questionmark.folder"),
        ]
        let rules = [
            Rule(name: "Installers older than 7 days go to the Trash",
                 conditions: [.kindIs(kind: .installer), .olderThanDays(days: 7)],
                 action: .trash, origin: .builtIn),
            Rule(name: "Screenshots on the Desktop go to Pictures/Screenshots",
                 conditions: [.inFolder(path: desktop.path), .nameMatches(pattern: "^(Screenshot|Screen Recording)")],
                 action: .moveToPath(path: root.appendingPathComponent("Pictures/Screenshots").path), origin: .builtIn),
            Rule(name: "Anything waiting 30 days goes to To Decide",
                 conditions: [.olderThanDays(days: 30)],
                 action: .moveToPath(path: toDecide.path), origin: .builtIn),
        ]
        let settings = TidySettings(watchedFolders: [downloads.path, desktop.path], toDecidePath: toDecide.path,
                                    autoRun: false, trashDuplicates: true,
                                    reviewWeekday: Calendar.current.component(.weekday, from: now),
                                    reviewHour: 17, notifications: false)
        var learner = DragLearner()
        for month in ["09", "10", "11"] {
            learner.record(name: "invoice-2026-\(month).pdf", bucketID: finance.id, date: now)
        }
        var review = ReviewTracker(weekday: settings.reviewWeekday)
        for weeksAgo in 1...3 {
            review.record(date: now.addingTimeInterval(-Double(weeksAgo) * 7 * 86_400), itemsBefore: 12, itemsAfter: 0)
        }
        return (root, AppState(buckets: buckets, rules: rules, settings: settings, learner: learner, review: review))
    }
}
