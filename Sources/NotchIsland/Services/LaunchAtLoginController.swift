import Foundation
import NotchIslandCore
import Observation
import ServiceManagement

@MainActor
@Observable
final class LaunchAtLoginController {
    private static let didInitializeKey = "NotchIsland.didInitializeLaunchAtLogin"

    private(set) var isEnabled: Bool = false
    private(set) var requiresSystemApproval: Bool = false
    private(set) var lastError: String?

    private let service = SMAppService.mainApp
    private let launchAgentURL: URL

    init() {
        let agentsDir = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/LaunchAgents", isDirectory: true)
        self.launchAgentURL = agentsDir
            .appendingPathComponent("\(LaunchAgentPlistBuilder.defaultLabel).plist")
        refreshStatus()
    }

    func configureDefaultOnLaunch() {
        refreshStatus()
        if !UserDefaults.standard.bool(forKey: Self.didInitializeKey) {
            UserDefaults.standard.set(true, forKey: Self.didInitializeKey)
            setEnabled(true)
            return
        }

        // If using LaunchAgent fallback and the .app moved (e.g. build/ -> /Applications/), update the path.
        if FileManager.default.fileExists(atPath: launchAgentURL.path),
           let currentPath = currentAppBundlePath(),
           !launchAgentMatches(appBundlePath: currentPath) {
            writeLaunchAgent(appBundlePath: currentPath)
            refreshStatus()
        }
    }

    func toggle() {
        setEnabled(!isEnabled)
    }

    func setEnabled(_ enabled: Bool) {
        lastError = nil
        if enabled {
            do {
                try service.register()
                let status = service.status
                if status == .enabled || status == .requiresApproval {
                    removeLaunchAgentIfPresent()
                    refreshStatus()
                    return
                }
            } catch {
                lastError = error.localizedDescription
            }

            if let bundlePath = currentAppBundlePath() {
                if writeLaunchAgent(appBundlePath: bundlePath) {
                    lastError = nil
                }
            }
        } else {
            try? service.unregister()
            removeLaunchAgentIfPresent()
        }
        refreshStatus()
    }

    func refreshStatus() {
        let status = service.status
        let agentExists = FileManager.default.fileExists(atPath: launchAgentURL.path)
        requiresSystemApproval = (status == .requiresApproval)
        isEnabled = (status == .enabled || status == .requiresApproval || agentExists)
    }

    func openLoginItemsSettings() {
        SMAppService.openSystemSettingsLoginItems()
    }

    private func currentAppBundlePath() -> String? {
        let url = Bundle.main.bundleURL
        guard url.pathExtension == "app" else { return nil }
        return url.path
    }

    @discardableResult
    private func writeLaunchAgent(appBundlePath: String) -> Bool {
        let xml = LaunchAgentPlistBuilder.makePlistXML(
            label: LaunchAgentPlistBuilder.defaultLabel,
            appBundlePath: appBundlePath
        )
        guard let data = xml.data(using: .utf8) else { return false }
        do {
            try FileManager.default.createDirectory(
                at: launchAgentURL.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            try data.write(to: launchAgentURL, options: [.atomic])
            return true
        } catch {
            lastError = error.localizedDescription
            return false
        }
    }

    private func removeLaunchAgentIfPresent() {
        guard FileManager.default.fileExists(atPath: launchAgentURL.path) else { return }
        try? FileManager.default.removeItem(at: launchAgentURL)
    }

    private func launchAgentMatches(appBundlePath: String) -> Bool {
        guard let data = try? Data(contentsOf: launchAgentURL),
              let plist = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
              let args = plist["ProgramArguments"] as? [String],
              args.count >= 3 else {
            return false
        }
        return args[2] == appBundlePath
    }
}
