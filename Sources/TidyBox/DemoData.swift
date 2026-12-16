import AppKit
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
        put(desktop, "Screenshot 2026-12-14 at 10.02.11.png", kb: 410, days: 0, content: samplePNG())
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
                                    reviewHour: 17, notifications: false,
                                    setupCompleted: !CommandLine.arguments.contains("--setup"))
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

    /// A small picture of a window, so the sample screenshot has a real Quick Look thumbnail.
    static func samplePNG() -> Data? {
        let w = 1440, h = 900
        guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: w, pixelsHigh: h,
                                         bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                         colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0),
              let context = NSGraphicsContext(bitmapImageRep: rep) else { return nil }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = context
        let background = NSGradient(colors: [NSColor(calibratedRed: 0.20, green: 0.32, blue: 0.58, alpha: 1),
                                             NSColor(calibratedRed: 0.52, green: 0.40, blue: 0.68, alpha: 1)])
        background?.draw(in: NSRect(x: 0, y: 0, width: w, height: h), angle: 35)

        let window = NSBezierPath(roundedRect: NSRect(x: 220, y: 150, width: 1000, height: 620), xRadius: 20, yRadius: 20)
        NSColor.white.setFill()
        window.fill()
        NSGraphicsContext.saveGraphicsState()
        window.addClip()
        NSColor(calibratedWhite: 0.94, alpha: 1).setFill()
        NSBezierPath(rect: NSRect(x: 220, y: 150, width: 240, height: 620)).fill()
        NSColor(calibratedWhite: 0.86, alpha: 1).setFill()
        for i in 0..<7 {
            NSBezierPath(roundedRect: NSRect(x: 250, y: 640 - i * 44, width: 150 - (i % 3) * 30, height: 16),
                         xRadius: 8, yRadius: 8).fill()
            NSBezierPath(roundedRect: NSRect(x: 500, y: 640 - i * 60, width: 620 - (i % 3) * 140, height: 22),
                         xRadius: 11, yRadius: 11).fill()
        }
        NSColor(calibratedRed: 0.25, green: 0.47, blue: 0.95, alpha: 1).setFill()
        NSBezierPath(roundedRect: NSRect(x: 500, y: 190, width: 160, height: 40), xRadius: 10, yRadius: 10).fill()
        NSGraphicsContext.restoreGraphicsState()
        for (i, color) in [NSColor.systemRed, NSColor.systemYellow, NSColor.systemGreen].enumerated() {
            color.setFill()
            NSBezierPath(ovalIn: NSRect(x: 246 + i * 26, y: 732, width: 16, height: 16)).fill()
        }
        NSGraphicsContext.restoreGraphicsState()
        return rep.representation(using: .png, properties: [:])
    }
}
