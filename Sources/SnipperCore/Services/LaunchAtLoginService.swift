import Combine
import Foundation
import ServiceManagement

@MainActor
public final class LaunchAtLoginService: ObservableObject {
    @Published public private(set) var isEnabled: Bool = false
    @Published public private(set) var requiresApproval: Bool = false
    @Published public private(set) var errorMessage: String?

    public var isSupportedEnvironment: Bool {
        Bundle.main.bundleURL.pathExtension == "app"
    }

    public init() {
        refresh()
    }

    public func refresh() {
        guard isSupportedEnvironment else {
            isEnabled = false
            requiresApproval = false
            return
        }

        let status = SMAppService.mainApp.status
        isEnabled = (status == .enabled)
        requiresApproval = (status == .requiresApproval)
    }

    public func setEnabled(_ enabled: Bool, language: AppLanguage = .system) {
        errorMessage = nil

        guard isSupportedEnvironment else {
            isEnabled = false
            requiresApproval = false
            errorMessage = L10n.string("settings.launch_at_login.app_only", language: language)
            return
        }

        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            refresh()
            if enabled && requiresApproval {
                SMAppService.openSystemSettingsLoginItems()
            }
        } catch {
            refresh()
            errorMessage = error.localizedDescription
        }
    }

    public func openLoginItemsSettings() {
        SMAppService.openSystemSettingsLoginItems()
    }
}
