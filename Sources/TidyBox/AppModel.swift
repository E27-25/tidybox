import AppKit
import SwiftUI
import TidyCore

@MainActor
final class AppModel: ObservableObject {
    /// The one model the app uses (the menu bar, the window and Quick Sort share it).
    static let shared = AppModel()

    /// What the sidebar shows. `inbox(nil)` is every watched folder together.
    enum Section: Hashable {
        case inbox(String?)
        case toDecide
        case folder(UUID)
    }

    @Published var state: AppState {
        didSet { scheduleSave() }
    }
    @Published private(set) var inbox: [InboxItem] = []
    @Published private(set) var toDecide: [InboxItem] = []
    @Published private(set) var suggestions: [RuleSuggestion] = []
    @Published private(set) var tidiedThisWeek = 0
    @Published var preview: [PlannedMove] = []
    @Published var showPreview = false
    @Published var isWorking = false
    @Published var section: Section? = .inbox(nil) {
        didSet {
            guard section != oldValue else { return }
            selection = []
            loadFolder()
        }
    }
    @Published var selection: Set<InboxItem.ID> = []
    @Published private(set) var folderItems: [InboxItem] = []
    @Published private(set) var isReviewing = false
    @Published var toast: String?

    private let store: StateStore?
    private let mover: FileMover?
    private var watchers: [FolderWatcher] = []
    private var timer: Timer?
    private var refreshTask: Task<Void, Never>?
    private var changeTask: Task<Void, Never>?
    private var saveTask: Task<Void, Never>?
    private var folderTask: Task<Void, Never>?
    private var reviewStartCount = 0

    /// `TIDYBOX_DEMO=1`, `--demo` or `--screenshots`: use sample files in a temporary folder.
    nonisolated static var demoRequested: Bool {
        ProcessInfo.processInfo.environment["TIDYBOX_DEMO"] != nil
            || CommandLine.arguments.contains("--demo")
            || CommandLine.arguments.contains("--screenshots")
    }

    init(demo: Bool = AppModel.demoRequested) {
        if demo {
            let sample = DemoData.make()
            Paths.displayRoot = sample.root
            store = nil
            state = sample.state
            mover = FileMover(journal: Journal(fileURL: sample.root.appendingPathComponent("journal.jsonl")))
        } else {
            let store = try? StateStore.standard()
            self.store = store
            self.state = store?.load() ?? .defaults()
            if let dir = try? Paths.supportDirectory() {
                mover = FileMover(journal: Journal(fileURL: dir.appendingPathComponent("journal.jsonl")))
            } else {
                mover = nil
            }
        }
        refresh()
        restartWatching()
        timer = Timer.scheduledTimer(withTimeInterval: 3_600, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.periodic() }
        }
        Notifier.shared.schedule(settings: state.settings)
    }

    // MARK: - Derived

    var streak: Int { state.review.streak() }
    var reviewDue: Bool { state.review.isDue() }
    var menuBarSymbol: String {
        if reviewDue { return "tray.and.arrow.down.fill" }
        return inbox.isEmpty ? "tray" : "tray.full"
    }

    func bucketName(_ id: UUID) -> String {
        state.buckets.first { $0.id == id }?.name ?? "a removed folder"
    }

    func describe(_ s: RuleSuggestion) -> String {
        let place = bucketName(s.bucketID)
        switch s.feature {
        case .word(let w): return "You've put \(s.count) files with “\(w)” in their name into \(place)."
        case .fileExtension(let e): return "You've put \(s.count) .\(e) files into \(place)."
        }
    }

    func describe(_ rule: Rule) -> String {
        let when = rule.conditions.map(\.summary).joined(separator: " and ")
        let then: String
        switch rule.action {
        case .trash: then = "Trash"
        case .moveToPath(let p): then = Paths.abbreviate(Paths.expand(p))
        case .moveToBucket(let id): then = bucketName(id)
        }
        return "If \(when) → \(then)"
    }

    /// Destination folders shown in the sidebar (To Decide has its own place).
    var destinations: [Bucket] {
        let decide = state.settings.toDecideURL.standardizedFileURL.path
        return state.buckets.filter { $0.url.standardizedFileURL.path != decide }
    }

    var currentSection: Section { section ?? .inbox(nil) }

    /// The files listed for the selected sidebar item.
    var currentItems: [InboxItem] {
        switch currentSection {
        case .inbox(.none): return inbox
        case .inbox(.some(let path)): return inbox.filter { $0.sourceFolder.standardizedFileURL.path == path }
        case .toDecide: return toDecide
        case .folder: return folderItems
        }
    }

    var title: String {
        switch currentSection {
        case .inbox(.none): return "Inbox"
        case .inbox(.some(let path)): return URL(fileURLWithPath: path).lastPathComponent
        case .toDecide: return "To Decide"
        case .folder(let id): return bucketName(id)
        }
    }

    var subtitle: String {
        let n = currentItems.count
        let items = n == 1 ? "1 item" : "\(n) items"
        switch currentSection {
        case .folder(let id):
            if let b = state.buckets.first(where: { $0.id == id }) { return "\(items) · \(Paths.abbreviate(b.url))" }
            return items
        default:
            return items
        }
    }

    func count(in folder: URL) -> Int {
        let path = folder.standardizedFileURL.path
        return inbox.filter { $0.sourceFolder.standardizedFileURL.path == path }.count
    }

    static func symbol(forWatched url: URL) -> String {
        switch url.lastPathComponent {
        case "Downloads": return "arrow.down.circle"
        case "Desktop": return "menubar.dock.rectangle"
        case "Documents": return "doc"
        default: return "folder"
        }
    }

    func symbol(for move: PlannedMove) -> String {
        switch move.destination {
        case .trash:
            return "trash"
        case .folder(let url):
            let path = url.standardizedFileURL.path
            if path == state.settings.toDecideURL.standardizedFileURL.path { return "questionmark.folder" }
            return state.buckets.first { $0.url.standardizedFileURL.path == path }?.symbol ?? "folder"
        }
    }

    /// What the rules would do with one item, for the inspector.
    func suggestedMove(for item: InboxItem) -> PlannedMove? {
        RuleEngine(rules: state.rules, buckets: state.buckets).plan(for: [item]).first
    }

    func shortDestination(_ move: PlannedMove) -> String {
        switch move.destination {
        case .trash:
            return "Trash"
        case .folder(let url):
            let path = url.standardizedFileURL.path
            if let b = state.buckets.first(where: { $0.url.standardizedFileURL.path == path }) { return b.name }
            return url.lastPathComponent
        }
    }

    func destinationText(_ move: PlannedMove) -> String {
        switch move.destination {
        case .trash: return "Trash"
        case .folder(let url): return Paths.abbreviate(url)
        }
    }

    // MARK: - Scanning

    func refresh() {
        let scanner = InboxScanner(excludedNames: state.managedFolderNames)
        let watched = state.settings.watchedURLs
        let toDecideURL = state.settings.toDecideURL
        refreshTask?.cancel()
        refreshTask = Task {
            let result = await Task.detached(priority: .userInitiated) {
                (scanner.scan(watched), scanner.scan(folder: toDecideURL))
            }.value
            guard !Task.isCancelled else { return }
            self.inbox = result.0
            self.toDecide = result.1
            self.suggestions = self.state.learner.suggestions(existing: self.state.rules, buckets: self.state.buckets)
            if let mover = self.mover {
                let since = Date().addingTimeInterval(-7 * 86_400)
                self.tidiedThisWeek = mover.journal.load().filter { $0.date >= since }.count
            }
            let visible = Set(self.currentItems.map(\.id))
            if case .folder = self.currentSection {} else { self.selection.formIntersection(visible) }
        }
        loadFolder()
    }

    /// Lists what's inside the destination folder selected in the sidebar.
    private func loadFolder() {
        folderTask?.cancel()
        guard case .folder(let id) = currentSection,
              let bucket = state.buckets.first(where: { $0.id == id }) else {
            folderItems = []
            return
        }
        let url = bucket.url
        folderTask = Task {
            let items = await Task.detached(priority: .userInitiated) {
                InboxScanner().scan(folder: url)
            }.value
            guard !Task.isCancelled else { return }
            self.folderItems = items
        }
    }

    func restartWatching() {
        watchers = state.settings.watchedURLs.compactMap { url in
            FolderWatcher(url: url) { [weak self] in
                Task { @MainActor in self?.folderChanged() }
            }
        }
    }

    private func folderChanged() {
        changeTask?.cancel()
        changeTask = Task {
            try? await Task.sleep(nanoseconds: 3_000_000_000)
            guard !Task.isCancelled else { return }
            refresh()
            autoRunIfEnabled()
        }
    }

    private func periodic() {
        refresh()
        autoRunIfEnabled()
    }

    // MARK: - Moving by hand

    func move(_ urls: [URL], to bucket: Bucket) {
        guard let mover, !urls.isEmpty else { return }
        let result = mover.move(urls, into: bucket.url)
        for url in urls where !result.failures.contains(where: { $0.url == url }) {
            state.learner.record(name: url.lastPathComponent, bucketID: bucket.id)
        }
        report(result, done: "Moved to \(bucket.name)")
        refresh()
    }

    func moveToDecide(_ urls: [URL]) {
        guard let mover, !urls.isEmpty else { return }
        report(mover.move(urls, into: state.settings.toDecideURL), done: "Moved to To Decide")
        refresh()
    }

    func trash(_ urls: [URL]) {
        guard let mover, !urls.isEmpty else { return }
        report(mover.trash(urls), done: "Moved to the Trash")
        refresh()
    }

    func undo() {
        guard let mover else { return }
        do {
            let n = try mover.undoLastBatch()
            showToast(n == 0 ? "Nothing to undo" : "Put back \(n) item\(n == 1 ? "" : "s")")
        } catch {
            showToast("Couldn't undo: \(error.localizedDescription)")
        }
        refresh()
    }

    func reveal(_ url: URL) { NSWorkspace.shared.activateFileViewerSelecting([url]) }
    func open(_ url: URL) { NSWorkspace.shared.open(url) }

    // MARK: - Rules

    /// Builds the preview of what the rules (and the duplicate check) would do.
    func planRules() {
        isWorking = true
        let rules = state.rules
        let buckets = state.buckets
        let items = inbox
        let dups = state.settings.trashDuplicates
        Task {
            let plan = await Task.detached(priority: .userInitiated) {
                AppModel.makePlan(rules: rules, buckets: buckets, items: items, duplicates: dups)
            }.value
            self.preview = plan
            self.isWorking = false
            self.showPreview = true
        }
    }

    nonisolated static func makePlan(rules: [Rule], buckets: [Bucket], items: [InboxItem],
                                     duplicates: Bool) -> [PlannedMove] {
        var plan = RuleEngine(rules: rules, buckets: buckets).plan(for: items)
        if duplicates {
            let planned = Set(plan.map(\.id))
            plan += DuplicateFinder.plan(items).filter { !planned.contains($0.id) }
        }
        return plan
    }

    func apply(_ plan: [PlannedMove]) {
        guard let mover, !plan.isEmpty else { return }
        report(mover.apply(plan), done: "Tidied")
        refresh()
    }

    private func autoRunIfEnabled() {
        guard state.settings.autoRun, let mover else { return }
        let scanner = InboxScanner(excludedNames: state.managedFolderNames)
        let watched = state.settings.watchedURLs
        let rules = state.rules
        let buckets = state.buckets
        let dups = state.settings.trashDuplicates
        Task {
            let plan = await Task.detached(priority: .utility) {
                AppModel.makePlan(rules: rules, buckets: buckets, items: scanner.scan(watched), duplicates: dups)
            }.value
            guard !plan.isEmpty else { return }
            self.report(mover.apply(plan), done: "Tidied automatically")
            self.refresh()
        }
    }

    func accept(_ s: RuleSuggestion) {
        state.rules.insert(s.rule(bucketName: bucketName(s.bucketID)), at: 0)
        suggestions.removeAll { $0.id == s.id }
        showToast("Rule added. Run rules to use it on what's already there.")
    }

    func dismiss(_ s: RuleSuggestion) {
        state.learner.dismiss(s)
        suggestions.removeAll { $0.id == s.id }
    }

    // MARK: - Weekly review

    func startReview() {
        isReviewing = true
        section = .toDecide
        reviewStartCount = toDecide.count + inbox.count
        refresh()
    }

    func finishReview() {
        state.review.record(itemsBefore: max(reviewStartCount, toDecide.count + inbox.count),
                            itemsAfter: toDecide.count + inbox.count)
        isReviewing = false
        section = .inbox(nil)
        let s = streak
        showToast("Review done · \(s) week\(s == 1 ? "" : "s") in a row")
    }

    // MARK: - Buckets and folders

    func chooseBucketFolders() {
        for url in choose(directories: true, prompt: "Add") {
            state.buckets.append(Bucket(name: url.lastPathComponent, path: Paths.storagePath(url)))
        }
        refresh()
    }

    func chooseWatchedFolder() {
        for url in choose(directories: true, prompt: "Watch") {
            let path = Paths.storagePath(url)
            if !state.settings.watchedFolders.contains(path) { state.settings.watchedFolders.append(path) }
        }
        restartWatching()
        refresh()
    }

    func removeBucket(_ bucket: Bucket) {
        state.buckets.removeAll { $0.id == bucket.id }
        for i in state.rules.indices {
            if case .moveToBucket(let id) = state.rules[i].action, id == bucket.id {
                state.rules[i].enabled = false
            }
        }
        refresh()
    }

    func revealStateFile() {
        if let url = store?.fileURL { reveal(url) }
    }

    /// Asks for one folder, e.g. for a rule's destination.
    func chooseFolder(prompt: String) -> URL? {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false
        panel.prompt = prompt
        NSApp.activate(ignoringOtherApps: true)
        return panel.runModal() == .OK ? panel.url : nil
    }

    private func choose(directories: Bool, prompt: String) -> [URL] {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = directories
        panel.canChooseFiles = !directories
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = true
        panel.prompt = prompt
        NSApp.activate(ignoringOtherApps: true)
        return panel.runModal() == .OK ? panel.urls : []
    }

    // MARK: - Saving and messages

    func saveNow() {
        saveTask?.cancel()
        try? store?.save(state)
        Notifier.shared.schedule(settings: state.settings)
    }

    private func scheduleSave() {
        saveTask?.cancel()
        saveTask = Task {
            try? await Task.sleep(nanoseconds: 600_000_000)
            guard !Task.isCancelled else { return }
            try? self.store?.save(self.state)
            Notifier.shared.schedule(settings: self.state.settings)
        }
    }

    private func report(_ r: ApplyResult, done: String) {
        let n = r.moved + r.trashed
        if r.failures.isEmpty {
            showToast("\(done): \(n) item\(n == 1 ? "" : "s")")
        } else {
            let first = r.failures[0]
            showToast("\(done): \(n). \(r.failures.count) couldn't move (\(first.url.lastPathComponent): \(first.message))")
        }
    }

    func showToast(_ text: String) {
        toast = text
        Task {
            try? await Task.sleep(nanoseconds: 5_000_000_000)
            if self.toast == text { self.toast = nil }
        }
    }
}
