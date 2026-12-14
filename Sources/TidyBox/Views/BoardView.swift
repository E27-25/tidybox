import AppKit
import QuickLook
import SwiftUI
import TidyCore

/// The main window: inbox on the left, destination folders on the right.
struct BoardView: View {
    @EnvironmentObject var model: AppModel
    @State private var search = ""
    @State private var source = "All"
    @State private var selection: InboxItem.ID?
    @State private var quickLook: URL?

    private var items: [InboxItem] {
        let base = model.mode == .review ? model.toDecide : model.inbox
        return base.filter { item in
            (source == "All" || item.sourceFolder.lastPathComponent == source)
                && (search.isEmpty || item.name.localizedCaseInsensitiveContains(search))
        }
    }

    private var sources: [String] {
        ["All"] + model.state.settings.watchedURLs.map(\.lastPathComponent)
    }

    private var selectedItem: InboxItem? {
        items.first { $0.id == selection }
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            if let s = model.suggestions.first {
                SuggestionBanner(suggestion: s)
                Divider()
            }
            HSplitView {
                inboxColumn
                    .frame(minWidth: 320, idealWidth: 400)
                bucketGrid
                    .frame(minWidth: 420)
            }
        }
        .overlay(alignment: .bottom) { toast }
        .sheet(isPresented: $model.showPreview) {
            PreviewSheet().environmentObject(model)
        }
        .quickLookPreview($quickLook)
        .onAppear { model.refresh() }
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: 12) {
            Picker("Mode", selection: Binding(
                get: { model.mode },
                set: { newMode in
                    if newMode == .review {
                        model.startReview()
                    } else {
                        model.mode = .inbox
                    }
                })) {
                ForEach(AppModel.BoardMode.allCases) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(width: 240)

            Label("\(model.streak) week\(model.streak == 1 ? "" : "s")", systemImage: "flame")
                .foregroundStyle(model.streak > 0 ? Color.orange : Color.secondary)
                .help("Weekly reviews in a row")

            if model.reviewDue && model.mode == .inbox {
                Button("Review is due") { model.startReview() }
                    .buttonStyle(.borderedProminent)
                    .tint(.orange)
            }

            Spacer()

            if model.mode == .review {
                Text("\(model.toDecide.count) left to decide")
                    .foregroundStyle(.secondary)
                Button("Finish review") { model.finishReview() }
                    .buttonStyle(.borderedProminent)
            } else {
                Button {
                    model.planRules()
                } label: {
                    Label("Run rules", systemImage: "wand.and.stars")
                }
                .disabled(model.isWorking)
            }
            Button {
                model.undo()
            } label: {
                Label("Undo", systemImage: "arrow.uturn.backward")
            }
            .keyboardShortcut("z", modifiers: .command)
            Button {
                model.refresh()
            } label: {
                Image(systemName: "arrow.clockwise")
            }
            .help("Refresh")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    // MARK: - Inbox

    private var inboxColumn: some View {
        VStack(spacing: 0) {
            HStack {
                TextField("Search", text: $search)
                    .textFieldStyle(.roundedBorder)
                Picker("From", selection: $source) {
                    ForEach(sources, id: \.self) { Text($0).tag($0) }
                }
                .labelsHidden()
                .frame(width: 120)
            }
            .padding(10)

            if items.isEmpty {
                emptyState
            } else {
                List(selection: $selection) {
                    ForEach(items) { item in
                        InboxRow(item: item)
                            .tag(item.id)
                            .draggable(item.url) {
                                InboxRow(item: item).frame(width: 280).padding(6)
                            }
                            .contextMenu { rowMenu(item) }
                    }
                }
                .listStyle(.inset)
                .onKeyPress(characters: .decimalDigits, phases: .down) { press in
                    guard let item = selectedItem,
                          let n = Int(press.characters), n >= 1, n <= model.state.buckets.count else { return .ignored }
                    moveAndAdvance(item) { model.move([item.url], to: model.state.buckets[n - 1]) }
                    return .handled
                }
                .onKeyPress(.space) {
                    guard let item = selectedItem else { return .ignored }
                    quickLook = item.url
                    return .handled
                }
                .onKeyPress(.delete) {
                    guard let item = selectedItem else { return .ignored }
                    moveAndAdvance(item) { model.trash([item.url]) }
                    return .handled
                }
            }

            Divider()
            Text("Drag a file onto a folder, or select it and press 1–9. Space previews, Delete sends it to the Trash, ⌘Z undoes.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(10)
        }
    }

    @ViewBuilder
    private var emptyState: some View {
        if model.mode == .review {
            ContentUnavailableView("To Decide is empty", systemImage: "checkmark.circle",
                                   description: Text("Press Finish review to keep your streak."))
        } else if search.isEmpty {
            ContentUnavailableView("Inbox zero", systemImage: "tray",
                                   description: Text("Nothing waiting in your watched folders."))
        } else {
            ContentUnavailableView.search(text: search)
        }
    }

    @ViewBuilder
    private func rowMenu(_ item: InboxItem) -> some View {
        Button("Quick Look") { quickLook = item.url }
        Button("Open") { model.open(item.url) }
        Button("Show in Finder") { model.reveal(item.url) }
        Divider()
        Menu("Move to") {
            ForEach(model.state.buckets) { b in
                Button(b.name) { model.move([item.url], to: b) }
            }
        }
        Button("Move to To Decide") { model.moveToDecide([item.url]) }
        Button("Move to Trash") { model.trash([item.url]) }
    }

    /// Keeps the keyboard flow going: after a move, select the next item.
    private func moveAndAdvance(_ item: InboxItem, _ action: () -> Void) {
        let list = items
        let next = list.firstIndex(of: item).flatMap { i in
            i + 1 < list.count ? list[i + 1].id : (i > 0 ? list[i - 1].id : nil)
        }
        action()
        selection = next
    }

    // MARK: - Buckets

    private var bucketGrid: some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 180), spacing: 12)], spacing: 12) {
                ForEach(Array(model.state.buckets.enumerated()), id: \.element.id) { index, bucket in
                    BucketTile(bucket: bucket, index: index)
                }
                TrashTile()
            }
            .padding(14)

            HStack {
                Button {
                    model.chooseBucketFolders()
                } label: {
                    Label("Add folder", systemImage: "plus")
                }
                Spacer()
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 14)
        }
    }

    // MARK: - Toast

    @ViewBuilder
    private var toast: some View {
        if let text = model.toast {
            HStack(spacing: 12) {
                Text(text).lineLimit(2)
                Button("Undo") { model.undo() }
                    .buttonStyle(.link)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 10))
            .padding(.bottom, 16)
            .transition(.move(edge: .bottom).combined(with: .opacity))
        }
    }
}

struct InboxRow: View {
    let item: InboxItem

    var body: some View {
        HStack(spacing: 10) {
            Image(nsImage: NSWorkspace.shared.icon(forFile: item.url.path))
                .resizable()
                .frame(width: 28, height: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(item.name)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 2)
        .contentShape(Rectangle())
    }

    private var detail: String {
        let size = ByteCountFormatter.string(fromByteCount: item.size, countStyle: .file)
        let days = item.ageDays()
        let age = days == 0 ? "today" : (days == 1 ? "1 day" : "\(days) days")
        return "\(size) · \(age) · \(item.sourceFolder.lastPathComponent)"
    }
}

struct BucketTile: View {
    let bucket: Bucket
    let index: Int
    @EnvironmentObject var model: AppModel
    @State private var targeted = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Image(systemName: bucket.symbol)
                    .font(.title2)
                Spacer()
                if index < 9 {
                    Text("\(index + 1)")
                        .font(.caption.monospaced())
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(.quaternary, in: RoundedRectangle(cornerRadius: 4))
                }
            }
            Text(bucket.name)
                .font(.headline)
                .lineLimit(1)
            Text(Paths.abbreviate(bucket.url))
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .truncationMode(.middle)
        }
        .padding(12)
        .frame(maxWidth: .infinity, minHeight: 96, alignment: .topLeading)
        .background(RoundedRectangle(cornerRadius: 10)
            .fill(targeted ? Color.accentColor.opacity(0.18) : Color(nsColor: .controlBackgroundColor)))
        .overlay(RoundedRectangle(cornerRadius: 10)
            .strokeBorder(targeted ? Color.accentColor : Color.secondary.opacity(0.25), lineWidth: targeted ? 2 : 1))
        .contentShape(RoundedRectangle(cornerRadius: 10))
        .dropDestination(for: URL.self) { urls, _ in
            model.move(urls, to: bucket)
            return true
        } isTargeted: { targeted = $0 }
        .onTapGesture(count: 2) { model.open(bucket.url) }
        .contextMenu {
            Button("Open in Finder") { model.open(bucket.url) }
            Button("Remove from TidyBox") { model.removeBucket(bucket) }
        }
        .help("Drop files here. Double-click to open.")
    }
}

struct TrashTile: View {
    @EnvironmentObject var model: AppModel
    @State private var targeted = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Image(systemName: "trash")
                .font(.title2)
            Text("Trash")
                .font(.headline)
            Text("Undo or Put Back still works")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(12)
        .frame(maxWidth: .infinity, minHeight: 96, alignment: .topLeading)
        .background(RoundedRectangle(cornerRadius: 10)
            .fill(targeted ? Color.red.opacity(0.15) : Color(nsColor: .controlBackgroundColor)))
        .overlay(RoundedRectangle(cornerRadius: 10)
            .strokeBorder(targeted ? Color.red : Color.secondary.opacity(0.25), lineWidth: targeted ? 2 : 1))
        .dropDestination(for: URL.self) { urls, _ in
            model.trash(urls)
            return true
        } isTargeted: { targeted = $0 }
    }
}

struct SuggestionBanner: View {
    let suggestion: RuleSuggestion
    @EnvironmentObject var model: AppModel

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "lightbulb")
                .foregroundStyle(.yellow)
            Text(model.describe(suggestion) + " Make it a rule?")
                .lineLimit(2)
            Spacer()
            Button("Make it a rule") { model.accept(suggestion) }
                .buttonStyle(.borderedProminent)
            Button("Not now") { model.dismiss(suggestion) }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(Color.yellow.opacity(0.12))
    }
}
