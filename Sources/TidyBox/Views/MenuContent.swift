import AppKit
import SwiftUI
import TidyCore

/// The glass panel that opens from the menu bar icon.
struct MenuPanel: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 0) {
                    Text("\(model.inbox.count)")
                        .font(.system(size: 44, weight: .bold, design: .rounded))
                        .foregroundStyle(Theme.brand)
                        .contentTransition(.numericText())
                    Text(model.inbox.count == 1 ? "file in your inbox" : "files in your inbox")
                        .foregroundStyle(.secondary)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 6) {
                    StreakPill(weeks: model.streak)
                    if model.reviewDue {
                        Label("Review due", systemImage: "calendar.badge.clock")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.orange)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .glassCapsule(tint: .orange)
                    }
                }
            }

            if model.inbox.isEmpty {
                Label("Inbox zero. Nice.", systemImage: "sparkles")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12)
                    .glassSurface(cornerRadius: 16)
            } else {
                VStack(spacing: 2) {
                    ForEach(model.inbox.prefix(5)) { item in
                        MiniRow(item: item)
                            .draggable(item.url)
                    }
                    if model.inbox.count > 5 {
                        Text("+ \(model.inbox.count - 5) more")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 8)
                            .padding(.top, 2)
                    }
                }
                .padding(6)
                .glassSurface(cornerRadius: 18)
            }

            GlassGroup(spacing: 8) {
                HStack(spacing: 8) {
                    Button {
                        show(.inbox)
                    } label: {
                        Label("Open board", systemImage: "square.grid.2x2.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .glassButton(prominent: true)
                    Button {
                        show(.inbox)
                        model.planRules()
                    } label: {
                        Label("Run rules", systemImage: "wand.and.stars")
                            .frame(maxWidth: .infinity)
                    }
                    .glassButton()
                }
                .controlSize(.large)
            }

            HStack(spacing: 8) {
                Button {
                    model.startReview()
                    show(.review)
                } label: {
                    Label("Review", systemImage: "checklist")
                }
                Button {
                    model.undo()
                } label: {
                    Label("Undo", systemImage: "arrow.uturn.backward")
                }
                Spacer()
                SettingsLink {
                    Image(systemName: "gearshape")
                }
                .help("Settings")
                Button {
                    NSApp.terminate(nil)
                } label: {
                    Image(systemName: "power")
                }
                .help("Quit TidyBox")
            }
            .glassButton()
        }
        .padding(18)
        .frame(width: 340)
    }

    private func show(_ mode: AppModel.BoardMode) {
        model.mode = mode
        openWindow(id: "board")
        NSApp.activate(ignoringOtherApps: true)
    }
}

struct MiniRow: View {
    let item: InboxItem

    var body: some View {
        HStack(spacing: 10) {
            Image(nsImage: NSWorkspace.shared.icon(forFile: item.url.path))
                .resizable()
                .frame(width: 22, height: 22)
            Text(item.name)
                .lineLimit(1)
                .truncationMode(.middle)
            Spacer(minLength: 4)
            Text(age)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .contentShape(Rectangle())
    }

    private var age: String {
        let d = item.ageDays()
        return d == 0 ? "today" : "\(d)d"
    }
}
