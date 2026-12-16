import SwiftUI

/// Frosted Liquid Glass, solid black where it meets the notch so the two read as one,
/// then clearing so the blur shows.
private struct PanelBackdrop: View {
    var body: some View {
        ZStack {
            Rectangle()
                .fill(.clear)
                .glassEffect(.regular, in: Rectangle())
            LinearGradient(stops: [
                .init(color: .black, location: 0),
                .init(color: .black, location: 0.2),
                .init(color: .black.opacity(0.75), location: 0.45),
                .init(color: .black.opacity(0.35), location: 0.7),
                .init(color: .black.opacity(0), location: 1)
            ], startPoint: .top, endPoint: .bottom)
        }
    }
}

/// Spotlight's soft shadow around `shape`. Cut out under the shape itself: a fill there
/// would be what the glass blurs, instead of the desktop.
private struct OuterShadow: View {
    let shape: NotchShape

    var body: some View {
        shape.fill(.black)
            .shadow(color: .black.opacity(0.5), radius: 16, y: 8)
            .mask {
                Rectangle()
                    .padding(-PanelView.slack)
                    .overlay { shape.blendMode(.destinationOut) }
                    .compositingGroup()
            }
            .allowsHitTesting(false)
    }
}

/// Grows the backdrop from the notch to `size` as `progress` goes 0 to 1. A spring drives
/// `progress`, so it slows into both ends; sideways runs a little ahead of down, so it reads
/// as one bubble. Shape, fade and blur all follow `progress` and finish together.
private struct NotchGrow: ViewModifier, @preconcurrency Animatable {
    var progress: Double
    let notch: CGSize
    let size: CGSize
    let radius: CGFloat
    /// How far the top corners flare out; the body is narrower by this much each side.
    private let ear = Metrics.ear
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    private func smoothstep(_ x: Double) -> Double {
        let t = min(max(x, 0), 1)
        return t * t * (3 - 2 * t)
    }

    func body(content: Content) -> some View {
        if reduceMotion {
            let shape = NotchShape(width: size.width - 2 * ear, height: size.height, radius: radius, ear: ear)
            ZStack(alignment: .top) { PanelBackdrop(); content }
                .frame(width: size.width, height: size.height)
                .clipShape(shape)
                .background(OuterShadow(shape: shape))
                .opacity(progress)
        } else {
            // Past 1 is the spring's bounce, which swells the shape.
            let p = min(max(progress, 0), 1)
            let swell = max(progress - 1, 0)
            let wide = 1 - pow(1 - p, 1.8) + swell
            let tall = p + swell
            let reveal = smoothstep((p - 0.15) / 0.85)
            // The corners go from the notch's pill, to very round while wide, to their final size.
            let pill = notch.height / 2
            let round = pill + (44 - pill) * min(wide, 1)
            // The first step also dips a little, so it reads as a bubble and not a bar.
            let dip = 20.0
            let shape = NotchShape(
                width: notch.width + (size.width - 2 * ear - notch.width) * wide,
                height: notch.height + dip * wide + (size.height - notch.height - dip) * tall,
                radius: round + (radius - round) * p * p,
                ear: ear * min(wide, 1))
            ZStack(alignment: .top) {
                PanelBackdrop()
                content
                    .frame(width: size.width, height: size.height)
                    .opacity(reveal)
                    .scaleEffect(0.95 + 0.05 * reveal + swell, anchor: .top)
                    .blur(radius: (1 - reveal) * 24)
            }
            // Room around the body for the swell.
            .frame(width: size.width + 2 * PanelView.slack, height: size.height + PanelView.slack, alignment: .top)
            .clipShape(shape)
            .background(OuterShadow(shape: shape).opacity(min(p * 3, 1)))  // none left around the notch
        }
    }
}

private struct NotchGrowHost<Content: View>: View {
    let presented: Bool
    let notch: CGSize
    let size: CGSize
    let radius: CGFloat
    @ViewBuilder let content: Content
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        content
            .modifier(NotchGrow(progress: presented ? 1 : 0, notch: notch, size: size, radius: radius))
            // Slows into both ends without bouncing; closing is a little quicker.
            .animation(reduceMotion ? .easeOut(duration: 0.15) : presented ? .smooth(duration: 0.55) : .smooth(duration: 0.45),
                       value: presented)
    }
}

extension View {
    func notchGrow(presented: Bool, from notch: CGSize, to size: CGSize, radius: CGFloat) -> some View {
        NotchGrowHost(presented: presented, notch: notch, size: size, radius: radius) { self }
    }
}
