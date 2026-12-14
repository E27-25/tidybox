import SwiftUI
import TidyCore

/// Shows what "Run rules" would do. Nothing moves until Apply.
struct PreviewSheet: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var skipped: Set<String> = []

    private var chosen: [PlannedMove] {
        model.preview.filter { !skipped.contains($0.id) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(model.preview.isEmpty ? "Nothing to tidy" : "The rules would move \(model.preview.count) item\(model.preview.count == 1 ? "" : "s")")
                .font(.title3.bold())
            if model.preview.isEmpty {
                Text("Your rules don't match anything in the inbox right now.")
                    .foregroundStyle(.secondary)
                Spacer()
            } else {
                Text("Untick anything you want to keep where it is. You can undo afterwards.")
                    .foregroundStyle(.secondary)
                List(model.preview) { move in
                    Toggle(isOn: Binding(
                        get: { !skipped.contains(move.id) },
                        set: { on in
                            if on { skipped.remove(move.id) } else { skipped.insert(move.id) }
                        })) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(move.item.name)
                                .lineLimit(1)
                                .truncationMode(.middle)
                            Text("→ \(model.destinationText(move)) · \(move.reason)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    }
                    .toggleStyle(.checkbox)
                }
                .listStyle(.inset)
            }
            HStack {
                Spacer()
                Button("Cancel") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button("Apply \(chosen.count)") {
                    model.apply(chosen)
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
                .disabled(chosen.isEmpty)
            }
        }
        .padding(20)
        .frame(width: 640, height: 480)
    }
}
