import SwiftUI
import TidyCore

struct SettingsView: View {
    var body: some View {
        TabView {
            FoldersSettings()
                .tabItem { Label("Folders", systemImage: "folder") }
            RulesSettings()
                .tabItem { Label("Rules", systemImage: "wand.and.stars") }
            GeneralSettings()
                .tabItem { Label("General", systemImage: "gearshape") }
        }
        .frame(width: 620, height: 460)
    }
}

/// The classic macOS list with + and − buttons underneath.
struct EditableListFooter: View {
    let add: (() -> Void)?
    let remove: () -> Void
    let canRemove: Bool
    var note: String?

    var body: some View {
        HStack(spacing: 0) {
            if let add {
                Button(action: add) {
                    Image(systemName: "plus").frame(width: 24, height: 20)
                }
                Divider().frame(height: 14)
            }
            Button(action: remove) {
                Image(systemName: "minus").frame(width: 24, height: 20)
            }
            .disabled(!canRemove)
            Spacer()
            if let note {
                Text(note)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .buttonStyle(.borderless)
    }
}

struct FoldersSettings: View {
    @EnvironmentObject var model: AppModel
    @State private var selected: UUID?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Destination folders")
                .font(.headline)
            Text("These appear in the sidebar. Drag files onto them, or press 1–9 for the first nine.")
                .font(.callout)
                .foregroundStyle(.secondary)
            List(selection: $selected) {
                ForEach($model.state.buckets) { $bucket in
                    HStack(spacing: 8) {
                        Image(systemName: bucket.symbol)
                            .foregroundStyle(.tint)
                            .frame(width: 18)
                        TextField("Name", text: $bucket.name)
                            .textFieldStyle(.plain)
                            .frame(width: 160)
                        Text(Paths.abbreviate(bucket.url))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                    .tag(bucket.id)
                }
                .onMove { from, to in model.state.buckets.move(fromOffsets: from, toOffset: to) }
            }
            .listStyle(.bordered(alternatesRowBackgrounds: true))
            EditableListFooter(add: { model.chooseBucketFolders() },
                               remove: removeSelected,
                               canRemove: selected != nil,
                               note: "Drag to reorder. Removing a folder here never deletes it.")
        }
        .padding(20)
    }

    private func removeSelected() {
        guard let id = selected, let bucket = model.state.buckets.first(where: { $0.id == id }) else { return }
        model.removeBucket(bucket)
        selected = nil
    }
}

struct RulesSettings: View {
    /// A rule open in the editor sheet.
    struct Editing: Identifiable {
        let id = UUID()
        var rule: Rule
        var isNew: Bool
    }

    @EnvironmentObject var model: AppModel
    @State private var selected: UUID?
    @State private var editing: Editing?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Rules")
                .font(.headline)
            Text("Checked rules run from top to bottom; the first match decides. Run Rules always shows a preview first.")
                .font(.callout)
                .foregroundStyle(.secondary)
            List(selection: $selected) {
                ForEach($model.state.rules) { $rule in
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Toggle("", isOn: $rule.enabled)
                            .toggleStyle(.checkbox)
                            .labelsHidden()
                        VStack(alignment: .leading, spacing: 2) {
                            Text(rule.name)
                            Text(model.describe(rule))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        if rule.origin == .learned {
                            Text("Learned")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 2)
                    .tag(rule.id)
                }
                .onMove { from, to in model.state.rules.move(fromOffsets: from, toOffset: to) }
            }
            .listStyle(.bordered(alternatesRowBackgrounds: true))
            .contextMenu(forSelectionType: UUID.self) { ids in
                if let id = ids.first {
                    Button("Edit Rule…") { edit(id) }
                    Button("Duplicate") { duplicate(id) }
                    Divider()
                    Button("Remove") { remove(id) }
                }
            } primaryAction: { ids in
                if let id = ids.first { edit(id) }
            }
            HStack {
                EditableListFooter(add: newRule, remove: { if let id = selected { remove(id) } },
                                   canRemove: selected != nil,
                                   note: "Double-click a rule to edit it. Drag to reorder.")
                Button("Edit…") { if let id = selected { edit(id) } }
                    .disabled(selected == nil)
            }
        }
        .padding(20)
        .sheet(item: $editing) { e in
            RuleEditor(rule: e.rule, title: e.isNew ? "New Rule" : "Edit Rule",
                       save: { save($0, isNew: e.isNew) }, cancel: { editing = nil })
                .environmentObject(model)
        }
    }

    private func newRule() {
        let first = model.destinations.first.map { RuleAction.moveToBucket(id: $0.id) } ?? .trash
        editing = Editing(rule: Rule(name: "", conditions: [], action: first), isNew: true)
    }

    private func edit(_ id: UUID) {
        guard let rule = model.state.rules.first(where: { $0.id == id }) else { return }
        editing = Editing(rule: rule, isNew: false)
    }

    private func duplicate(_ id: UUID) {
        guard let i = model.state.rules.firstIndex(where: { $0.id == id }) else { return }
        var copy = model.state.rules[i]
        copy.id = UUID()
        copy.name += " copy"
        copy.origin = .user
        model.state.rules.insert(copy, at: i + 1)
        selected = copy.id
    }

    private func remove(_ id: UUID) {
        model.state.rules.removeAll { $0.id == id }
        if selected == id { selected = nil }
    }

    private func save(_ rule: Rule, isNew: Bool) {
        if isNew {
            model.state.rules.insert(rule, at: 0)
        } else if let i = model.state.rules.firstIndex(where: { $0.id == rule.id }) {
            model.state.rules[i] = rule
        }
        selected = rule.id
        editing = nil
    }
}

struct GeneralSettings: View {
    @EnvironmentObject var model: AppModel
    @AppStorage("translucentWindow") private var translucent = true
    @ObservedObject private var login = LoginItem.shared

    var body: some View {
        Form {
            Section("Startup") {
                Toggle("Open TidyBox at login", isOn: Binding(get: { login.isEnabled }, set: { login.set($0) }))
                    .disabled(!login.isAvailable)
                if !login.isAvailable {
                    Text("Available when TidyBox runs as an app (scripts/bundle.sh), not with swift run.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else if login.needsApproval {
                    LabeledContent("macOS is waiting for your approval.") {
                        Button("Open Login Items…") { login.openSystemSettings() }
                            .controlSize(.small)
                    }
                    .font(.caption)
                } else if let error = login.lastError {
                    Text(error)
                        .font(.caption)
                        .foregroundStyle(.red)
                }
                Button("Show Welcome Window…") { SetupWindow.shared.show() }
            }
            Section("Quick Sort") {
                LabeledContent("Shortcut") {
                    ShortcutRecorder()
                }
                Toggle("Translucent main window", isOn: $translucent)
            }
            Section("Automation") {
                Toggle("Tidy automatically when new files arrive", isOn: $model.state.settings.autoRun)
                Toggle("Move exact duplicates to the Trash when rules run", isOn: $model.state.settings.trashDuplicates)
            }
            Section("Weekly review") {
                Picker("Review day", selection: $model.state.settings.reviewWeekday) {
                    ForEach(1...7, id: \.self) { day in
                        Text(Calendar.current.weekdaySymbols[day - 1]).tag(day)
                    }
                }
                Picker("Reminder time", selection: $model.state.settings.reviewHour) {
                    ForEach(0..<24, id: \.self) { hour in
                        Text(String(format: "%02d:00", hour)).tag(hour)
                    }
                }
                Toggle("Remind me with a notification", isOn: $model.state.settings.notifications)
            }
            Section("Inbox") {
                ForEach(model.state.settings.watchedFolders, id: \.self) { path in
                    LabeledContent(Paths.abbreviate(Paths.expand(path))) {
                        Button("Stop Watching") {
                            model.state.settings.watchedFolders.removeAll { $0 == path }
                            model.restartWatching()
                            model.refresh()
                        }
                        .controlSize(.small)
                    }
                }
                Button("Watch Another Folder…") { model.chooseWatchedFolder() }
                LabeledContent("To Decide folder", value: Paths.abbreviate(model.state.settings.toDecideURL))
            }
            Section {
                Button("Show Settings File in Finder") { model.revealStateFile() }
            }
        }
        .formStyle(.grouped)
        .onAppear { login.refresh() }
    }
}
