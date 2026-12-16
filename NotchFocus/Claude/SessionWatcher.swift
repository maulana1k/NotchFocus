import Foundation

extension ClaudeSessions {
    /// Notices when a session starts waiting for the user, or stops working.
    struct Watcher {
        private var statuses: [Int32: String] = [:]

        mutating func changes(in sessions: [Session],
                              ending: (Session) -> Alert = Alert.ending(of:)) -> [(session: Session, alert: Alert)] {
            let changes = sessions.compactMap { session -> (session: Session, alert: Alert)? in
                guard (session.kind ?? "interactive") == "interactive",
                      let before = statuses[session.pid], before != session.status else { return nil }
                switch session.status {
                case "waiting": return (session, .waiting(for: session.waitingFor))
                case "idle": return (session, ending(session))
                default: return nil
                }
            }
            statuses = sessions.reduce(into: [:]) { $0[$1.pid] = $1.status }
            return changes
        }
    }
}
