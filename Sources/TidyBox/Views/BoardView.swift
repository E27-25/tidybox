import AppKit
import QuickLook
import SwiftUI
import TidyCore

/// The main window: inbox on the left, destination folders on the right, all on Liquid Glass.
struct BoardView: View {
    @EnvironmentObject var model: AppModel
    @State private var search = ""
    @State private var source = "All"
    @State private var selection: InboxItem.ID?
    @State private var quickLook: URL?
    @FocusState private var listFocused: Bool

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
        ZStack {
            AuroraBackground()
            VStack(spacing: 14) {
                header
                if model.mode == .inbox, let s = model.suggestions.first {
                    SuggestionBanner(suggestion: s)
                        .transition(.move(edge: .top).combined(with: .opacity))
                }
                HStack(alignment: .top, spacing: 16) {
                    inboxPanel
                        .frame(minWidth: 330, idealWidth: 390, maxWidth: 440)
                    bucketPanel
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 10)
            .padding(.bottom, 16)
        }
        .overlay(alignment: .bottom) { toast }
        .translucentWindow()
        .sheet(isPresented: $model.showPreview) {
            PreviewSheet().environmentObject(model)
        }
        .quickLookPreview($quickLook)
        .onAppear {
            model.refresh()
            listFocused = true
        }
        .animation(.snappy, value: model.toast)
        .animation(.snappy, value: model.suggestions.map(\.id))
        .animation(.snappy, value: model.mode)
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: 12) {
            Color.clear.frame(width: 64, height: 1) // room for the window buttons
            HStack(spacing: 8) {
                Image(systemName: "tray.full.fill")
                    .font(.title2)
                    .foregroundStyle(Theme.brand)
                Text("TidyBox")
                    .font(.title2.weight(.semibold))
            }
            modePicker
            StreakPill(weeks: model.streak)
            if model.reviewDue && model.mode == .inbox {
                Button {
                    model.startReview()
                } label: {
                    Label("Review is due", systemImage: "calendar.badge.clock")
                }
                .glassButton(prominent: true)
                .tint(.orange)
            }
            Spacer()
            if model.mode == .review {
                Text("\(model.toDecide.count) left to decide")
                    .foregroundStyle(.secondary)
                Button {
                    model.finishReview()
                } label: {
                    Label("Finish review", systemImage: "checkmark.seal")
                }
                .glassButton(prominent: true)
                .tint(.green)
            } else {
                Button {
                    model.planRules()
                } label: {
                    Label("Run rules", systemImage: "wand.and.stars")
                }
                .glassButton(prominent: true)
                .disabled(model.isWorking)
            }
            Button {
                model.undo()
            } label: {
                Label("Undo", systemImage: "arrow.uturn.backward")
            }
            .glassButton()
            .keyboardShortcut("z", modifiers: .command)
            Button {
                model.refresh()
            } label: {
                Image(systemName: "arrow.clockwise")
            }
            .glassButton()
            .help("Refresh")
        }
        .controlSize(.large)
    }

    private var modePicker: some View {
        HStack(spacing: 2) {
            ForEach(AppModel.BoardMode.allCases) { mode in
                Button {
                    if mode == .review { model.startReview() } else { model.mode = .inbox }
                    selection = nil
                } label: {
                    Text(mode.rawValue)
                        .font(.callout.weight(.medium))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 6)
                        .foregroundStyle(model.mode == mode ? Color.white : Color.primary)
                        .background {
                            if model.mode == mode {
                                Capsule().fill(Color.accentColor.gradient)
                            }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(3)
        .glassCapsule()
    }

    // MARK: - Inbox

    private var inboxPanel: some View {
        VStack(spacing: 10) {
            HStack(spacing: 8) {
                Text(model.mode == .review ? "To Decide" : "Inbox")
                    .font(.title3.weight(.semibold))
                Text("\(items.count)")
                    .font(.callout.monospacedDigit().weight(.semibold))
                    .padding(.horizontal, 9)
                    .padding(.vertical, 2)
                    .glassCapsule(tint: .accentColor)
                Spacer()
                Picker("From", selection: $source) {
                    ForEach(sources, id: \.self) { Text($0).tag($0) }
                }
                .labelsHidden()
                .pickerStyle(.menu)
                .fixedSize()
            }
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                TextField("Search files", text: $search)
                    .textFieldStyle(.plain)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .glassCapsule()

            if items.isEmpty {
                emptyState
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 3) {
                            ForEach(items) { item in
                                InboxRow(item: item, selected: item.id == selection)
                                    .id(item.id)
                                    .onTapGesture {
                                        selection = item.id
                                        listFocused = true
                                    }
                                    .draggable(item.url) {
                                        InboxRow(item: item, selected: true)
                                            .frame(width: 300)
                                    }
                                    .contextMenu { rowMenu(item) }
                            }
                        }
                        .padding(.vertical, 2)
                    }
                    .scrollIndicators(.never)
                    .onChange(of: selection) { _, new in
                        if let new { withAnimation(.snappy) { proxy.scrollTo(new) } }
                    }
                }
            }
            KeyHints()
        }
        .padding(14)
        .glassSurface(cornerRadius: 26)
        .focusable()
        .focused($listFocused)
        .focusEffectDisabled()
        .onKeyPress(.downArrow) { step(1) }
        .onKeyPress(.upArrow) { step(-1) }
        .onKeyPress(.space) {
            guard let item = selectedItem else { return .ignored }
            quickLook = item.url
            return .handled
        }
        .onKeyPress(.return) {
            guard let item = selectedItem else { return .ignored }
            model.open(item.url)
            return .handled
        }
        .onKeyPress(.delete) {
            guard let item = selectedItem else { return .ignored }
            moveAndAdvance(item) { model.trash([item.url]) }
            return .handled
        }
        .onKeyPress(characters: .decimalDigits, phases: .down) { press in
            guard let item = selectedItem,
                  let n = Int(press.characters), n >= 1, n <= model.state.buckets.count else { return .ignored }
            moveAndAdvance(item) { model.move([item.url], to: model.state.buckets[n - 1]) }
            return .handled
        }
    }

    private func step(_ delta: Int) -> KeyPress.Result {
        guard !items.isEmpty else { return .ignored }
        let current = items.firstIndex { $0.id == selection } ?? (delta > 0 ? -1 : items.count)
        let next = min(max(current + delta, 0), items.count - 1)
        selection = items[next].id
        return .handled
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

    @ViewBuilder
    private var emptyState: some View {
        VStack(spacing: 10) {
            Image(systemName: model.mode == .review ? "checkmark.seal.fill" : "sparkles")
                .font(.system(size: 46, weight: .semibold))
                .foregroundStyle(Theme.brand)
            Text(model.mode == .review ? "To Decide is empty" : (search.isEmpty ? "Inbox zero" : "No matches"))
                .font(.title3.weight(.semibold))
            Text(model.mode == .review ? "Finish the review to keep your streak." :
                    (search.isEmpty ? "Nothing waiting in your watched folders." : "Try another search."))
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 40)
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

    // MARK: - Destinations

    private var bucketPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("Where does it go?")
                    .font(.title3.weight(.semibold))
                Spacer()
                StatPill(value: model.inbox.count, label: "in inbox", symbol: "tray")
                StatPill(value: model.toDecide.count, label: "to decide", symbol: "questionmark.folder")
                StatPill(value: model.tidiedThisWeek, label: "tidied this week", symbol: "checkmark.circle")
            }
            .padding(.horizontal, 4)
            ScrollView {
                GlassGroup(spacing: 14) {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 172), spacing: 14)], spacing: 14) {
                        ForEach(Array(model.state.buckets.enumerated()), id: \.element.id) { index, bucket in
                            BucketTile(bucket: bucket, index: index)
                        }
                        TrashTile()
                        AddFolderTile()
                    }
                    .padding(4)
                }
            }
            .scrollIndicators(.never)
        }
    }

    // MARK: - Toast

    @ViewBuilder
    private var toast: some View {
        if let text = model.toast {
            HStack(spacing: 12) {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(.green)
                Text(text)
                    .lineLimit(2)
                Button("Undo") { model.undo() }
                    .glassButton()
                    .controlSize(.small)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .glassCapsule()
            .padding(.bottom, 22)
            .transition(.move(edge: .bottom).combined(with: .opacity))
        }
    }
}

// MARK: - Pieces

struct InboxRow: View {
    let item: InboxItem
    var selected = false
    @State private var hovering = false

    var body: some View {
        HStack(spacing: 12) {
            Image(nsImage: NSWorkspace.shared.icon(forFile: item.url.path))
                .resizable()
                .interpolation(.high)
                .frame(width: 34, height: 34)
            VStack(alignment: .leading, spacing: 3) {
                Text(item.name)
                    .font(.body.weight(.medium))
                    .lineLimit(1)
                    .truncationMode(.middle)
                HStack(spacing: 6) {
                    Text(Theme.kindLabel(item))
                        .font(.system(size: 9, weight: .bold))
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1.5)
                        .foregroundStyle(Theme.kindColor(item.kind))
                        .background(Theme.kindColor(item.kind).opacity(0.15), in: Capsule())
                    Text(detail)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 0)
            if item.ageDays() >= 30 {
                Image(systemName: "hourglass")
                    .foregroundStyle(.orange)
                    .help("Waiting more than 30 days")
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(selected ? Color.accentColor.opacity(0.22) : (hovering ? Color.primary.opacity(0.06) : Color.clear)))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(selected ? Color.accentColor.opacity(0.65) : Color.clear, lineWidth: 1))
        .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .onHover { hovering = $0 }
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

    private var color: Color { Theme.bucketColor(index) }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                Image(systemName: bucket.symbol)
                    .font(.system(size: 19, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 42, height: 42)
                    .background(color.gradient, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                    .shadow(color: color.opacity(0.45), radius: 8, y: 4)
                Spacer()
                if index < 9 {
                    Text("\(index + 1)")
                        .font(.caption.monospaced().weight(.semibold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .glassCapsule()
                }
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(bucket.name)
                    .font(.headline)
                    .lineLimit(1)
                Text(Paths.abbreviate(bucket.url))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, minHeight: 116, alignment: .topLeading)
        .glassSurface(cornerRadius: 24, tint: targeted ? color : color.opacity(0.45), interactive: true)
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous)
            .strokeBorder(color, lineWidth: targeted ? 2.5 : 0))
        .scaleEffect(targeted ? 1.04 : 1)
        .animation(.spring(response: 0.3, dampingFraction: 0.7), value: targeted)
        .contentShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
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
        VStack(alignment: .leading, spacing: 12) {
            Image(systemName: "trash.fill")
                .font(.system(size: 19, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 42, height: 42)
                .background(Color.red.gradient, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text("Trash")
                    .font(.headline)
                Text("Undo or Put Back still works")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, minHeight: 116, alignment: .topLeading)
        .glassSurface(cornerRadius: 24, tint: targeted ? .red : nil, interactive: true)
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous)
            .strokeBorder(Color.red, lineWidth: targeted ? 2.5 : 0))
        .scaleEffect(targeted ? 1.04 : 1)
        .animation(.spring(response: 0.3, dampingFraction: 0.7), value: targeted)
        .dropDestination(for: URL.self) { urls, _ in
            model.trash(urls)
            return true
        } isTargeted: { targeted = $0 }
    }
}

struct AddFolderTile: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        Button {
            model.chooseBucketFolders()
        } label: {
            VStack(spacing: 8) {
                Image(systemName: "plus")
                    .font(.system(size: 22, weight: .semibold))
                Text("Add folder")
                    .font(.headline)
            }
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, minHeight: 116)
            .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(style: StrokeStyle(lineWidth: 1.5, dash: [6, 5]))
                .foregroundStyle(.secondary.opacity(0.6)))
            .contentShape(RoundedRectangle(cornerRadius: 24))
        }
        .buttonStyle(.plain)
    }
}

struct StreakPill: View {
    let weeks: Int

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "flame.fill")
                .foregroundStyle(weeks > 0 ? AnyShapeStyle(Theme.flame) : AnyShapeStyle(.secondary))
            Text("\(weeks)")
                .font(.callout.weight(.bold).monospacedDigit())
            Text("week streak")
                .font(.callout)
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .glassCapsule(tint: weeks > 0 ? .orange : nil)
        .help("Weekly reviews in a row")
    }
}

struct StatPill: View {
    let value: Int
    let label: String
    let symbol: String

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: symbol)
                .foregroundStyle(.secondary)
            Text("\(value)")
                .font(.callout.weight(.semibold).monospacedDigit())
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .glassCapsule()
    }
}

struct KeyHints: View {
    var body: some View {
        HStack(spacing: 10) {
            hint("1–9", "move")
            hint("Space", "preview")
            hint("⌫", "trash")
            hint("⌘Z", "undo")
            Spacer(minLength: 0)
        }
        .font(.caption)
        .foregroundStyle(.secondary)
    }

    private func hint(_ key: String, _ text: String) -> some View {
        HStack(spacing: 4) {
            Text(key)
                .font(.caption2.weight(.semibold).monospaced())
                .padding(.horizontal, 5)
                .padding(.vertical, 2)
                .background(RoundedRectangle(cornerRadius: 5).fill(Color.primary.opacity(0.08)))
                .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(Color.primary.opacity(0.15), lineWidth: 0.5))
            Text(text)
        }
    }
}

struct SuggestionBanner: View {
    let suggestion: RuleSuggestion
    @EnvironmentObject var model: AppModel

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "lightbulb.max.fill")
                .font(.title2)
                .foregroundStyle(.yellow)
            VStack(alignment: .leading, spacing: 1) {
                Text("Make it a rule?")
                    .font(.headline)
                Text(model.describe(suggestion))
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
            Spacer()
            Button("Not now") { model.dismiss(suggestion) }
                .glassButton()
            Button("Make it a rule") { model.accept(suggestion) }
                .glassButton(prominent: true)
                .tint(.orange)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .glassSurface(cornerRadius: 22, tint: .yellow)
    }
}

/// Groups glass shapes so they blend and morph together on macOS 26.
struct GlassGroup<Content: View>: View {
    var spacing: CGFloat = 14
    @ViewBuilder var content: Content

    var body: some View {
        #if compiler(>=6.2)
        if #available(macOS 26.0, *) {
            GlassEffectContainer(spacing: spacing) { content }
        } else {
            content
        }
        #else
        content
        #endif
    }
}
