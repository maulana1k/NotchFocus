import SwiftUI

/// Spacing for the panel, measured from the visible black body (not the window,
/// which is `ear` wider on each side).
enum Metrics {
    /// How far the top corners flare outward past the body.
    static let ear: CGFloat = 14
    /// Body wall to content, on the left, right and bottom.
    static let inset: CGFloat = 18
    /// Menu bar / notch band above the content.
    static let topBand: CGFloat = 46
    static let sectionGap: CGFloat = 8  // between the parts of the task list
    static let rowHeight: CGFloat = 32
    /// One height for the control rows (close and pin, new task field).
    static let fieldHeight: CGFloat = 30
    /// Window edge to content: the flare plus the inset.
    static var sidePadding: CGFloat { ear + inset }
    /// The panel's bottom corners, concentric with the new task field: outer minus padding is inner.
    static var panelRadius: CGFloat { fieldHeight / 2 + inset }
}
