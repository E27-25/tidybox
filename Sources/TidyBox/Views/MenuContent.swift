import AppKit
import SwiftUI
import TidyCore

/// The panel that opens from the menu bar icon, laid out like a native menu.
/// Files in it can be dragged straight into Finder or onto a folder.
struct MenuPanel: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .firstTextBaseline) {
                    Text("TidyBox")
                        .font(.headline)
                    Spacer()
                    Text("\(Format.items(model.inbox.count)) in Inbox")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
                HStack(spacing: 5) {
                    Image(systemName: "flame.fill")
                        .foregroundStyle(model.streak > 0 ? Color.orange : Color.secondary)
                    Text(model.streak == 1 ? "1-week streak" : "\(model.streak)-week streak")
                    if model.reviewDue {
                        Text("·")
                        Text("Review due")
                            .foregroundStyle(.orange)
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 14)
            .padding(.top, 12)
            .padding(.bottom, 9)

            Divider().padding(.horizontal, 10)

            if model.inbox.isEmpty {
                Text("Nothing waiting. Inbox zero.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
            } else {
                Text("Waiting in Inbox")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 14)
                    .padding(.top, 8)
                    .padding(.bottom, 2)
                VStack(spacing: 0) {
                    ForEach(model.inbox.prefix(5)) { item in
                        MiniRow(item: item)
                            .draggable(item.url)
                    }
                    if model.inbox.count > 5 {
                        Button {
                            show()
                        } label: {
                            MenuRowLabel("Show All \(model.inbox.count) Items…", symbol: "ellipsis")
                        }
                    }
                }
                .padding(.horizontal, 5)
                .padding(.bottom, 5)
            }

            Divider().padding(.horizontal, 10)

            VStack(spacing: 0) {
                Button {
                    QuickSortController.shared.show()
                } label: {
                    MenuRowLabel("Quick Sort", symbol: "rectangle.and.text.magnifyingglass",
                                 shortcut: HotKeyPreset.current == .off ? nil : HotKeyPreset.current.symbol)
                }
                Button {
                    show()
                } label: {
                    MenuRowLabel("Open TidyBox", symbol: "macwindow", shortcut: "⌘O")
                }
                .keyboardShortcut("o")
                Button {
                    show()
                    model.planRules()
                } label: {
                    MenuRowLabel("Run Rules…", symbol: "wand.and.stars")
                }
                Button {
                    model.startReview()
                    show()
                } label: {
                    MenuRowLabel("Weekly Review", symbol: "checklist")
                }
                Button {
                    model.undo()
                } label: {
                    MenuRowLabel("Undo Last Move", symbol: "arrow.uturn.backward")
                }
            }
            .padding(5)

            Divider().padding(.horizontal, 10)

            VStack(spacing: 0) {
                SettingsLink {
                    MenuRowLabel("Settings…", symbol: "gearshape", shortcut: "⌘,")
                }
                .keyboardShortcut(",")
                Button {
                    NSApp.terminate(nil)
                } label: {
                    MenuRowLabel("Quit TidyBox", symbol: "power", shortcut: "⌘Q")
                }
                .keyboardShortcut("q")
            }
            .padding(5)
        }
        .buttonStyle(MenuRowStyle())
        .frame(width: 290)
    }

    private func show() {
        openWindow(id: "board")
        NSApp.activate(ignoringOtherApps: true)
    }
}

struct MenuRowLabel: View {
    let title: String
    let symbol: String
    let shortcut: String?

    init(_ title: String, symbol: String, shortcut: String? = nil) {
        self.title = title
        self.symbol = symbol
        self.shortcut = shortcut
    }

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: symbol)
                .frame(width: 16)
            Text(title)
            Spacer(minLength: 8)
            if let shortcut {
                Text(shortcut)
                    .opacity(0.5)
            }
        }
    }
}

/// Highlights the row in the accent colour on hover, like a real menu item.
struct MenuRowStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        Row(configuration: configuration)
    }

    private struct Row: View {
        let configuration: ButtonStyleConfiguration
        @Environment(\.isEnabled) private var isEnabled
        @State private var hovering = false

        var body: some View {
            let lit = hovering && isEnabled
            configuration.label
                .foregroundStyle(lit ? Color.white : Color.primary)
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .fill(lit ? Color.accentColor : Color.clear))
                .contentShape(Rectangle())
                .opacity(isEnabled ? (configuration.isPressed ? 0.8 : 1) : 0.4)
                .onHover { hovering = $0 }
        }
    }
}

struct MiniRow: View {
    let item: InboxItem
    @State private var hovering = false

    var body: some View {
        HStack(spacing: 8) {
            FileIcon(url: item.url)
            Text(item.name)
                .lineLimit(1)
                .truncationMode(.middle)
            Spacer(minLength: 6)
            Text(Format.shortAge(item.created))
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 4)
        .background(RoundedRectangle(cornerRadius: 5, style: .continuous)
            .fill(hovering ? Color.primary.opacity(0.08) : Color.clear))
        .contentShape(Rectangle())
        .onHover { hovering = $0 }
        .help("Drag into a folder, or open TidyBox to sort it")
    }
}
