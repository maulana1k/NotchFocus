import AppKit

/// Where the notch is, and where panels hang from it.
@MainActor
enum NotchGeometry {
    /// The notched display if there is one, otherwise the main display.
    static func targetScreen() -> NSScreen? {
        NSScreen.screens.first { $0.safeAreaInsets.top > 0 } ?? NSScreen.main ?? NSScreen.screens.first
    }

    /// The physical notch in global coordinates; nil on a display without one.
    static func notchRect(on screen: NSScreen) -> NSRect? {
        let height = screen.safeAreaInsets.top
        guard height > 0, let left = screen.auxiliaryTopLeftArea, let right = screen.auxiliaryTopRightArea else { return nil }
        let width = right.minX - left.maxX
        return NSRect(x: screen.frame.midX - width / 2, y: screen.frame.maxY - height, width: width, height: height)
    }

    /// The notch plus a small margin, extended to the very top edge. Nil without a notch.
    static func hoverRect(on screen: NSScreen) -> NSRect? {
        guard let notch = notchRect(on: screen) else { return nil }
        return NSRect(x: notch.minX - 10, y: notch.minY - 2, width: notch.width + 20, height: notch.height + 2 + 10)
    }

    /// The notch, or a same-sized stand-in at top-center on a display without one.
    static func notchOrStandIn(on screen: NSScreen) -> NSRect {
        notchRect(on: screen) ?? NSRect(x: screen.frame.midX - 95, y: screen.frame.maxY - 32, width: 190, height: 32)
    }

    /// Top-center of the screen, hanging from the top edge.
    static func frame(size: CGSize, on screen: NSScreen) -> NSRect {
        NSRect(x: screen.frame.midX - size.width / 2, y: screen.frame.maxY - size.height,
               width: size.width, height: size.height)
    }
}
