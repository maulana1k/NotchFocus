import AppKit
import Observation
import SwiftUI

/// Takes the clicks for one indicator item and reports when its content changes size.
private final class IndicatorHostingView: NSHostingView<AnyView> {
    var onClick: (() -> Void)?
    var onMenu: ((NSEvent) -> Void)?
    var onSizeChange: (() -> Void)?

    override func hitTest(_ point: NSPoint) -> NSView? { frame.contains(point) ? self : nil }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func mouseDown(with event: NSEvent) {}
    override func mouseUp(with event: NSEvent) { onClick?() }
    override func rightMouseDown(with event: NSEvent) { onMenu?(event) }

    override func invalidateIntrinsicContentSize() {
        super.invalidateIntrinsicContentSize()
        DispatchQueue.main.async { [weak self] in self?.onSizeChange?() }
    }
}

/// One borderless menu-bar-level window holding one item.
@MainActor
private struct IndicatorItem {
    let host: IndicatorHostingView
    let panel: NotchPanel

    init(_ view: some View) {
        host = IndicatorHostingView(rootView: AnyView(view
            .font(.system(size: 13, weight: .medium))
            .monospacedDigit()
            .foregroundStyle(.white)
            .shadow(color: .black.opacity(0.4), radius: 1)
            .padding(.horizontal, 4)
            .frame(maxHeight: .infinity)
            .fixedSize(horizontal: true, vertical: false)))
        host.sizingOptions = [.intrinsicContentSize]
        host.safeAreaRegions = []
        panel = NotchPanel(size: CGSize(width: 1, height: 32), contentView: host)
        panel.level = .statusBar  // under the main panel, which covers it when open
        panel.collectionBehavior = [.canJoinAllSpaces, .ignoresCycle]  // like a menu bar item, not over full screen
    }

    /// `x` gives the item's left edge from its width.
    func place(in notch: NSRect, x: (CGFloat) -> CGFloat) {
        let width = host.fittingSize.width
        let frame = NSRect(x: x(width), y: notch.minY, width: width, height: notch.height)
        if width > 0, panel.frame != frame { panel.setFrame(frame, display: true) }
    }
}

/// White items floating in the menu bar beside the notch: on the left, how many Claude
/// sessions are working; on the right, the timer with an icon for its mode.
/// Click toggles the panel; right-click shows Settings and Quit.
///
/// The left item hides itself when the frontmost app's menus reach it. Measuring the menus needs
/// the Accessibility permission; without it the item always shows.
@MainActor
final class NotchIndicator: NSObject {
    /// Clear of the notch's hover area, so reaching for an item does not open the panel.
    private static let gap: CGFloat = 12
    /// Clear space kept between the app's last menu and the Claude item.
    private static let menuMargin: CGFloat = 10
    private static let askedKey = "askedForAccessibility"

    private let model: AppModel
    private let panelController: NotchPanelController
    private let sessions: IndicatorItem
    private let timer: IndicatorItem
    /// So the panel's outside-click logic can ignore clicks on the items.
    var windows: [NSWindow] { [sessions.panel, timer.panel] }

    init(model: AppModel, panel panelController: NotchPanelController) {
        self.model = model
        self.panelController = panelController
        sessions = IndicatorItem(SessionsView(model: model))
        timer = IndicatorItem(TimerView(model: model))
        super.init()
        for item in [sessions, timer] {
            item.host.onClick = { [weak self] in self?.panelController.toggle() }
            item.host.onMenu = { [weak self, weak host = item.host] event in
                if let host { self?.showMenu(for: event, in: host) }
            }
            item.host.onSizeChange = { [weak self] in self?.layout() }
        }
        timer.panel.orderFrontRegardless()
        askForAccessibilityOnce()
    }

    /// Follows the session count and the display. Called once a second by `SessionMonitor`.
    func refresh() {
        layout()
        let fits = menusRightEdge().map { $0 + Self.menuMargin <= sessions.panel.frame.minX } ?? true
        if model.workingSessionCount == 0 || !fits {
            sessions.panel.orderOut(nil)
        } else if !sessions.panel.isVisible {
            sessions.panel.orderFrontRegardless()
        }
    }

    /// Where the frontmost app's last menu ends, or nil when it cannot be measured (no permission,
    /// this app is frontmost, or the app does not answer in time).
    private func menusRightEdge() -> CGFloat? {
        guard AXIsProcessTrusted(), let app = NSWorkspace.shared.frontmostApplication,
              app.processIdentifier != ProcessInfo.processInfo.processIdentifier else { return nil }
        let application = AXUIElementCreateApplication(app.processIdentifier)
        AXUIElementSetMessagingTimeout(application, 0.2)
        var bar: CFTypeRef?
        var children: CFTypeRef?
        guard AXUIElementCopyAttributeValue(application, kAXMenuBarAttribute as CFString, &bar) == .success,
              let bar, CFGetTypeID(bar) == AXUIElementGetTypeID(),
              AXUIElementCopyAttributeValue(bar as! AXUIElement, kAXChildrenAttribute as CFString, &children) == .success,
              let items = children as? [AXUIElement] else { return nil }
        var edge: CGFloat?
        for item in items {
            var position: CFTypeRef?
            var size: CFTypeRef?
            var origin = CGPoint.zero
            var extent = CGSize.zero
            guard AXUIElementCopyAttributeValue(item, kAXPositionAttribute as CFString, &position) == .success,
                  AXUIElementCopyAttributeValue(item, kAXSizeAttribute as CFString, &size) == .success,
                  let position, let size,
                  AXValueGetValue(position as! AXValue, .cgPoint, &origin),
                  AXValueGetValue(size as! AXValue, .cgSize, &extent) else { continue }
            edge = max(edge ?? 0, origin.x + extent.width)
        }
        return edge
    }

    /// The system's own prompt, shown once; the right-click menu can ask again.
    private func askForAccessibilityOnce() {
        guard !AXIsProcessTrusted(), !UserDefaults.standard.bool(forKey: Self.askedKey) else { return }
        UserDefaults.standard.set(true, forKey: Self.askedKey)
        requestAccessibility()
    }

    private func requestAccessibility() {
        _ = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
    }

    private func layout() {
        guard let screen = NotchGeometry.targetScreen() else { return }
        let notch = NotchGeometry.notchOrStandIn(on: screen)
        sessions.place(in: notch) { notch.minX - Self.gap - $0 }
        timer.place(in: notch) { _ in notch.maxX + Self.gap }
    }

    private func showMenu(for event: NSEvent, in view: NSView) {
        let menu = NSMenu()
        let settings = NSMenuItem(title: "Settings…", action: #selector(openSettings), keyEquivalent: ",")
        settings.target = self
        menu.addItem(settings)
        if !AXIsProcessTrusted() {
            let access = NSMenuItem(title: "Avoid Menu Overlap…", action: #selector(askForAccess), keyEquivalent: "")
            access.target = self
            menu.addItem(access)
        }
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Quit NotchFocus", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        NSMenu.popUpContextMenu(menu, with: event, for: view)
    }

    @objc private func askForAccess() { requestAccessibility() }

    @objc private func openSettings() {
        NSApp.activate()
        NSApp.sendAction(Selector(("showSettingsWindow:")), to: nil, from: nil)
    }
}

private struct SessionsView: View {
    let model: AppModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 4) {
            Mascot(animates: !reduceMotion).frame(width: 20, height: 17).offset(y: -1)
            Text("\(model.workingSessionCount)")
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(model.workingSessionCount) Claude sessions running")
    }
}

private struct TimerView: View {
    let model: AppModel

    var body: some View {
        let engine = model.engine
        TickView(isActive: engine.isRunning) { now in
            let elapsed = engine.elapsed(at: now)
            HStack(spacing: 5) {
                Image(systemName: engine.phase.symbol)
                if engine.phase != .idle { Text(TimeFormat.clock(elapsed)) }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Self.label(phase: engine.phase, running: engine.isRunning, elapsed: elapsed))
        }
    }

    private static func label(phase: TimerPhase, running: Bool, elapsed: TimeInterval) -> String {
        switch phase {
        case .idle: "Timer stopped"
        case .focus: "Focus session \(running ? "" : "paused at ")\(TimeFormat.spoken(elapsed))"
        case .rest: "Break \(running ? "" : "paused at ")\(TimeFormat.spoken(elapsed))"
        }
    }
}
