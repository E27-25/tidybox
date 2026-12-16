import AppKit
import SwiftUI
import TidyCore

/// Edits one rule, laid out like Mail's rule sheet: a name, "if all of these are true",
/// one row per condition, then where matching files go. A live count shows what it would pick up now.
struct RuleEditor: View {
    @EnvironmentObject var model: AppModel
    let title: String
    let save: (Rule) -> Void
    let cancel: () -> Void

    private let original: Rule
    @State private var rule: Rule
    @State private var rows: [ConditionRow.Model]

    init(rule: Rule, title: String, save: @escaping (Rule) -> Void, cancel: @escaping () -> Void) {
        self.title = title
        self.save = save
        self.cancel = cancel
        original = rule
        _rule = State(initialValue: rule)
        _rows = State(initialValue: rule.conditions.map(ConditionRow.Model.init))
    }

    /// The rule as it would be saved.
    private var edited: Rule {
        var r = rule
        r.conditions = rows.map(\.condition)
        // A built-in or learned rule you change becomes your own.
        if r.origin != .user, r != original { r.origin = .user }
        return r
    }

    private var matches: [InboxItem] {
        RuleEngine(rules: [], buckets: model.state.buckets).matching(edited, in: model.inbox)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(title)
                .font(.headline)

            LabeledContent("Name:") {
                TextField("Rule name", text: $rule.name)
                    .textFieldStyle(.roundedBorder)
            }
            .labeledContentStyle(.leadingColumn)

            VStack(alignment: .leading, spacing: 6) {
                Text("If all of these are true:")
                VStack(spacing: 6) {
                    ForEach($rows) { $row in
                        ConditionRow(row: $row, canRemove: rows.count > 1,
                                     remove: { rows.removeAll { $0.id == row.id } },
                                     add: { insert(after: row.id) })
                    }
                }
                .padding(10)
                .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Color.primary.opacity(0.04)))
                .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Color.primary.opacity(0.08)))
            }

            LabeledContent("Then:") {
                ActionPicker(action: $rule.action)
            }
            .labeledContentStyle(.leadingColumn)

            preview

            Spacer(minLength: 0)

            HStack {
                if let problem = edited.problem {
                    Label(problem, systemImage: "exclamationmark.circle")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button("Cancel", action: cancel)
                    .keyboardShortcut(.cancelAction)
                Button("OK") { save(edited) }
                    .keyboardShortcut(.defaultAction)
                    .disabled(edited.problem != nil)
            }
        }
        .padding(20)
        .frame(width: 640)
        .frame(minHeight: 400)
        .onAppear {
            if rows.isEmpty { insert(after: nil) }
        }
    }

    private var preview: some View {
        let found = edited.problem == nil ? matches : []
        return HStack(alignment: .firstTextBaseline, spacing: 6) {
            Image(systemName: "eye")
                .foregroundStyle(.secondary)
            if edited.problem != nil {
                Text("Finish the rule to see what it picks up.")
            } else if found.isEmpty {
                Text("Nothing in your Inbox matches right now.")
            } else {
                let names = found.prefix(3).map(\.name).joined(separator: ", ")
                Text("Matches \(Format.items(found.count)) in your Inbox now: ")
                    + Text(names + (found.count > 3 ? "…" : "")).foregroundStyle(.secondary)
            }
        }
        .font(.callout)
        .lineLimit(2)
    }

    private func insert(after id: UUID?) {
        let folder = model.state.settings.watchedFolders.first ?? "~/Downloads"
        let used = Set(rows.map(\.condition.field))
        let field = Condition.Field.allCases.first { !used.contains($0) } ?? .nameContains
        let row = ConditionRow.Model(Condition.starting(field, folder: folder))
        if let id, let i = rows.firstIndex(where: { $0.id == id }) {
            rows.insert(row, at: i + 1)
        } else {
            rows.append(row)
        }
    }
}

/// Labels in a fixed-width leading column, like a classic Mac form.
private struct LeadingColumnStyle: LabeledContentStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            configuration.label
                .frame(width: 50, alignment: .leading)
            configuration.content
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

private extension LabeledContentStyle where Self == LeadingColumnStyle {
    static var leadingColumn: LeadingColumnStyle { LeadingColumnStyle() }
}

/// One "field · value · − +" line.
struct ConditionRow: View {
    struct Model: Identifiable {
        let id = UUID()
        var condition: Condition
        /// What's typed in the extension field, kept as typed (the condition holds the parsed list).
        var extensionText: String

        init(_ condition: Condition) {
            self.condition = condition
            if case .extensionIn(let e) = condition {
                extensionText = e.joined(separator: ", ")
            } else {
                extensionText = ""
            }
        }
    }

    @EnvironmentObject var model: AppModel
    @Binding var row: Model
    let canRemove: Bool
    let remove: () -> Void
    let add: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            Picker("", selection: fieldBinding) {
                ForEach(Condition.Field.allCases) { Text($0.title).tag($0) }
            }
            .labelsHidden()
            .frame(width: 170)

            value
                .frame(maxWidth: .infinity, alignment: .leading)

            Button(action: remove) { Image(systemName: "minus") }
                .disabled(!canRemove)
                .help("Remove this condition")
            Button(action: add) { Image(systemName: "plus") }
                .help("Add a condition")
        }
        .controlSize(.regular)
    }

    private var fieldBinding: Binding<Condition.Field> {
        Binding(get: { row.condition.field }, set: { field in
            guard field != row.condition.field else { return }
            row = Model(.starting(field, folder: model.state.settings.watchedFolders.first ?? "~/Downloads"))
        })
    }

    @ViewBuilder
    private var value: some View {
        switch row.condition {
        case .kindIs(let kind):
            Picker("", selection: Binding(get: { kind }, set: { row.condition = .kindIs(kind: $0) })) {
                ForEach(FileKind.allCases, id: \.self) { Text($0.title).tag($0) }
            }
            .labelsHidden()
            .fixedSize()
        case .extensionIn:
            TextField("pdf, docx, key", text: Binding(get: { row.extensionText }, set: {
                row.extensionText = $0
                row.condition = .extensionIn(extensions: Condition.parseExtensions($0))
            }))
            .textFieldStyle(.roundedBorder)
        case .nameContains(let text):
            TextField("invoice", text: Binding(get: { text }, set: { row.condition = .nameContains(text: $0) }))
                .textFieldStyle(.roundedBorder)
        case .nameMatches(let pattern):
            TextField("^IMG_\\d+", text: Binding(get: { pattern }, set: { row.condition = .nameMatches(pattern: $0) }))
                .textFieldStyle(.roundedBorder)
                .font(.body.monospaced())
                .help("A regular expression, matched without regard to case")
        case .olderThanDays(let days):
            HStack(spacing: 6) {
                Text("at least")
                TextField("", value: Binding(get: { days }, set: { row.condition = .olderThanDays(days: max(0, $0)) }),
                          format: .number)
                    .textFieldStyle(.roundedBorder)
                    .multilineTextAlignment(.trailing)
                    .frame(width: 54)
                Stepper("", value: Binding(get: { days }, set: { row.condition = .olderThanDays(days: max(0, $0)) }),
                        in: 0...3650)
                    .labelsHidden()
                Text(days == 1 ? "day" : "days")
            }
        case .inFolder(let path):
            FolderPicker(path: Binding(get: { path }, set: { row.condition = .inFolder(path: $0) }))
        case .isFolder(let isFolder):
            Picker("", selection: Binding(get: { isFolder }, set: { row.condition = .isFolder(value: $0) })) {
                Text("a file").tag(false)
                Text("a folder").tag(true)
            }
            .labelsHidden()
            .fixedSize()
        }
    }
}

/// Watched folders first, then any other folder chosen with Other….
private struct FolderPicker: View {
    @EnvironmentObject var model: AppModel
    @Binding var path: String

    private static let other = "\u{0}other"

    var body: some View {
        let watched = model.state.settings.watchedFolders
        Picker("", selection: Binding(get: { path }, set: { new in
            if new == Self.other {
                if let url = model.chooseFolder(prompt: "Choose") { path = Paths.storagePath(url) }
            } else {
                path = new
            }
        })) {
            ForEach(watched, id: \.self) { Text(Paths.abbreviate(Paths.expand($0))).tag($0) }
            if !watched.contains(path) && !path.isEmpty {
                Text(Paths.abbreviate(Paths.expand(path))).tag(path)
            }
            Divider()
            Text("Other…").tag(Self.other)
        }
        .labelsHidden()
        .fixedSize()
    }
}

/// Move to one of your folders, to another folder, or to the Trash.
private struct ActionPicker: View {
    @EnvironmentObject var model: AppModel
    @Binding var action: RuleAction

    private enum Choice: Hashable {
        case bucket(UUID)
        case path(String)
        case trash
        case other
    }

    private var choice: Choice {
        switch action {
        case .moveToBucket(let id): return .bucket(id)
        case .trash: return .trash
        case .moveToPath(let p):
            let path = Paths.expand(p).standardizedFileURL.path
            if let b = model.state.buckets.first(where: { $0.url.standardizedFileURL.path == path }) { return .bucket(b.id) }
            return .path(p)
        }
    }

    var body: some View {
        Picker("", selection: Binding(get: { choice }, set: set)) {
            ForEach(model.state.buckets) { bucket in
                Label("Move to \(bucket.name)", systemImage: bucket.symbol).tag(Choice.bucket(bucket.id))
            }
            if case .path(let p) = choice {
                Label("Move to \(Paths.abbreviate(Paths.expand(p)))", systemImage: "folder").tag(Choice.path(p))
            }
            Text("Move to Other Folder…").tag(Choice.other)
            Divider()
            Label("Move to the Trash", systemImage: "trash").tag(Choice.trash)
        }
        .labelsHidden()
        .fixedSize()
    }

    private func set(_ new: Choice) {
        switch new {
        case .bucket(let id): action = .moveToBucket(id: id)
        case .path(let p): action = .moveToPath(path: p)
        case .trash: action = .trash
        case .other:
            if let url = model.chooseFolder(prompt: "Choose") { action = .moveToPath(path: Paths.storagePath(url)) }
        }
    }
}

extension FileKind {
    /// Finder-like names for the kind picker.
    var title: String {
        switch self {
        case .image: return "Image"
        case .document: return "Document"
        case .archive: return "Archive"
        case .video: return "Movie"
        case .audio: return "Music or audio"
        case .installer: return "Installer or app"
        case .code: return "Code"
        case .folder: return "Folder"
        case .other: return "Other"
        }
    }
}
