import AppKit
import Observation

/// Owns the stores and engine, and the UI state shared by the panel and indicator.
@Observable @MainActor
final class AppModel {
    let log: FocusLog
    let tasks: TaskStore
    let engine: TimerEngine

    /// The "All" tab (completed tasks from earlier days) instead of "Today".
    var showsAll = false
    /// Open Claude Code sessions, refreshed by `SessionMonitor`.
    var claudeSessions: [ClaudeSessions.Session] = []
    var workingSessionCount: Int { claudeSessions.count { $0.status == "busy" } }
    var isPinned = false
    /// Drives the panel's entrance and exit animation.
    var isPanelPresented = false
    /// The physical notch (or a stand-in), which the panel grows out of.
    var notchSize = CGSize(width: 190, height: 32)
    /// Bumped when the local day changes so day-based summaries refresh.
    private(set) var dayStamp = Date()

    @ObservationIgnored private let calendar: Calendar
    @ObservationIgnored private let clock: @MainActor () -> Date
    @ObservationIgnored weak var panelController: NotchPanelController?
    @ObservationIgnored private var observers: [(center: NotificationCenter, token: NSObjectProtocol)] = []

    init(store: JSONStore, calendar: Calendar = .autoupdatingCurrent,
         clock: @escaping @MainActor () -> Date = { Date() }) {
        self.calendar = calendar
        self.clock = clock
        log = FocusLog(store: store, calendar: calendar)
        tasks = TaskStore(store: store, clock: clock)
        engine = TimerEngine(log: log, store: store, calendar: calendar, clock: clock)
        archiveFinishedTasks()
    }

    /// Moves tasks completed on earlier days to the "All" section. Runs at launch, wake and midnight.
    func archiveFinishedTasks() {
        tasks.archiveFinished(asOf: clock(), calendar: calendar)
    }

    /// Sleep pauses a running session; wake and midnight re-evaluate it.
    func startObservingSystem() {
        guard observers.isEmpty else { return }
        let workspace = NSWorkspace.shared.notificationCenter
        observe(workspace, NSWorkspace.willSleepNotification) { $0.engine.systemWillSleep() }
        observe(workspace, NSWorkspace.didWakeNotification) { model in
            model.engine.evaluate()
            model.archiveFinishedTasks()
            model.openPanelSoon(after: .seconds(1))  // give the displays a moment to come back
        }
        observe(.default, .NSCalendarDayChanged) { model in
            model.dayStamp = Date()
            model.engine.evaluate()
            model.archiveFinishedTasks()
        }
    }

    private func observe(_ center: NotificationCenter, _ name: Notification.Name,
                         _ action: @escaping @MainActor (AppModel) -> Void) {
        let token = center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { if let self { action(self) } }
        }
        observers.append((center, token))
    }

    /// Opens the panel (stays open until dismissed), e.g. at launch and after wake.
    func openPanelSoon(after delay: Duration) {
        Task {
            try? await Task.sleep(for: delay)
            panelController?.show()
        }
    }

    func closePanel() { panelController?.hide() }
    func togglePin() { isPinned.toggle() }
}
