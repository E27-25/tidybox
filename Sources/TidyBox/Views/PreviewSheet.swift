import AppKit
import SwiftUI
import TidyCore

/// Shows what "Run Rules" would do. Nothing moves until you confirm.
struct PreviewSheet: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var skipped: Set<String> = []

    private var chosen: [PlannedMove] {
        model.preview.filter { !skipped.contains($0.id) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: 14) {
                Image(systemName: "wand.and.stars")
                    .font(.system(size: 26, weight: .regular))
                    .foregroundStyle(.tint)
                    .frame(width: 34)
                VStack(alignment: .leading, spacing: 3) {
                    Text(model.preview.isEmpty ? "Nothing to Tidy" : "Run Rules")
                        .font(.headline)
                    Text(model.preview.isEmpty
                         ? "Your rules don't match anything right now."
                         : "\(Format.items(model.preview.count)) match your rules. Uncheck anything you want to keep where it is.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(20)

            Table(model.preview) {
                TableColumn("") { move in
                    Toggle("", isOn: included(move))
                        .toggleStyle(.checkbox)
                        .labelsHidden()
                }
                .width(22)

                TableColumn("Name") { move in
                    HStack(spacing: 6) {
                        FileIcon(url: move.item.url)
                        Text(move.item.name)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                    .opacity(skipped.contains(move.id) ? 0.45 : 1)
                }
                .width(min: 170, ideal: 220)

                TableColumn("Rule") { move in
                    Text(move.reason)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .help(move.reason)
                }
                .width(min: 150, ideal: 260)

                TableColumn("Destination") { move in
                    Label(model.shortDestination(move), systemImage: model.symbol(for: move))
                        .foregroundStyle(move.destination == .trash ? Color.red : Color.primary)
                        .help(model.destinationText(move))
                }
                .width(min: 100, ideal: 130)
            }
            .tableStyle(.bordered(alternatesRowBackgrounds: true))
            .padding(.horizontal, 20)

            HStack {
                Text("Moves can be undone with ⌘Z. Trashed files stay in the Trash.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Cancel") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button(chosen.count == 1 ? "Move 1 Item" : "Move \(chosen.count) Items") {
                    model.apply(chosen)
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
                .disabled(chosen.isEmpty)
            }
            .padding(20)
        }
        .frame(minWidth: 680, idealWidth: 760, minHeight: 400, idealHeight: 440)
    }

    private func included(_ move: PlannedMove) -> Binding<Bool> {
        Binding(
            get: { !skipped.contains(move.id) },
            set: { on in
                if on { skipped.remove(move.id) } else { skipped.insert(move.id) }
            })
    }
}
