import AppKit
import SwiftUI

/// Borderless, non-activating panel that hangs from the top edge over the menu bar.
class NotchPanel: NSPanel {
    convenience init<Content: View>(size: CGSize, content: Content) {
        let host = NSHostingView(rootView: content.ignoresSafeArea())
        host.sizingOptions = []
        host.safeAreaRegions = []
        self.init(size: size, contentView: host)
    }

    init(size: CGSize, contentView view: NSView) {
        super.init(contentRect: NSRect(origin: .zero, size: size),
                   styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        appearance = NSAppearance(named: .darkAqua)
        isMovable = false
        animationBehavior = .none  // our own grow animation, not the system window zoom
        isReleasedWhenClosed = false
        hidesOnDeactivate = false
        level = NSWindow.Level(rawValue: NSWindow.Level.statusBar.rawValue + 1)
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        contentView = view
    }

    /// Needed so text fields can take keyboard input; being non-activating, it never activates the app.
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    /// Let the panel overlap the menu bar instead of being pushed below it.
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }
}
