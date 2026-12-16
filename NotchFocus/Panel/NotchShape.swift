import SwiftUI

/// A black shape hanging from the top edge of its frame, like the notch itself: the
/// bottom corners are rounded, and the top corners flare outward (concave) into the
/// top edge. `width` is the body; the flares extend `ear` beyond it on each side.
struct NotchShape: Shape {
    var width: CGFloat
    var height: CGFloat
    var radius: CGFloat
    var ear: CGFloat = 0

    func path(in rect: CGRect) -> Path {
        let k: CGFloat = 0.5523  // quarter-circle Bezier constant
        let r = max(0, min(radius, height / 2, width / 2))
        let e = max(0, min(ear, height / 2))
        let x0 = rect.midX - width / 2, x1 = rect.midX + width / 2
        let top = rect.minY, bottom = rect.minY + height

        var p = Path()
        p.move(to: CGPoint(x: x0 - e, y: top))
        p.addLine(to: CGPoint(x: x1 + e, y: top))
        // top-right flare, curving out to the edge
        p.addCurve(to: CGPoint(x: x1, y: top + e),
                   control1: CGPoint(x: x1 + e - k * e, y: top),
                   control2: CGPoint(x: x1, y: top + e - k * e))
        p.addLine(to: CGPoint(x: x1, y: bottom - r))
        // bottom-right
        p.addCurve(to: CGPoint(x: x1 - r, y: bottom),
                   control1: CGPoint(x: x1, y: bottom - r + k * r),
                   control2: CGPoint(x: x1 - r + k * r, y: bottom))
        p.addLine(to: CGPoint(x: x0 + r, y: bottom))
        // bottom-left
        p.addCurve(to: CGPoint(x: x0, y: bottom - r),
                   control1: CGPoint(x: x0 + r - k * r, y: bottom),
                   control2: CGPoint(x: x0, y: bottom - r + k * r))
        p.addLine(to: CGPoint(x: x0, y: top + e))
        // top-left flare
        p.addCurve(to: CGPoint(x: x0 - e, y: top),
                   control1: CGPoint(x: x0, y: top + e - k * e),
                   control2: CGPoint(x: x0 - e + k * e, y: top))
        p.closeSubpath()
        return p
    }
}
