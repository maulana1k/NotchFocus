import Foundation

/// Reads the open Claude Code sessions every second, publishes them to the model, and
/// reports the one that now wants the user.
@MainActor
final class SessionMonitor {
    private let model: AppModel
    private var watcher = ClaudeSessions.Watcher()
    private var poll: Task<Void, Never>?

    /// - Parameters:
    ///   - onAlert: a session's title, why it wants the user, and how many others changed with it.
    ///   - onTick: after every read, changed or not.
    init(model: AppModel,
         onAlert: @escaping @MainActor (String, ClaudeSessions.Alert, Int) -> Void,
         onTick: @escaping @MainActor () -> Void) {
        self.model = model
        poll = Task { [weak self] in
            while !Task.isCancelled {
                self?.refresh(onAlert)
                onTick()
                try? await Task.sleep(for: .seconds(1))
            }
        }
    }

    private func refresh(_ onAlert: (String, ClaudeSessions.Alert, Int) -> Void) {
        let live = ClaudeSessions.live()
        if model.claudeSessions != live { model.claudeSessions = live }
        let changes = watcher.changes(in: live)
        // One notice at a time: whatever still needs the user wins over what has finished.
        if let first = changes.first(where: { $0.alert.needsUser }) ?? changes.first {
            onAlert(first.session.title, first.alert, changes.count - 1)
        }
    }
}
