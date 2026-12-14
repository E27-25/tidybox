import AppKit
import SwiftUI
import TidyCore

@main
struct TidyBoxApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @StateObject private var model = AppModel()

    var body: some Scene {
        MenuBarExtra {
            MenuContent()
                .environmentObject(model)
        } label: {
            Label {
                Text(model.inbox.isEmpty ? "" : "\(model.inbox.count)")
            } icon: {
                Image(systemName: model.menuBarSymbol)
            }
            .labelStyle(.titleAndIcon)
        }

        Window("TidyBox", id: "board") {
            BoardView()
                .environmentObject(model)
                .frame(minWidth: 820, minHeight: 520)
        }
        .defaultSize(width: 1080, height: 700)

        Settings {
            SettingsView()
                .environmentObject(model)
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        // Live in the menu bar only, with no Dock icon (also when started with `swift run`).
        NSApp.setActivationPolicy(.accessory)
        if let dir = Screenshots.outputDirectory {
            Task { @MainActor in await Screenshots.run(to: dir) }
        }
    }
}
