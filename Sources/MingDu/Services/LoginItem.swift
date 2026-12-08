import Combine
import ServiceManagement

final class LoginItem: ObservableObject {
    @Published private(set) var status = SMAppService.mainApp.status
    @Published private(set) var errorMessage: String?

    func refresh() {
        status = SMAppService.mainApp.status
        errorMessage = nil
    }

    func setEnabled(_ enabled: Bool) {
        refresh()
        if enabled && status == .requiresApproval {
            SMAppService.openSystemSettingsLoginItems()
            return
        }
        guard enabled != (status == .enabled) else { return }
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            errorMessage = error.localizedDescription
        }
        status = SMAppService.mainApp.status
        if status == .requiresApproval || enabled == (status == .enabled) { errorMessage = nil }
    }
}
