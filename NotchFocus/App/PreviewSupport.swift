#if DEBUG
import SwiftUI

@MainActor
private final class PreviewClock {
    var now = Date()
}

extension AppModel {
    /// A model with sample data in memory-only storage, for previews.
    static func preview(phase: TimerPhase = .focus, elapsed: TimeInterval = 1062) -> AppModel {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("NotchFocusPreview-\(UUID().uuidString)", isDirectory: true)
        let clock = PreviewClock()
        let model = AppModel(store: JSONStore(directory: directory), clock: { clock.now })

        let tasks = model.tasks
        let bug = tasks.createTag(named: "Bug fix")!
        let review = tasks.createTag(named: "Review")!
        let meeting = tasks.createTag(named: "Meeting")!
        tasks.addTask("Fix login redirect bug", tagID: bug.id)
        tasks.addTask("Review team PR", tagID: review.id)
        tasks.addTask("Fix upload crash", tagID: bug.id)
        let standup = tasks.addTask("Morning standup", tagID: meeting.id)!
        tasks.toggle(standup.id)
        tasks.setLastUsedTag(bug.id)

        for (hoursAgo, seconds, isBreak) in [(6.0, 3600.0, false), (4.5, 1800.0, true), (3.0, 3300.0, false)] {
            let start = Date().addingTimeInterval(-hoursAgo * 3600)
            model.log.record(FocusSession(start: start, end: start.addingTimeInterval(seconds),
                                          duration: seconds, continuesFromPreviousDay: false, isBreak: isBreak))
        }

        clock.now = Date().addingTimeInterval(-elapsed)
        switch phase {
        case .idle: break
        case .focus: model.engine.togglePlayPause()
        case .rest: model.engine.startBreak()
        }
        clock.now = Date()
        model.engine.evaluate()
        model.isPanelPresented = true
        return model
    }
}

private struct MenuBarBackdrop: View {
    var body: some View {
        LinearGradient(colors: [Color(red: 0.24, green: 0.16, blue: 0.59), Color(red: 0.59, green: 0.24, blue: 0.55)],
                       startPoint: .leading, endPoint: .trailing)
    }
}

#Preview("Panel · Focus") {
    PanelView(model: .preview())
        .frame(width: 780, height: 460)
        .background(MenuBarBackdrop())
}

#Preview("Panel · Break") {
    PanelView(model: .preview(phase: .rest, elapsed: 139))
        .frame(width: 780, height: 460)
        .background(MenuBarBackdrop())
}
#endif
