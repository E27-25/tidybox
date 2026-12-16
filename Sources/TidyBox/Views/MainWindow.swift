import AppKit
import QuickLook
import QuickLookThumbnailing
import SwiftUI
import TidyCore

/// The main window, laid out like Finder or Mail: places in the sidebar, files in the middle,
/// details and "move to" on the right. Drag a file onto a sidebar folder to file it.
struct MainWindow: View {
    @EnvironmentObject var model: AppModel
    @State private var showInspector = true
    @AppStorage("translucentWindow") private var translucent = true
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        NavigationSplitView {
            Sidebar()
                .navigationSplitViewColumnWidth(min: 180, ideal: 200, max: 280)
        } detail: {
            FileListPane()
                .inspector(isPresented: $showInspector) {
                    InspectorPane()
                        .inspectorColumnWidth(min: 240, ideal: 250, max: 360)
                }
                .toolbar {
                    ToolbarItemGroup(placement: .primaryAction) {
                        Button {
                            QuickSortController.shared.show()
                        } label: {
                            Label("Quick Sort", systemImage: "rectangle.and.text.magnifyingglass")
                        }
                        .help(HotKeyCenter.shared.symbol.map { "Quick Sort (\($0) from any app)" } ?? "Quick Sort")

                        Button {
                            model.undo()
                        } label: {
                            Label("Undo", systemImage: "arrow.uturn.backward")
                        }
                        .help("Undo the last move (⌘Z)")
                        .keyboardShortcut("z", modifiers: .command)

                        Button {
                            model.planRules()
                        } label: {
                            Label("Run Rules", systemImage: "wand.and.stars")
                        }
                        .help("Preview what your rules would tidy")
                        .disabled(model.isWorking)

                        Button {
                            showInspector.toggle()
                        } label: {
                            Label("Inspector", systemImage: "sidebar.trailing")
                        }
                        .help(showInspector ? "Hide the inspector" : "Show the inspector")
                    }
                }
        }
        .background {
            if translucent && !reduceTransparency {
                VisualEffectBackground()
                    .ignoresSafeArea()
            }
        }
        .environment(\.translucentWindow, translucent && !reduceTransparency)
        .sheet(isPresented: $model.showPreview) {
            PreviewSheet().environmentObject(model)
        }
        .onAppear { model.refresh() }
    }
}

private struct TranslucentWindowKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// True when the main window shows the blurred desktop behind its content.
    var translucentWindow: Bool {
        get { self[TranslucentWindowKey.self] }
        set { self[TranslucentWindowKey.self] = newValue }
    }
}

// MARK: - Sidebar

struct Sidebar: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        List(selection: $model.section) {
            Section("Inbox") {
                SidebarRow(title: "All Items", symbol: "tray.full", count: model.inbox.count)
                    .tag(AppModel.Section.inbox(nil))
                ForEach(model.state.settings.watchedURLs, id: \.self) { url in
                    SidebarRow(title: url.lastPathComponent, symbol: AppModel.symbol(forWatched: url),
                               count: model.count(in: url))
                        .tag(AppModel.Section.inbox(url.standardizedFileURL.path))
                }
            }

            Section("Review") {
                SidebarRow(title: "To Decide", symbol: "questionmark.folder", count: model.toDecide.count) { urls in
                    model.moveToDecide(urls)
                }
                .tag(AppModel.Section.toDecide)
            }

            Section("Folders") {
                ForEach(model.destinations) { bucket in
                    SidebarRow(title: bucket.name, symbol: bucket.symbol) { urls in
                        model.move(urls, to: bucket)
                    }
                    .tag(AppModel.Section.folder(bucket.id))
                    .contextMenu {
                        Button("Open in Finder") { model.open(bucket.url) }
                        Button("Remove from Sidebar") { model.removeBucket(bucket) }
                    }
                }
                SidebarRow(title: "Trash", symbol: "trash") { urls in
                    model.trash(urls)
                }
                Button {
                    model.chooseBucketFolders()
                } label: {
                    Label("Add Folder…", systemImage: "plus")
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }
        }
        .listStyle(.sidebar)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            ReviewCard()
                .padding(10)
        }
    }
}

/// A sidebar entry. With `onDrop` it also accepts files dragged onto it.
struct SidebarRow: View {
    let title: String
    let symbol: String
    var count = 0
    var onDrop: (([URL]) -> Void)?
    @State private var targeted = false

    var body: some View {
        if let onDrop {
            label
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(Color.accentColor.opacity(targeted ? 0.28 : 0))
                        .padding(.horizontal, -6)
                        .padding(.vertical, -3))
                .dropDestination(for: URL.self) { urls, _ in
                    onDrop(urls)
                    return true
                } isTargeted: { targeted = $0 }
                .badge(count)
        } else {
            label
                .badge(count)
        }
    }

    private var label: some View {
        Label(title, systemImage: symbol)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
    }
}

/// Weekly review status at the bottom of the sidebar.
struct ReviewCard: View {
    @EnvironmentObject var model: AppModel

    private var status: String {
        if model.isReviewing { return "Decide on everything in To Decide, then finish." }
        if model.reviewDue { return "Your weekly review is due." }
        let day = Calendar.current.weekdaySymbols[(model.state.settings.reviewWeekday + 6) % 7]
        return "Next review on \(day)."
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: "flame.fill")
                    .foregroundStyle(model.streak > 0 ? Color.orange : Color.secondary)
                Text(model.streak == 1 ? "1-week streak" : "\(model.streak)-week streak")
                    .fontWeight(.semibold)
                Spacer(minLength: 0)
            }
            .font(.callout)
            Text(status)
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            if model.isReviewing {
                Button {
                    model.finishReview()
                } label: {
                    Text("Finish Review").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
            } else if model.reviewDue {
                Button {
                    model.startReview()
                } label: {
                    Text("Start Review").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
            } else {
                Button {
                    model.startReview()
                } label: {
                    Text("Review Now").frame(maxWidth: .infinity)
                }
            }
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color.primary.opacity(0.05)))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Color.primary.opacity(0.06)))
    }
}

// MARK: - File list

struct FileListPane: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.translucentWindow) private var translucent
    @State private var search = ""
    @State private var sortOrder = [KeyPathComparator(\InboxItem.created, order: .reverse)]
    @State private var quickLook: URL?

    private var visibleItems: [InboxItem] {
        model.currentItems
            .filter { search.isEmpty || $0.name.localizedCaseInsensitiveContains(search) }
            .sorted(using: sortOrder)
    }

    private var selectedItems: [InboxItem] {
        visibleItems.filter { model.selection.contains($0.id) }
    }

    private var isInbox: Bool {
        if case .inbox = model.currentSection { return true }
        return false
    }

    var body: some View {
        VStack(spacing: 0) {
            if model.isReviewing && model.currentSection == .toDecide {
                ReviewBar()
                Divider()
            } else if isInbox, let suggestion = model.suggestions.first {
                SuggestionBar(suggestion: suggestion)
                Divider()
            }
            if visibleItems.isEmpty {
                emptyState
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                table
            }
            Divider()
            StatusBar(items: visibleItems)
        }
        .overlay(alignment: .bottom) { toast }
        .navigationTitle(model.title)
        .navigationSubtitle(model.subtitle)
        .searchable(text: $search, placement: .toolbar, prompt: "Search")
        .quickLookPreview($quickLook, in: selectedItems.map(\.url))
        .animation(.snappy, value: model.toast)
        .animation(.snappy, value: model.suggestions.map(\.id))
    }

    private var table: some View {
        Table(of: InboxItem.self, selection: $model.selection, sortOrder: $sortOrder) {
            TableColumn("Name", value: \.name) { item in
                HStack(spacing: 6) {
                    FileIcon(url: item.url)
                    Text(item.name)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
            }
            .width(min: 150, ideal: 210)

            TableColumn("Date Added", value: \.created) { item in
                Text(Format.added(item.created))
                    .foregroundStyle(.secondary)
            }
            .width(min: 90, ideal: 125)

            TableColumn("Size", value: \.size) { item in
                Text(Format.size(item.size))
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
            .width(min: 52, ideal: 62)

            TableColumn("Kind", value: \.kindDescription) { item in
                Text(item.kindDescription)
                    .foregroundStyle(.secondary)
            }
            .width(min: 70, ideal: 100)
        } rows: {
            ForEach(visibleItems) { item in
                TableRow(item)
                    .draggable(item.url)
            }
        }
        .tableStyle(.inset(alternatesRowBackgrounds: !translucent))
        .scrollContentBackground(translucent ? .hidden : .automatic)
        .contextMenu(forSelectionType: InboxItem.ID.self) { ids in
            menu(for: ids)
        } primaryAction: { ids in
            for item in items(ids) { model.open(item.url) }
        }
        .onKeyPress(.space) {
            guard let first = selectedItems.first else { return .ignored }
            quickLook = quickLook == nil ? first.url : nil
            return .handled
        }
        .onKeyPress(characters: .decimalDigits, phases: .down) { press in
            guard let n = Int(press.characters), n >= 1, n <= min(9, model.destinations.count),
                  !selectedItems.isEmpty else { return .ignored }
            let bucket = model.destinations[n - 1]
            moveAndAdvance { model.move($0, to: bucket) }
            return .handled
        }
        .onDeleteCommand {
            moveAndAdvance { model.trash($0) }
        }
    }

    private func items(_ ids: Set<InboxItem.ID>) -> [InboxItem] {
        visibleItems.filter { ids.contains($0.id) }
    }

    @ViewBuilder
    private func menu(for ids: Set<InboxItem.ID>) -> some View {
        let picked = items(ids)
        if !picked.isEmpty {
            Button("Open") { picked.forEach { model.open($0.url) } }
            Button("Quick Look") { quickLook = picked.first?.url }
            Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting(picked.map(\.url)) }
            Divider()
            Menu("Move To") {
                ForEach(model.destinations) { bucket in
                    Button {
                        model.move(picked.map(\.url), to: bucket)
                    } label: {
                        Label(bucket.name, systemImage: bucket.symbol)
                    }
                }
            }
            Button("Move to To Decide") { model.moveToDecide(picked.map(\.url)) }
            Divider()
            Button("Move to Trash", role: .destructive) { model.trash(picked.map(\.url)) }
        }
    }

    /// Moves the selection, then selects the next file so you can keep going with the keyboard.
    private func moveAndAdvance(_ action: ([URL]) -> Void) {
        let list = visibleItems
        let picked = list.filter { model.selection.contains($0.id) }
        guard !picked.isEmpty else { return }
        let lastIndex = list.lastIndex { model.selection.contains($0.id) } ?? 0
        let remaining = list.enumerated().filter { !model.selection.contains($0.element.id) }
        let next = remaining.first { $0.offset > lastIndex }?.element ?? remaining.last?.element
        action(picked.map(\.url))
        model.selection = next.map { [$0.id] } ?? []
    }

    @ViewBuilder
    private var emptyState: some View {
        if !search.isEmpty {
            ContentUnavailableView.search(text: search)
        } else {
            switch model.currentSection {
            case .inbox:
                ContentUnavailableView("Inbox Zero", systemImage: "tray",
                                       description: Text("New downloads and Desktop files will show up here."))
            case .toDecide:
                ContentUnavailableView("Nothing to Decide", systemImage: "checkmark.circle",
                                       description: Text("Files waiting 30 days land here for your weekly review."))
            case .folder:
                ContentUnavailableView("Folder Is Empty", systemImage: "folder",
                                       description: Text("Drag files onto it in the sidebar."))
            }
        }
    }

    @ViewBuilder
    private var toast: some View {
        if let text = model.toast {
            HStack(spacing: 10) {
                Text(text)
                    .lineLimit(2)
                Button("Undo") { model.undo() }
                    .buttonStyle(.link)
            }
            .font(.callout)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .floatingCapsule()
            .padding(.bottom, 40)
            .transition(.move(edge: .bottom).combined(with: .opacity))
        }
    }
}

struct SuggestionBar: View {
    let suggestion: RuleSuggestion
    @EnvironmentObject var model: AppModel

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "lightbulb")
                .font(.title3)
                .foregroundStyle(.tint)
            (Text("Make this a rule? ").fontWeight(.semibold)
                + Text(model.describe(suggestion)).foregroundStyle(.secondary))
                .font(.callout)
                .lineLimit(2)
            Spacer(minLength: 8)
            Button("Not Now") { model.dismiss(suggestion) }
            Button("Create Rule") { model.accept(suggestion) }
                .buttonStyle(.borderedProminent)
        }
        .controlSize(.small)
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .background(.bar)
    }
}

struct ReviewBar: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "checklist")
                .font(.title3)
                .foregroundStyle(.tint)
            VStack(alignment: .leading, spacing: 1) {
                Text("Weekly Review")
                    .font(.callout.weight(.semibold))
                Text(model.toDecide.isEmpty
                     ? "Everything is decided. Finish to keep your streak."
                     : "Move, keep or trash each item. \(Format.items(model.toDecide.count)) left.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            Button("Finish Review") { model.finishReview() }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(.bar)
    }
}

struct StatusBar: View {
    let items: [InboxItem]

    var body: some View {
        HStack {
            Text("\(Format.items(items.count)), \(Format.size(items.reduce(0) { $0 + $1.size }))")
            Spacer()
            Text("⌘1–9 Move  ·  Space Quick Look  ·  ⌘⌫ Trash" + (HotKeyCenter.shared.symbol.map { "  ·  \($0) Quick Sort" } ?? ""))
        }
        .font(.caption)
        .foregroundStyle(.secondary)
        .lineLimit(1)
        .padding(.horizontal, 12)
        .padding(.vertical, 5)
        .background(.bar)
    }
}

// MARK: - Inspector

struct InspectorPane: View {
    @EnvironmentObject var model: AppModel

    private var selected: [InboxItem] {
        model.currentItems.filter { model.selection.contains($0.id) }
    }

    var body: some View {
        if selected.isEmpty {
            ContentUnavailableView("No Selection", systemImage: "doc.viewfinder",
                                   description: Text("Select a file to see where it could go."))
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    header
                    if selected.count == 1, let move = model.suggestedMove(for: selected[0]) {
                        SuggestedCard(move: move)
                    }
                    moveList
                    if selected.count == 1 {
                        info(selected[0])
                    }
                }
                .padding(16)
            }
        }
    }

    @ViewBuilder
    private var header: some View {
        if selected.count == 1, let item = selected.first {
            VStack(spacing: 10) {
                Thumbnail(url: item.url)
                    .frame(maxWidth: .infinity)
                    .frame(height: 140)
                VStack(spacing: 2) {
                    Text(item.name)
                        .font(.headline)
                        .multilineTextAlignment(.center)
                        .lineLimit(3)
                    Text("\(item.kindDescription) · \(Format.size(item.size))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity)
        } else {
            VStack(spacing: 6) {
                ZStack {
                    ForEach(Array(selected.prefix(3).enumerated()), id: \.offset) { index, item in
                        FileIcon(url: item.url, size: 64)
                            .rotationEffect(.degrees(Double(index - 1) * 8))
                            .offset(x: CGFloat(index - 1) * 16)
                    }
                }
                .frame(height: 100)
                Text("\(selected.count) Items")
                    .font(.headline)
                Text(Format.size(selected.reduce(0) { $0 + $1.size }))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity)
        }
    }

    private var moveList: some View {
        let urls = selected.map(\.url)
        return VStack(alignment: .leading, spacing: 6) {
            InspectorHeader(title: "Move To")
            VStack(spacing: 0) {
                ForEach(Array(model.destinations.enumerated()), id: \.element.id) { index, bucket in
                    MoveRow(title: bucket.name, symbol: bucket.symbol, key: index < 9 ? "⌘\(index + 1)" : nil,
                            shortcut: index < 9 ? KeyboardShortcut(KeyEquivalent(Character("\(index + 1)")), modifiers: .command) : nil) {
                        model.move(urls, to: bucket)
                    }
                }
                Divider()
                    .padding(.vertical, 4)
                MoveRow(title: "To Decide", symbol: "questionmark.folder", key: "⌘0",
                        shortcut: KeyboardShortcut("0", modifiers: .command)) {
                    model.moveToDecide(urls)
                }
                MoveRow(title: "Trash", symbol: "trash", key: "⌘⌫",
                        shortcut: KeyboardShortcut(.delete, modifiers: .command), destructive: true) {
                    model.trash(urls)
                }
            }
        }
    }

    private func info(_ item: InboxItem) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            InspectorHeader(title: "Information")
            Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 10, verticalSpacing: 5) {
                infoRow("Where", Paths.abbreviate(item.sourceFolder))
                infoRow("Added", Format.added(item.created))
                infoRow("Modified", Format.added(item.modified))
                infoRow("Size", Format.size(item.size))
            }
            .font(.callout)
            HStack {
                Button("Open") { model.open(item.url) }
                Button("Show in Finder") { model.reveal(item.url) }
            }
            .controlSize(.small)
            .padding(.top, 4)
        }
    }

    private func infoRow(_ label: String, _ value: String) -> some View {
        GridRow {
            Text(label)
                .foregroundStyle(.secondary)
                .gridColumnAlignment(.trailing)
            Text(value)
                .lineLimit(2)
                .truncationMode(.middle)
        }
    }
}

struct InspectorHeader: View {
    let title: String

    var body: some View {
        Text(title)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.secondary)
    }
}

/// What the rules would do with the selected file, with a one-click button.
struct SuggestedCard: View {
    let move: PlannedMove
    @EnvironmentObject var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            InspectorHeader(title: "Suggested")
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: model.symbol(for: move))
                    .foregroundStyle(move.destination == .trash ? Color.red : Color.accentColor)
                    .frame(width: 18)
                VStack(alignment: .leading, spacing: 2) {
                    Text(model.shortDestination(move))
                        .fontWeight(.medium)
                    Text(move.reason)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Button {
                model.apply([move])
            } label: {
                Text(move.destination == .trash ? "Move to Trash" : "Move to \(model.shortDestination(move))")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color.accentColor.opacity(0.07)))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Color.accentColor.opacity(0.22)))
    }
}

/// A destination in the inspector, drawn like a menu item.
struct MoveRow: View {
    let title: String
    let symbol: String
    var key: String?
    var shortcut: KeyboardShortcut?
    var destructive = false
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: symbol)
                    .foregroundStyle(destructive ? Color.red : Color.accentColor)
                    .frame(width: 18)
                Text(title)
                Spacer(minLength: 4)
                if let key {
                    Text(key)
                        .font(.caption.monospaced())
                        .foregroundStyle(.tertiary)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(hovering ? Color.primary.opacity(0.07) : Color.clear))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .keyboardShortcut(shortcut)
        .onHover { hovering = $0 }
    }
}

/// A Quick Look thumbnail, or the Finder icon when there is none.
struct Thumbnail: View {
    let url: URL
    @State private var image: NSImage?

    var body: some View {
        Group {
            if let image {
                Image(nsImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                    .shadow(color: .black.opacity(0.18), radius: 4, y: 2)
            } else {
                FileIcon(url: url, size: 112)
            }
        }
        .task(id: url) {
            image = nil
            let request = QLThumbnailGenerator.Request(fileAt: url, size: CGSize(width: 240, height: 160),
                                                       scale: 2, representationTypes: .thumbnail)
            if let rep = try? await QLThumbnailGenerator.shared.generateBestRepresentation(for: request) {
                image = rep.nsImage
            }
        }
    }
}
