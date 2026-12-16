import XCTest
@testable import TidyCore

final class TempDir {
    let url: URL
    init() throws {
        url = FileManager.default.temporaryDirectory
            .appendingPathComponent("tidybox-tests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    }
    deinit { try? FileManager.default.removeItem(at: url) }

    @discardableResult
    func file(_ path: String, _ text: String = "x") throws -> URL {
        let f = url.appendingPathComponent(path)
        try FileManager.default.createDirectory(at: f.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(text.utf8).write(to: f)
        return f
    }
}

func item(_ url: URL, daysOld: Int = 0, now: Date = Date(), isDirectory: Bool = false) -> InboxItem {
    let created = now.addingTimeInterval(-Double(daysOld) * 86_400 - 60)
    return InboxItem(url: url, isDirectory: isDirectory, size: 10, created: created, modified: created)
}

func where_(_ d: PlannedMove.Destination?) -> String? {
    switch d {
    case .none: return nil
    case .some(.trash): return "trash"
    case .some(.folder(let url)): return url.standardizedFileURL.path
    }
}

final class RuleEngineTests: XCTestCase {
    let now = Date()

    func testDefaultRules() {
        let state = AppState.defaults()
        let engine = RuleEngine(rules: state.rules, buckets: state.buckets, now: now)
        let downloads = Paths.expand("~/Downloads")
        let desktop = Paths.expand("~/Desktop")
        let oldDmg = item(downloads.appendingPathComponent("App.dmg"), daysOld: 10, now: now)
        let newDmg = item(downloads.appendingPathComponent("New.dmg"), daysOld: 1, now: now)
        let shot = item(desktop.appendingPathComponent("Screenshot 2569-12-14 at 10.00.00.png"), now: now)
        let thaiShot = item(desktop.appendingPathComponent("ภาพหน้าจอ 2569-12-14.png"), now: now)
        let oldPdf = item(downloads.appendingPathComponent("paper.pdf"), daysOld: 40, now: now)
        let newPdf = item(downloads.appendingPathComponent("fresh.pdf"), daysOld: 2, now: now)

        let plan = engine.plan(for: [oldDmg, newDmg, shot, thaiShot, oldPdf, newPdf])
        let byName = Dictionary(uniqueKeysWithValues: plan.map { ($0.item.name, where_($0.destination)) })
        let shots = Paths.expand("~/Pictures/Screenshots").path

        XCTAssertEqual(byName["App.dmg"], "trash")
        XCTAssertNil(byName["New.dmg"])
        XCTAssertEqual(byName["Screenshot 2569-12-14 at 10.00.00.png"], shots)
        XCTAssertEqual(byName["ภาพหน้าจอ 2569-12-14.png"], shots)
        XCTAssertEqual(byName["paper.pdf"], Paths.expand("~/Downloads/_To Decide").path)
        XCTAssertNil(byName["fresh.pdf"])
    }

    func testFirstMatchingRuleWinsAndDisabledRulesAreSkipped() {
        let b = Bucket(name: "Research", path: "/tmp/research")
        let rules = [
            Rule(name: "off", enabled: false, conditions: [.nameContains(text: "hikari")], action: .trash),
            Rule(name: "research", conditions: [.nameContains(text: "HIKARI")], action: .moveToBucket(id: b.id)),
            Rule(name: "pdf", conditions: [.extensionIn(extensions: [".PDF"])], action: .moveToPath(path: "/tmp/pdf")),
        ]
        let engine = RuleEngine(rules: rules, buckets: [b], now: now)
        let plan = engine.plan(for: [item(URL(fileURLWithPath: "/x/hikari_report.pdf"), now: now)])
        XCTAssertEqual(plan.count, 1)
        XCTAssertEqual(plan[0].reason, "research")
        XCTAssertEqual(where_(plan[0].destination), "/tmp/research")
    }

    func testNoMoveIntoTheFolderItIsAlreadyIn() {
        let rules = [Rule(name: "all", conditions: [.olderThanDays(days: 0)], action: .moveToPath(path: "/x"))]
        let plan = RuleEngine(rules: rules, buckets: [], now: now).plan(for: [item(URL(fileURLWithPath: "/x/a.txt"), now: now)])
        XCTAssertTrue(plan.isEmpty)
    }

    func testRegexAndKindAndFolderConditions() {
        let engine = RuleEngine(rules: [], buckets: [], now: now)
        let i = item(URL(fileURLWithPath: "/data/Lab-7A.ipynb"), now: now)
        XCTAssertTrue(engine.holds(.nameMatches(pattern: "^lab-\\d"), i))
        XCTAssertTrue(engine.holds(.kindIs(kind: .code), i))
        XCTAssertTrue(engine.holds(.inFolder(path: "/data"), i))
        XCTAssertFalse(engine.holds(.isFolder(value: true), i))
        XCTAssertFalse(engine.holds(.nameMatches(pattern: "(unclosed"), i))
    }
}

final class FileMoverTests: XCTestCase {
    func testMoveRenamesOnClashAndUndoPutsBack() throws {
        let t = try TempDir()
        let a = try t.file("inbox/report.pdf", "one")
        let dest = t.url.appendingPathComponent("Research")
        try t.file("Research/report.pdf", "already here")
        let mover = FileMover(journal: Journal(fileURL: t.url.appendingPathComponent("journal.jsonl")))

        let result = mover.move([a], into: dest)
        XCTAssertEqual(result.moved, 1)
        XCTAssertTrue(result.failures.isEmpty)
        XCTAssertFalse(FileManager.default.fileExists(atPath: a.path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: dest.appendingPathComponent("report 2.pdf").path))

        XCTAssertEqual(try mover.undoLastBatch(), 1)
        XCTAssertEqual(try String(contentsOf: a, encoding: .utf8), "one")
        XCTAssertEqual(try String(contentsOf: dest.appendingPathComponent("report.pdf"), encoding: .utf8), "already here")
        XCTAssertTrue(mover.journal.load().isEmpty)
    }

    func testApplyPlanIsOneBatch() throws {
        let t = try TempDir()
        let x = try t.file("in/x.txt")
        let y = try t.file("in/y.txt")
        let mover = FileMover(journal: Journal(fileURL: t.url.appendingPathComponent("j.jsonl")))
        let target = t.url.appendingPathComponent("out")
        let plan = [x, y].map { PlannedMove(item: item($0), destination: .folder(target), reason: "test") }
        let r = mover.apply(plan)
        XCTAssertEqual(r.moved, 2)
        XCTAssertEqual(mover.journal.lastBatch().count, 2)
        XCTAssertEqual(try mover.undoLastBatch(), 2)
        XCTAssertTrue(FileManager.default.fileExists(atPath: x.path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: y.path))
    }

    func testUndoOnlyTouchesTheLastBatch() throws {
        let t = try TempDir()
        let mover = FileMover(journal: Journal(fileURL: t.url.appendingPathComponent("j.jsonl")))
        let first = try t.file("a.txt")
        let second = try t.file("b.txt")
        mover.move([first], into: t.url.appendingPathComponent("one"))
        mover.move([second], into: t.url.appendingPathComponent("two"))
        XCTAssertEqual(try mover.undoLastBatch(), 1)
        XCTAssertTrue(FileManager.default.fileExists(atPath: second.path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: first.path))
        XCTAssertEqual(mover.journal.load().count, 1)
    }

    func testFreeDestination() throws {
        let t = try TempDir()
        try t.file("a.pdf")
        try t.file("a 2.pdf")
        try t.file("folder/x")
        XCTAssertEqual(Paths.freeDestination(for: "a.pdf", in: t.url).lastPathComponent, "a 3.pdf")
        XCTAssertEqual(Paths.freeDestination(for: "folder", in: t.url).lastPathComponent, "folder 2")
        XCTAssertEqual(Paths.freeDestination(for: "b.pdf", in: t.url).lastPathComponent, "b.pdf")
    }
}

final class ScannerTests: XCTestCase {
    func testScanSkipsHiddenPartialAndManagedFolders() throws {
        let t = try TempDir()
        try t.file("paper.pdf")
        try t.file(".hidden")
        try t.file("movie.mp4.crdownload")
        try t.file("_To Decide/old.txt")
        try t.file("project/main.py", "print(1)")
        let items = InboxScanner(excludedNames: ["_To Decide"]).scan(folder: t.url)
        let names = Set(items.map(\.name))
        XCTAssertEqual(names, ["paper.pdf", "project"])
        let project = try XCTUnwrap(items.first { $0.name == "project" })
        XCTAssertTrue(project.isDirectory)
        XCTAssertEqual(project.kind, .folder)
        XCTAssertEqual(project.size, 8)
    }
}

final class DuplicateFinderTests: XCTestCase {
    func testKeepsOldestCopy() throws {
        let t = try TempDir()
        let a = try t.file("a.pdf", "same bytes")
        let b = try t.file("a (1).pdf", "same bytes")
        let c = try t.file("c.pdf", "different!")
        let now = Date()
        let items = [item(b, daysOld: 1, now: now), item(a, daysOld: 5, now: now), item(c, daysOld: 3, now: now)]
        let groups = DuplicateFinder.groups(items)
        XCTAssertEqual(groups.count, 1)
        XCTAssertEqual(groups[0].map(\.name), ["a.pdf", "a (1).pdf"])
        let plan = DuplicateFinder.plan(items)
        XCTAssertEqual(plan.map(\.item.name), ["a (1).pdf"])
        XCTAssertEqual(where_(plan.first?.destination), "trash")
    }
}

final class DragLearnerTests: XCTestCase {
    func testWords() {
        XCTAssertEqual(DragLearner.words(in: "HIKARI_Report_final-2026.pdf"), ["hikari", "report"])
        XCTAssertEqual(DragLearner.words(in: "Screenshot 12.png"), [])
    }

    func testSuggestsAfterRepeatedDrags() {
        let research = Bucket(name: "Research", path: "/r")
        let other = Bucket(name: "Other", path: "/o")
        var learner = DragLearner()
        learner.record(name: "hikari_v1.pdf", bucketID: research.id)
        learner.record(name: "HIKARI slides.key", bucketID: research.id)
        XCTAssertTrue(learner.suggestions(existing: [], buckets: [research, other]).isEmpty)

        learner.record(name: "hikari-poster.png", bucketID: research.id)
        let s = learner.suggestions(existing: [], buckets: [research, other])
        XCTAssertEqual(s.map(\.feature), [.word("hikari")])
        XCTAssertEqual(s.first?.count, 3)

        let rule = s[0].rule(bucketName: research.name)
        XCTAssertEqual(rule.origin, .learned)
        XCTAssertTrue(learner.suggestions(existing: [rule], buckets: [research, other]).isEmpty)

        learner.dismiss(s[0])
        XCTAssertTrue(learner.suggestions(existing: [], buckets: [research, other]).isEmpty)
    }

    func testMixedDestinationsDoNotSuggest() {
        let a = Bucket(name: "A", path: "/a")
        let b = Bucket(name: "B", path: "/b")
        var learner = DragLearner()
        for _ in 0..<3 { learner.record(name: "notes.txt", bucketID: a.id) }
        for _ in 0..<2 { learner.record(name: "notes.txt", bucketID: b.id) }
        XCTAssertTrue(learner.suggestions(existing: [], buckets: [a, b]).isEmpty)
    }
}

final class ReviewTrackerTests: XCTestCase {
    let utc = TimeZone(identifier: "UTC")!

    func date(_ s: String) -> Date {
        let f = ISO8601DateFormatter()
        return f.date(from: s + "T12:00:00Z")!
    }

    func testStreakCountsWeeksInARow() {
        var r = ReviewTracker()
        r.record(date: date("2026-11-27"), itemsBefore: 10, itemsAfter: 0)
        r.record(date: date("2026-12-04"), itemsBefore: 8, itemsAfter: 1)
        r.record(date: date("2026-12-11"), itemsBefore: 5, itemsAfter: 0)
        XCTAssertEqual(r.streak(now: date("2026-12-14"), timeZone: utc), 3)
        XCTAssertEqual(r.streak(now: date("2026-12-24"), timeZone: utc), 0)
        r.record(date: date("2026-12-18"), itemsBefore: 3, itemsAfter: 0)
        XCTAssertEqual(r.streak(now: date("2026-12-18"), timeZone: utc), 4)
    }

    func testDueFromReviewDayUntilDone() {
        var r = ReviewTracker(weekday: 6)
        XCTAssertFalse(r.isDue(now: date("2026-12-16"), timeZone: utc))
        XCTAssertTrue(r.isDue(now: date("2026-12-18"), timeZone: utc))
        XCTAssertTrue(r.isDue(now: date("2026-12-20"), timeZone: utc))
        r.record(date: date("2026-12-18"), itemsBefore: 1, itemsAfter: 0)
        XCTAssertFalse(r.isDue(now: date("2026-12-19"), timeZone: utc))
    }
}

final class AppStateTests: XCTestCase {
    func testPartialFileFallsBackToDefaults() throws {
        let json = #"{"settings":{"autoRun":true}}"#
        let state = try JSONDecoder().decode(AppState.self, from: Data(json.utf8))
        XCTAssertTrue(state.settings.autoRun)
        XCTAssertEqual(state.settings.reviewWeekday, 6)
        XCTAssertFalse(state.settings.setupCompleted, "an older file has never seen the welcome window")
        XCTAssertEqual(state.buckets.count, AppState.defaults().buckets.count)
    }

    func testRoundTripAndUnreadableFileIsKept() throws {
        let t = try TempDir()
        let store = StateStore(fileURL: t.url.appendingPathComponent("state.json"))
        var state = AppState.defaults()
        state.learner.record(name: "a.pdf", bucketID: state.buckets[0].id,
                             date: Date(timeIntervalSince1970: 1_800_000_000))
        state.settings.setupCompleted = true
        try store.save(state)
        XCTAssertEqual(store.load(), state)

        try Data("not json".utf8).write(to: store.fileURL)
        XCTAssertEqual(store.load().rules.count, AppState.defaults().rules.count)
        let kept = try FileManager.default.contentsOfDirectory(atPath: t.url.path).filter { $0.contains("unreadable") }
        XCTAssertEqual(kept.count, 1)
    }

    func testManagedFolderNames() {
        let state = AppState.defaults()
        XCTAssertTrue(state.managedFolderNames.contains("_To Decide"))
        XCTAssertFalse(state.managedFolderNames.contains("04 Archive"))
    }
}

final class ShortcutTests: XCTestCase {
    func testSymbolOrderAndProblems() {
        let s = Shortcut(keyCode: 40, key: "K", modifiers: [.command, .shift, .option, .control])
        XCTAssertEqual(s.symbol, "⌃⌥⇧⌘K")
        XCTAssertNil(s.problem)
        XCTAssertEqual(Shortcut.optionSpace.symbol, "⌥Space")
        XCTAssertNil(Shortcut.optionSpace.problem)

        func space(_ m: Shortcut.Modifiers) -> Shortcut { Shortcut(keyCode: Shortcut.spaceKeyCode, key: "Space", modifiers: m) }
        XCTAssertEqual(space(.control).problem, .inputSources)
        XCTAssertEqual(space([.control, .option]).problem, .inputSources)
        XCTAssertEqual(space(.command).problem, .spotlight)
        XCTAssertEqual(space([.command, .option]).problem, .finderSearch)
        XCTAssertEqual(space(.shift).problem, .needsModifier)
        XCTAssertEqual(space([]).problem, .needsModifier)
        XCTAssertTrue(Shortcut.Problem.inputSources.isBlocking)
        XCTAssertFalse(Shortcut.Problem.spotlight.isBlocking)
    }

    func testStorageAndPresetMigration() {
        XCTAssertEqual(Shortcut.decode(nil), .optionSpace, "never set gives the default")
        XCTAssertNil(Shortcut.decode(Shortcut.encode(nil)), "empty means off")
        XCTAssertEqual(Shortcut.decode(Data("garbage".utf8)), .optionSpace)
        let k = Shortcut(keyCode: 40, key: "K", modifiers: [.command, .shift])
        XCTAssertEqual(Shortcut.decode(Shortcut.encode(k)), k)

        XCTAssertEqual(Shortcut.fromPreset("commandSpace")??.symbol, "⌘Space")
        XCTAssertEqual(Shortcut.fromPreset("shiftCommandSpace")??.symbol, "⇧⌘Space")
        XCTAssertEqual(Shortcut.fromPreset("off").map { $0 == nil }, true)
        XCTAssertNil(Shortcut.fromPreset("unknown") as Shortcut??)
    }
}

final class RuleEditingTests: XCTestCase {
    func testFieldsRoundTripThroughStartingValues() {
        for field in Condition.Field.allCases {
            XCTAssertEqual(Condition.starting(field, folder: "~/Downloads").field, field)
        }
    }

    func testProblems() {
        XCTAssertNotNil(Condition.extensionIn(extensions: []).problem)
        XCTAssertNotNil(Condition.nameContains(text: "  ").problem)
        XCTAssertNotNil(Condition.nameMatches(pattern: "([").problem)
        XCTAssertNil(Condition.nameMatches(pattern: "^IMG_").problem)
        XCTAssertNil(Condition.kindIs(kind: .image).problem)

        var rule = Rule(name: "", conditions: [], action: .trash)
        XCTAssertEqual(rule.problem, "Give the rule a name.")
        rule.name = "Old installers"
        XCTAssertEqual(rule.problem, "Add at least one condition.")
        rule.conditions = [.kindIs(kind: .installer), .nameContains(text: "")]
        XCTAssertNotNil(rule.problem)
        rule.conditions[1] = .olderThanDays(days: 7)
        XCTAssertNil(rule.problem)
    }

    func testParseExtensions() {
        XCTAssertEqual(Condition.parseExtensions("pdf, .DOCX  key;pdf"), ["pdf", "docx", "key"])
        XCTAssertEqual(Condition.parseExtensions(" , "), [])
    }

    func testMatchingIgnoresEnabledAndOrder() throws {
        let t = try TempDir()
        let items = [item(try t.file("a.pdf")), item(try t.file("b.png")), item(try t.file("c.PDF"))]
        let rule = Rule(name: "PDFs", enabled: false, conditions: [.extensionIn(extensions: ["pdf"])], action: .trash)
        let found = RuleEngine(rules: [], buckets: []).matching(rule, in: items)
        XCTAssertEqual(found.map(\.name), ["a.pdf", "c.PDF"])
    }
}
