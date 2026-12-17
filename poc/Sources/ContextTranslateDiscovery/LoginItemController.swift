import Foundation
import ServiceManagement

/// Wraps `SMAppService.mainApp` for the "Open at login" setting.
/// The state always comes from the system, not from UserDefaults.
@MainActor
final class LoginItemController: ObservableObject {
    @Published private(set) var isEnabled = false
    @Published private(set) var requiresApproval = false
    @Published private(set) var errorMessage: String?

    /// Login items only work when the process runs from a .app bundle.
    let isAvailable: Bool

    init(bundleURL: URL = Bundle.main.bundleURL) {
        isAvailable = bundleURL.pathExtension == "app"
        refresh()
    }

    func refresh() {
        guard isAvailable else {
            isEnabled = false
            requiresApproval = false
            return
        }

        let status = SMAppService.mainApp.status
        isEnabled = status == .enabled || status == .requiresApproval
        requiresApproval = status == .requiresApproval
    }

    func setEnabled(_ enabled: Bool) {
        guard isAvailable else {
            return
        }

        errorMessage = nil
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            errorMessage = error.localizedDescription
        }
        refresh()
    }

    func openLoginItemsSettings() {
        SMAppService.openSystemSettingsLoginItems()
    }
}
