import SwiftUI

/// Every open Claude Code session and its name. A working one has a white, moving
/// mascot; an idle one is just a grey dot.
struct SessionsSection: View {
    private static let visible = 3

    let model: AppModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let sessions = model.claudeSessions
            .filter { ($0.kind ?? "interactive") == "interactive" }
            .sorted { rank($0) < rank($1) }  // stable: most recent first within a rank
        VStack(alignment: .leading, spacing: 0) {
            ForEach(sessions.prefix(Self.visible), id: \.pid) { row($0) }
            if sessions.count > Self.visible {
                Text("+\(sessions.count - Self.visible)")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .padding(.leading, 28)  // under the names
                    .accessibilityLabel("\(sessions.count - Self.visible) more sessions")
            }
            if sessions.isEmpty {
                Text("No sessions open").font(.system(size: 13)).foregroundStyle(.secondary).frame(height: 26)
            }
        }
    }

    private func rank(_ session: ClaudeSessions.Session) -> Int {
        switch session.status {
        case "waiting": 0
        case "busy": 1
        default: 2
        }
    }

    private func row(_ session: ClaudeSessions.Session) -> some View {
        let working = session.status == "busy"
        let waiting = session.status == "waiting" ? ClaudeSessions.Alert.waiting(for: session.waitingFor) : nil
        return HStack(spacing: 8) {
            Group {
                if working || waiting != nil {
                    Mascot(animates: working && !reduceMotion)
                } else {
                    Circle().fill(.white.opacity(0.3)).frame(width: 7, height: 7)
                }
            }
            .frame(width: 20, height: 17)  // the same slot, so names line up
            Text(session.title)
                .lineLimit(1)
                .foregroundStyle(.white.opacity(working || waiting != nil ? 1 : 0.65))
            Spacer(minLength: 8)
            if let waiting {
                Text(waiting.label).font(.system(size: 11, weight: .medium)).foregroundStyle(waiting.tint)
            } else if !working {
                Text("Idle").font(.system(size: 11, weight: .medium)).foregroundStyle(.secondary)
            }
        }
        .font(.system(size: 13))
        .frame(height: 26)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(session.title), \(waiting?.label ?? (working ? "working" : "idle"))")
    }
}
