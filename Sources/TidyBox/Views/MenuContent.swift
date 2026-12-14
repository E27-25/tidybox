import AppKit
import SwiftUI
import TidyCore

/// The menu that drops down from the menu bar icon.
struct MenuContent: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Button("Open board") { show(.inbox) }
            .keyboardShortcut("b")
        Button(model.reviewDue ? "Weekly review (due)" : "Weekly review") {
            model.startReview()
            show(.review)
        }
        Button("Run rules…") {
            show(.inbox)
            model.planRules()
        }

        Divider()

        Text("\(model.inbox.count) in your inbox · \(model.toDecide.count) to decide")
        Text("Streak: \(model.streak) week\(model.streak == 1 ? "" : "s")")
        if !model.suggestions.isEmpty {
            Button("\(model.suggestions.count) rule idea\(model.suggestions.count == 1 ? "" : "s")…") { show(.inbox) }
        }

        Divider()

        Button("Undo last move") { model.undo() }
        SettingsLink { Text("Settings…") }
            .keyboardShortcut(",")
        Button("Quit TidyBox") { NSApp.terminate(nil) }
            .keyboardShortcut("q")
    }

    private func show(_ mode: AppModel.BoardMode) {
        model.mode = mode
        openWindow(id: "board")
        NSApp.activate(ignoringOtherApps: true)
    }
}
