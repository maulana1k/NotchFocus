import AppKit
import KeyboardShortcuts
import ServiceManagement

extension KeyboardShortcuts.Name {
    nonisolated(unsafe) static let togglePanel = Self("togglePanel", default: .init(.space, modifiers: [.option]))
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let model: AppModel
    private let isHostingTests = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
    private var panel: NotchPanelController?
    private var indicator: NotchIndicator?
    private var sessionMonitor: SessionMonitor?

    override init() {
        // Unit tests run inside this app; keep them away from the user's real data.
        let store = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
            ? JSONStore(directory: FileManager.default.temporaryDirectory.appendingPathComponent("NotchFocus-hosted-tests"))
            : .applicationSupport
        #if DEBUG
        // Debug aids: NOTCHFOCUS_DEMO runs on sample data; NOTCHFOCUS_SNAPSHOT_DIR also renders PNGs and quits.
        let env = ProcessInfo.processInfo.environment
        if env["NOTCHFOCUS_SNAPSHOT_DIR"] != nil || env["NOTCHFOCUS_DEMO"] != nil {
            let scenario = env["NOTCHFOCUS_SCENARIO"] ?? "focus"
            let preview = AppModel.preview(phase: scenario == "break" ? .rest : .focus,
                                           elapsed: scenario == "break" ? 139 : 1062)
            preview.isPanelPresented = false
            model = preview
            super.init()
            return
        }
        #endif
        model = AppModel(store: store)
        super.init()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        guard !isHostingTests else { return }
        let panel = NotchPanelController(model: model)
        let indicator = NotchIndicator(model: model, panel: panel)
        panel.statusWindows = { [weak indicator] in indicator?.windows ?? [] }
        self.panel = panel
        self.indicator = indicator
        let notice = ClaudeNotice()
        sessionMonitor = SessionMonitor(
            model: model,
            onAlert: { title, alert, others in notice.show(title, alert, others: others) },
            onTick: { [weak indicator] in indicator?.refresh() })
        model.startObservingSystem()
        // Used by the install step; the same switch is in Settings as "Launch at login".
        if CommandLine.arguments.contains("--launch-at-login") {
            do { try SMAppService.mainApp.register() } catch { NSLog("Launch at login failed: %@", "\(error)") }
            NSLog("Launch at login status: %d", SMAppService.mainApp.status.rawValue)
        }
        #if DEBUG
        if let path = ProcessInfo.processInfo.environment["NOTCHFOCUS_SNAPSHOT_DIR"] {
            Task {
                await panel.snapshot(to: URL(fileURLWithPath: path))
                NSApp.terminate(nil)
            }
            return
        }
        #endif
        model.openPanelSoon(after: .milliseconds(600))  // open at launch, so after login or restart
        KeyboardShortcuts.onKeyUp(for: .togglePanel) { [weak panel] in
            MainActor.assumeIsolated { panel?.toggle() }
        }
    }
}
