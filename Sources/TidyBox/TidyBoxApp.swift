import AppKit
import SwiftUI
import TidyCore

@main
struct TidyBoxApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @StateObject private var model = AppModel.shared

    var body: some Scene {
        MenuBarExtra {
            MenuPanel()
                .environmentObject(model)
        } label: {
            Label {
                Text(model.inbox.isEmpty ? "" : "\(model.inbox.count)")
            } icon: {
                Image(systemName: model.menuBarSymbol)
            }
            .labelStyle(.titleAndIcon)
        }
        .menuBarExtraStyle(.window)

        Window("TidyBox", id: "board") {
            MainWindow()
                .environmentObject(model)
                .frame(minWidth: 860, minHeight: 500)
        }
        .windowToolbarStyle(.unified)
        .defaultSize(width: 1100, height: 680)

        Settings {
            SettingsView()
                .environmentObject(model)
        }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        // Live in the menu bar only, with no Dock icon (also when started with `swift run`).
        NSApp.setActivationPolicy(.accessory)
        QuickSortController.shared.attach(AppModel.shared)
        HotKeyCenter.shared.action = { QuickSortController.shared.toggle() }
        if Screenshots.outputDirectory == nil {
            HotKeyCenter.shared.register()
            SetupWindow.shared.showIfNeeded(AppModel.shared)
        }
        if let dir = Screenshots.outputDirectory {
            Task { @MainActor in await Screenshots.run(to: dir) }
        }
    }
}
