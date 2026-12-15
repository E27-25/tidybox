import AppKit
import QuickLook
import SwiftUI
import TidyCore

/// The Quick Sort overlay: search, the waiting files, a preview, and every destination with its shortcut.
struct QuickSortView: View {
    @ObservedObject var model: AppModel
    @ObservedObject var state: QuickSortState
    let controller: QuickSortController
    @FocusState private var searchFocused: Bool

    private var items: [InboxItem] { state.items(in: model) }
    private var selected: InboxItem? { state.selected(in: model) }

    var body: some View {
        VStack(spacing: 0) {
            searchBar
            Hairline()
            HStack(spacing: 0) {
                fileList
                    .frame(width: 410)
                Hairline(vertical: true)
                preview
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .frame(height: 236)
            Hairline()
            destinations
            Hairline()
            footer
        }
        .frame(width: QuickSortController.size.width, height: QuickSortController.size.height)
        .quickLookPreview($state.quickLook)
        .onAppear { searchFocused = true }
        .onChange(of: state.openCount) { _, _ in searchFocused = true }
        .animation(.snappy(duration: 0.2), value: model.toast)
    }

    // MARK: Search

    private var searchBar: some View {
        HStack(spacing: 12) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 20, weight: .medium))
                .foregroundStyle(.secondary)
            TextField("Search \(state.scope.rawValue)", text: $state.query)
                .textFieldStyle(.plain)
                .font(.system(size: 22, weight: .regular))
                .focused($searchFocused)
            ScopeSwitch(state: state, model: model) { controller.switchScope() }
        }
        .padding(.horizontal, 20)
        .frame(height: 60)
    }

    // MARK: Files

    @ViewBuilder
    private var fileList: some View {
        if items.isEmpty {
            VStack(spacing: 6) {
                Image(systemName: state.query.isEmpty ? "checkmark.circle" : "magnifyingglass")
                    .font(.system(size: 30, weight: .light))
                    .foregroundStyle(.secondary)
                Text(state.query.isEmpty ? "Nothing waiting" : "No matches")
                    .font(.headline)
                Text(state.query.isEmpty ? "Your \(state.scope.rawValue.lowercased()) is clear." : "Try another name.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 2) {
                        ForEach(items) { item in
                            QuickRow(item: item, selected: item.id == selected?.id)
                                .id(item.id)
                                .onTapGesture(count: 2) { model.open(item.url) }
                                .onTapGesture { state.selectedID = item.id }
                                .draggable(item.url)
                        }
                    }
                    .padding(8)
                }
                .scrollIndicators(.never)
                .onChange(of: state.selectedID) { _, id in
                    if let id { proxy.scrollTo(id) }
                }
            }
        }
    }

    // MARK: Preview

    @ViewBuilder
    private var preview: some View {
        if let item = selected {
            VStack(spacing: 10) {
                Thumbnail(url: item.url)
                    .frame(height: 104)
                VStack(spacing: 2) {
                    Text(item.name)
                        .font(.callout.weight(.semibold))
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                    Text("\(item.kindDescription) · \(Format.size(item.size)) · \(item.locationName)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
                suggestion(for: item)
            }
            .padding(14)
        } else {
            Color.clear
        }
    }

    @ViewBuilder
    private func suggestion(for item: InboxItem) -> some View {
        if let move = model.suggestedMove(for: item) {
            Button {
                controller.acceptSuggestion()
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: model.symbol(for: move))
                        .foregroundStyle(move.destination == .trash ? Color.red : Color.accentColor)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(move.destination == .trash ? "Move to Trash" : "Move to \(model.shortDestination(move))")
                            .font(.callout.weight(.medium))
                        Text(move.reason)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 4)
                    KeyCap("⏎")
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color.accentColor.opacity(0.14)))
                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Color.accentColor.opacity(0.35)))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        } else {
            Text("No rule matches. Pick a folder below.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
        }
    }

    // MARK: Destinations

    private var destinations: some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 6), count: 4)
        return LazyVGrid(columns: columns, spacing: 6) {
            ForEach(Array(model.destinations.prefix(9).enumerated()), id: \.element.id) { index, bucket in
                DestinationChip(title: bucket.name, symbol: bucket.symbol, key: "⌘\(index + 1)") {
                    controller.move(toDestination: index)
                } onDrop: { urls in
                    controller.move(urls, to: bucket)
                }
            }
            DestinationChip(title: "To Decide", symbol: "questionmark.folder", key: "⌘0") {
                controller.moveToDecide()
            } onDrop: { urls in
                model.moveToDecide(urls)
            }
            DestinationChip(title: "Trash", symbol: "trash", key: "⌘⌫", destructive: true) {
                controller.trash()
            } onDrop: { urls in
                model.trash(urls)
            }
        }
        .padding(10)
    }

    // MARK: Footer

    private var footer: some View {
        HStack(spacing: 14) {
            if let toast = model.toast {
                Label(toast, systemImage: "checkmark.circle.fill")
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .transition(.opacity)
                Button("Undo") { model.undo() }
                    .buttonStyle(.link)
            } else {
                Hint(keys: "↑↓", text: "Select")
                Hint(keys: "⏎", text: "Suggested")
                Hint(keys: "⌘Y", text: "Quick Look")
                Hint(keys: "⌘Z", text: "Undo")
                Hint(keys: "⇥", text: "Inbox / To Decide")
            }
            Spacer(minLength: 0)
            Hint(keys: "esc", text: "Close")
        }
        .font(.caption)
        .foregroundStyle(.secondary)
        .padding(.horizontal, 16)
        .frame(height: 34)
    }
}

// MARK: - Pieces

/// A hairline that reads well on glass.
private struct Hairline: View {
    var vertical = false

    var body: some View {
        Rectangle()
            .fill(Color.primary.opacity(0.1))
            .frame(width: vertical ? 1 : nil, height: vertical ? nil : 1)
    }
}

private struct ScopeSwitch: View {
    @ObservedObject var state: QuickSortState
    @ObservedObject var model: AppModel
    let toggle: () -> Void

    var body: some View {
        HStack(spacing: 2) {
            segment(.inbox, count: model.inbox.count)
            segment(.toDecide, count: model.toDecide.count)
        }
        .padding(3)
        .background(Capsule().fill(Color.primary.opacity(0.07)))
    }

    private func segment(_ scope: QuickSortState.Scope, count: Int) -> some View {
        let on = state.scope == scope
        return Button {
            if !on { toggle() }
        } label: {
            HStack(spacing: 5) {
                Text(scope.rawValue)
                Text("\(count)")
                    .monospacedDigit()
                    .foregroundStyle(on ? Color.white.opacity(0.85) : Color.secondary)
            }
            .font(.callout.weight(.medium))
            .foregroundStyle(on ? Color.white : Color.primary)
            .padding(.horizontal, 11)
            .padding(.vertical, 4)
            .background(Capsule().fill(on ? Color.accentColor : Color.clear))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}

private struct QuickRow: View {
    let item: InboxItem
    let selected: Bool

    var body: some View {
        HStack(spacing: 10) {
            FileIcon(url: item.url, size: 28)
            VStack(alignment: .leading, spacing: 1) {
                Text(item.name)
                    .font(.body.weight(.medium))
                    .lineLimit(1)
                    .truncationMode(.middle)
                Text("\(item.locationName) · \(Format.added(item.created)) · \(Format.size(item.size))")
                    .font(.caption)
                    .foregroundStyle(selected ? Color.white.opacity(0.8) : Color.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .foregroundStyle(selected ? Color.white : Color.primary)
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(RoundedRectangle(cornerRadius: 9, style: .continuous)
            .fill(selected ? Color.accentColor : Color.clear))
        .contentShape(Rectangle())
    }
}

private struct DestinationChip: View {
    let title: String
    let symbol: String
    let key: String
    var destructive = false
    let action: () -> Void
    let onDrop: ([URL]) -> Void
    @State private var hovering = false
    @State private var targeted = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: symbol)
                    .foregroundStyle(destructive ? Color.red : Color.accentColor)
                    .frame(width: 18)
                Text(title)
                    .lineLimit(1)
                Spacer(minLength: 4)
                Text(key)
                    .font(.caption.monospaced())
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 10)
            .frame(height: 34)
            .background(RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(Color.primary.opacity(targeted ? 0.16 : (hovering ? 0.10 : 0.05))))
            .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous)
                .strokeBorder(targeted ? Color.accentColor : Color.primary.opacity(0.06), lineWidth: targeted ? 2 : 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .dropDestination(for: URL.self) { urls, _ in
            onDrop(urls)
            return true
        } isTargeted: { targeted = $0 }
    }
}

private struct Hint: View {
    let keys: String
    let text: String

    var body: some View {
        HStack(spacing: 5) {
            KeyCap(keys)
            Text(text)
        }
    }
}

struct KeyCap: View {
    let text: String

    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .font(.caption2.weight(.semibold))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 5)
            .padding(.vertical, 1.5)
            .background(RoundedRectangle(cornerRadius: 4, style: .continuous).fill(Color.primary.opacity(0.08)))
            .overlay(RoundedRectangle(cornerRadius: 4, style: .continuous).strokeBorder(Color.primary.opacity(0.12), lineWidth: 0.5))
    }
}
