import AppKit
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
        ZStack {
            AuroraBackground().opacity(0.7)
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 12) {
                    Image(systemName: "wand.and.stars")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 40, height: 40)
                        .background(Theme.brand, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(model.preview.isEmpty ? "Nothing to tidy" : "Ready to tidy \(model.preview.count) item\(model.preview.count == 1 ? "" : "s")")
                            .font(.title3.weight(.semibold))
                        Text(model.preview.isEmpty ? "Your rules don't match anything right now."
                                                   : "Untick anything you want to keep. You can undo afterwards.")
                            .foregroundStyle(.secondary)
                    }
                }
                ScrollView {
                    LazyVStack(spacing: 6) {
                        ForEach(model.preview) { move in
                            row(move)
                        }
                    }
                }
                .scrollIndicators(.never)
                HStack {
                    Spacer()
                    Button("Cancel") { dismiss() }
                        .glassButton()
                        .keyboardShortcut(.cancelAction)
                    Button("Apply \(chosen.count)") {
                        model.apply(chosen)
                        dismiss()
                    }
                    .glassButton(prominent: true)
                    .keyboardShortcut(.defaultAction)
                    .disabled(chosen.isEmpty)
                }
                .controlSize(.large)
            }
            .padding(22)
        }
        .frame(width: 660, height: 500)
        .presentationBackground(.thinMaterial)
    }

    private func row(_ move: PlannedMove) -> some View {
        let on = Binding(
            get: { !skipped.contains(move.id) },
            set: { value in
                if value { skipped.remove(move.id) } else { skipped.insert(move.id) }
            })
        return HStack(spacing: 12) {
            Toggle("", isOn: on)
                .toggleStyle(.checkbox)
                .labelsHidden()
            Image(nsImage: NSWorkspace.shared.icon(forFile: move.item.url.path))
                .resizable()
                .frame(width: 28, height: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(move.item.name)
                    .font(.body.weight(.medium))
                    .lineLimit(1)
                    .truncationMode(.middle)
                Text(move.reason)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 8)
            destinationChip(move)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .glassSurface(cornerRadius: 16)
        .opacity(on.wrappedValue ? 1 : 0.55)
    }

    private func destinationChip(_ move: PlannedMove) -> some View {
        let color = model.color(for: move.destination)
        return HStack(spacing: 5) {
            Image(systemName: "arrow.right")
                .font(.caption.weight(.bold))
            Text(model.shortDestination(move))
                .font(.caption.weight(.semibold))
                .lineLimit(1)
        }
        .foregroundStyle(color)
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(color.opacity(0.15), in: Capsule())
    }
}
