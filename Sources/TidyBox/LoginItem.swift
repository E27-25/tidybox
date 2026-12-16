import AppKit
import ServiceManagement

/// "Open at login" through `SMAppService.mainApp`. It only works for the bundled app
/// (`scripts/bundle.sh`), not for `swift run`; demo mode keeps the setting in memory so
/// trying TidyBox never adds a login item.
@MainActor
final class LoginItem: ObservableObject {
    static let shared = LoginItem()

    @Published private(set) var isEnabled = false
    @Published private(set) var needsApproval = false
    @Published private(set) var lastError: String?

    private let simulated: Bool

    /// True when running from a .app bundle, where macOS can register the app as a login item.
    var isAvailable: Bool { simulated || Bundle.main.bundleURL.pathExtension == "app" }

    init(simulated: Bool = AppModel.demoRequested) {
        self.simulated = simulated
        refresh()
    }

    func refresh() {
        guard !simulated else { return }
        let status = SMAppService.mainApp.status
        isEnabled = status == .enabled || status == .requiresApproval
        needsApproval = status == .requiresApproval
    }

    func set(_ on: Bool) {
        lastError = nil
        if simulated {
            isEnabled = on
            return
        }
        guard isAvailable else { return }
        do {
            if on {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            lastError = error.localizedDescription
        }
        refresh()
    }

    func openSystemSettings() {
        SMAppService.openSystemSettingsLoginItems()
    }
}
