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
        .frame(width: 620, height: 440)
    }
}

struct FoldersSettings: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Destination folders. The first nine also get the keys 1–9 on the board.")
                .foregroundStyle(.secondary)
            List {
                ForEach($model.state.buckets) { $bucket in
                    HStack {
                        Image(systemName: bucket.symbol)
                            .frame(width: 20)
                        TextField("Name", text: $bucket.name)
                            .textFieldStyle(.plain)
                            .frame(width: 160)
                        Text(Paths.abbreviate(bucket.url))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                        Spacer()
                        Button {
                            model.removeBucket(bucket)
                        } label: {
                            Image(systemName: "minus.circle")
                        }
                        .buttonStyle(.borderless)
                        .help("Remove from TidyBox (the folder itself stays)")
                    }
                }
                .onMove { from, to in model.state.buckets.move(fromOffsets: from, toOffset: to) }
            }
            HStack {
                Button("Add folder…") { model.chooseBucketFolders() }
                Spacer()
                Text("Drag rows to reorder.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding()
    }
}

struct RulesSettings: View {
    @EnvironmentObject var model: AppModel
    @State private var word = ""
    @State private var bucketID: UUID?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Rules run from top to bottom; the first one that matches decides. Drag to reorder.")
                .foregroundStyle(.secondary)
            List {
                ForEach($model.state.rules) { $rule in
                    HStack(alignment: .top) {
                        Toggle("", isOn: $rule.enabled)
                            .labelsHidden()
                        VStack(alignment: .leading, spacing: 2) {
                            Text(rule.name)
                            Text(model.describe(rule))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        if rule.origin == .learned {
                            Text("learned")
                                .font(.caption2)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(.yellow.opacity(0.2), in: Capsule())
                        }
                        Button {
                            model.state.rules.removeAll { $0.id == rule.id }
                        } label: {
                            Image(systemName: "minus.circle")
                        }
                        .buttonStyle(.borderless)
                    }
                }
                .onMove { from, to in model.state.rules.move(fromOffsets: from, toOffset: to) }
            }
            HStack {
                Text("New rule: names with")
                TextField("word", text: $word)
                    .frame(width: 120)
                Text("go to")
                Picker("", selection: $bucketID) {
                    Text("Choose…").tag(UUID?.none)
                    ForEach(model.state.buckets) { Text($0.name).tag(UUID?.some($0.id)) }
                }
                .labelsHidden()
                .frame(width: 150)
                Button("Add") {
                    if let id = bucketID {
                        model.addWordRule(word: word, bucketID: id)
                        word = ""
                    }
                }
                .disabled(word.trimmingCharacters(in: .whitespaces).isEmpty || bucketID == nil)
            }
            Button("Show settings file in Finder") { model.revealStateFile() }
                .buttonStyle(.link)
        }
        .padding()
    }
}

struct GeneralSettings: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        Form {
            Section("Automation") {
                Toggle("Tidy automatically when new files arrive", isOn: $model.state.settings.autoRun)
                Toggle("Send exact duplicates to the Trash when rules run", isOn: $model.state.settings.trashDuplicates)
            }
            Section("Weekly review") {
                Picker("Review day", selection: $model.state.settings.reviewWeekday) {
                    ForEach(1...7, id: \.self) { day in
                        Text(Calendar.current.weekdaySymbols[day - 1]).tag(day)
                    }
                }
                Stepper("Reminder at \(model.state.settings.reviewHour):00",
                        value: $model.state.settings.reviewHour, in: 0...23)
                Toggle("Remind me with a notification", isOn: $model.state.settings.notifications)
            }
            Section("Watched folders (your inbox)") {
                ForEach(model.state.settings.watchedFolders, id: \.self) { path in
                    HStack {
                        Text(Paths.abbreviate(Paths.expand(path)))
                        Spacer()
                        Button {
                            model.state.settings.watchedFolders.removeAll { $0 == path }
                            model.restartWatching()
                            model.refresh()
                        } label: {
                            Image(systemName: "minus.circle")
                        }
                        .buttonStyle(.borderless)
                    }
                }
                Button("Add folder…") { model.chooseWatchedFolder() }
                LabeledContent("To Decide folder", value: Paths.abbreviate(model.state.settings.toDecideURL))
            }
        }
        .formStyle(.grouped)
    }
}
