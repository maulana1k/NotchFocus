import AppKit
import Observation

/// Shows and hides the panel, and owns the hover,
/// click-outside and Esc behavior.
@MainActor
final class NotchPanelController {
    private static let leaveCloseDelay: Duration = .milliseconds(100)
    private static let exitAnimation: Duration = .milliseconds(700)

    private let model: AppModel
    private let mainPanel: NotchPanel
    /// Leaving only closes a panel the mouse has been in (or one opened by hovering), so
    /// one opened by shortcut or at launch doesn't vanish before it is reached.
    private var mouseHasEntered = false
    private var leaveCloseTask: Task<Void, Never>?
    private var monitors: [Any] = []
    private var screenObserver: NSObjectProtocol?

    /// The indicator's windows; clicks on them are the indicator's business, not "outside".
    var statusWindows: (@MainActor () -> [NSWindow])?

    init(model: AppModel) {
        self.model = model
        mainPanel = NotchPanel(size: PanelView.windowSize, content: PanelView(model: model))
        model.panelController = self
        installMonitors()
        screenObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.reposition() }
        }
    }

    // MARK: Show / hide

    func toggle() { model.isPanelPresented ? hide() : show() }

    func show(byHover: Bool = false) {
        guard !model.isPanelPresented else { return }
        cancelPending()
        mouseHasEntered = byHover
        reposition()
        mainPanel.orderFrontRegardless()
        // Key from the first frame: glass controls draw their live look (rim, depth) only in a key
        // window, and Esc needs it. The panel is non-activating, so the app stays inactive.
        mainPanel.makeKey()
        flip(\.isPanelPresented, to: true)
    }

    func hide() {
        guard model.isPanelPresented else { return }
        cancelPending()
        model.isPanelPresented = false
        Task {
            try? await Task.sleep(for: Self.exitAnimation)
            if !model.isPanelPresented { mainPanel.orderOut(nil) }
        }
    }

    func reposition() {
        guard let screen = NotchGeometry.targetScreen() else { return }
        model.notchSize = NotchGeometry.notchOrStandIn(on: screen).size
        mainPanel.setFrame(NotchGeometry.frame(size: PanelView.windowSize, on: screen), display: true)
    }

    /// Lets the hidden state render once so the change animates instead of appearing.
    private func flip(_ keyPath: ReferenceWritableKeyPath<AppModel, Bool>, to value: Bool) {
        Task {
            try? await Task.sleep(for: .milliseconds(16))
            model[keyPath: keyPath] = value
        }
    }

    // MARK: Mouse and keyboard

    private func installMonitors() {
        let masks: NSEvent.EventTypeMask = [.mouseMoved, .leftMouseDown, .rightMouseDown]
        if let global = NSEvent.addGlobalMonitorForEvents(matching: masks, handler: { [weak self] event in
            let type = event.type
            MainActor.assumeIsolated { self?.handleGlobal(type) }
        }) { monitors.append(global) }
        if let local = NSEvent.addLocalMonitorForEvents(matching: masks.union(.keyDown), handler: { [weak self] event in
            MainActor.assumeIsolated { self?.handleLocal(event) }
            return event
        }) { monitors.append(local) }
    }

    private func handleGlobal(_ type: NSEvent.EventType) {
        type == .mouseMoved ? mouseMoved() : outsideClick()
    }

    private func handleLocal(_ event: NSEvent) {
        switch event.type {
        case .mouseMoved:
            mouseMoved()
        case .leftMouseDown, .rightMouseDown:
            guard let window = event.window else { return outsideClick() }
            let ours = window === mainPanel
                || mainPanel.childWindows?.contains(window) == true
                || statusWindows?().contains(window) == true
            if !ours { outsideClick() }
        case .keyDown where event.keyCode == 53 && event.window === mainPanel:
            hide()
        default:
            break
        }
    }

    private func outsideClick() {
        guard model.isPanelPresented, !model.isPinned else { return }
        if isMouseInsidePanel { return }
        hide()
    }

    private var isMouseInsidePanel: Bool {
        let point = NSEvent.mouseLocation
        // The visible body: the window also has clear room around it for the opening bounce.
        var body = mainPanel.frame.insetBy(dx: PanelView.slack - 6, dy: 0)
        body.origin.y += PanelView.slack - 6
        body.size.height -= PanelView.slack - 12
        return body.contains(point) || mainPanel.childWindows?.isEmpty == false
    }

    private func mouseMoved() {
        let point = NSEvent.mouseLocation
        if model.isPanelPresented {
            if isMouseInsidePanel || hoverRect?.contains(point) == true {
                mouseHasEntered = true
                leaveCloseTask?.cancel()
                leaveCloseTask = nil
            } else if mouseHasEntered, !model.isPinned, !isTyping, leaveCloseTask == nil {
                leaveCloseTask = Task { [weak self] in
                    try? await Task.sleep(for: Self.leaveCloseDelay)
                    guard !Task.isCancelled, let self else { return }
                    self.leaveCloseTask = nil
                    if !self.isMouseInsidePanel, !self.model.isPinned, !self.isTyping { self.hide() }
                }
            }
        } else if let rect = hoverRect, rect.contains(point) {
            show(byHover: true)  // no delay: the notch expands the moment the pointer touches it
        }
    }

    private var hoverRect: NSRect? { NotchGeometry.targetScreen().flatMap(NotchGeometry.hoverRect) }

    /// Unsent text. A focused but empty field doesn't count: the new task field takes focus by itself.
    private var isTyping: Bool { (mainPanel.firstResponder as? NSText)?.string.isEmpty == false }

    private func cancelPending() {
        leaveCloseTask?.cancel()
        leaveCloseTask = nil
    }

    #if DEBUG
    /// Writes PNGs of the panels' own views so the UI can be checked without screen-recording permission.
    func snapshot(to directory: URL) async {
        show()
        try? await Task.sleep(for: .seconds(1.5))
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        guard let view = mainPanel.contentView, let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return }
        view.cacheDisplay(in: view.bounds, to: rep)
        try? rep.representation(using: .png, properties: [:])?.write(to: directory.appendingPathComponent("panel.png"))
    }
    #endif
}
