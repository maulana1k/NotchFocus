import AppKit
import notify
import Observation
import SwiftUI

private enum DropStage {
    case tucked, falling, open
}

@Observable @MainActor
private final class DropState {
    var stage = DropStage.tucked
    var notchHeight: CGFloat = 32
    var title = ""
    var detail = ""
    var alert = ClaudeSessions.Alert.finished
}

/// How each alert looks and sounds.
extension ClaudeSessions.Alert {
    var sound: String {
        switch self {
        case .finished: "Glass"
        case .done: "Hero"
        case .approval: "Submarine"
        case .asking: "Ping"
        case .blocked: "Basso"
        }
    }

    var tint: Color {
        switch self {
        case .finished: .white
        case .done: .cyan
        case .approval: .orange
        case .asking: .yellow
        case .blocked: .red
        }
    }

    var move: Mascot.Move {
        switch self {
        case .finished: .hop
        case .done: .cheer
        case .approval: .raise
        case .asking: .wave
        case .blocked: .shake
        }
    }
}

/// The window never takes focus, but Liquid Glass draws its flat, inactive look unless
/// the window says it is key.
private final class GlassPanel: NotchPanel {
    override var isKeyWindow: Bool { true }
    override var isMainWindow: Bool { true }
}

/// A drop falls from under the notch and opens into a glass bar naming the session that
/// finished. It has its own click-through window, so the main panel is untouched.
/// `notifyutil -p com.notchfocus.claude-<done|goal|asking|approval|blocked>` shows one by hand.
@MainActor
final class ClaudeNotice {
    private static let signals: [(name: String, alert: ClaudeSessions.Alert)] =
        [("done", .finished), ("goal", .done), ("asking", .asking), ("approval", .approval), ("blocked", .blocked)]
    private static let size = CGSize(width: 460, height: 150)

    private let state = DropState()
    private let panel: NotchPanel
    private var run: Task<Void, Never>?

    init() {
        panel = GlassPanel(size: Self.size, content: NoticeView(state: state))
        panel.ignoresMouseEvents = true
        for (name, alert) in Self.signals {
            var token: Int32 = 0
            notify_register_dispatch("com.notchfocus.claude-\(name)", &token, .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.show(ClaudeSessions.live().first?.title ?? "Claude session", alert) }
            }
        }
    }

    /// Showing again while visible restarts the drop and the time on screen.
    func show(_ title: String, _ alert: ClaudeSessions.Alert = .finished, others: Int = 0) {
        guard let screen = NotchGeometry.targetScreen() else { return }
        run?.cancel()
        state.title = title
        state.detail = others > 0 ? "\(alert.label) +\(others)" : alert.label
        state.alert = alert
        state.notchHeight = NotchGeometry.notchOrStandIn(on: screen).height
        panel.setFrame(NotchGeometry.frame(size: Self.size, on: screen), display: true)
        panel.orderFrontRegardless()
        AccessibilityNotification.Announcement("\(title), \(alert.label)").post()

        let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        run = Task {
            do {
                state.stage = .tucked
                try await Task.sleep(for: .milliseconds(30))  // render the start before animating
                if !reduceMotion {
                    withAnimation(.easeIn(duration: 0.3)) { state.stage = .falling }
                    try await Task.sleep(for: .milliseconds(300))
                }
                NSSound(named: alert.sound)?.play()
                withAnimation(reduceMotion ? .easeOut(duration: 0.15) : .spring(duration: 0.5, bounce: 0.35)) {
                    state.stage = .open
                }
                try await Task.sleep(for: .seconds(5))
                withAnimation(reduceMotion ? .easeOut(duration: 0.15) : .smooth(duration: 0.4)) {
                    state.stage = .tucked
                }
                try await Task.sleep(for: .milliseconds(500))
                panel.orderOut(nil)
            } catch {}  // cancelled: a newer notice took over
        }
    }
}

private struct NoticeView: View {
    let state: DropState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let open = state.stage == .open
        // With reduced motion nothing travels: the bar sits in place and only fades.
        let stage = reduceMotion ? .open : state.stage
        let size: CGSize = switch stage {
        case .tucked: CGSize(width: 20, height: 20)
        case .falling: CGSize(width: 18, height: 32)  // stretched, like a falling drop
        case .open: CGSize(width: 360, height: 58)
        }
        // Tucked is hidden behind the notch itself.
        let top = stage == .tucked ? state.notchHeight - size.height : state.notchHeight + 10

        HStack(spacing: 12) {
            Mascot(animates: open && !reduceMotion, move: state.alert.move)
                .frame(width: 34, height: 28)
            VStack(alignment: .leading, spacing: 1) {
                Text(state.title).font(.system(size: 14, weight: .semibold)).lineLimit(1)
                Text(state.detail)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(state.alert.tint)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 20)
        .foregroundStyle(.white)
        .frame(width: 360, height: 58)
        .opacity(open ? 1 : 0)
        .frame(width: size.width, height: size.height)
        .clipShape(Capsule())
        // Like Spotlight's search bar: dark at the top, clearing to frosted glass with a lit rim.
        .background(LinearGradient(colors: [.black.opacity(0.75), .black.opacity(0.15)], startPoint: .top, endPoint: .bottom),
                    in: Capsule())
        .glassEffect(.regular, in: Capsule())
        .overlay(Capsule().strokeBorder(LinearGradient(colors: [.white.opacity(0.08), .white.opacity(0.35)],
                                                       startPoint: .top, endPoint: .bottom), lineWidth: 1))
        .shadow(color: .black.opacity(0.4), radius: 16, y: 8)
        .environment(\.appearsActive, true)
        .opacity(reduceMotion && !open ? 0 : 1)
        .offset(y: top)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}
