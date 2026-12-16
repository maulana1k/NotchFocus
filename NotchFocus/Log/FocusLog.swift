import Foundation
import Observation

/// One logged stretch of active focus or break time. A session that crosses midnight is
/// stored as several records, each inside one local day.
struct FocusSession: Codable, Identifiable, Equatable, Sendable {
    var id = UUID()
    var start: Date
    var end: Date
    var duration: TimeInterval
    var continuesFromPreviousDay: Bool
    /// Absent in records written before breaks were logged, which are all focus.
    var isBreak: Bool?
}

struct LiveSegment: Equatable, Sendable {
    var duration: TimeInterval
    var isBreak: Bool
}

@Observable @MainActor
final class FocusLog {
    private static let file = "focus-log.json"

    private(set) var sessions: [FocusSession]

    @ObservationIgnored private let store: JSONStore
    @ObservationIgnored private let calendar: Calendar

    init(store: JSONStore, calendar: Calendar = .autoupdatingCurrent) {
        self.store = store
        self.calendar = calendar
        sessions = store.load([FocusSession].self, from: Self.file) ?? []
    }

    func record(_ session: FocusSession) {
        sessions.append(session)
        store.save(sessions, to: Self.file)
    }

    /// Focus and break time on the local day of `now`, including the session still open.
    func totals(on now: Date, live: LiveSegment? = nil) -> (focus: TimeInterval, rest: TimeInterval) {
        var focus: TimeInterval = 0, rest: TimeInterval = 0
        for session in sessions where calendar.isDate(session.start, inSameDayAs: now) {
            if session.isBreak == true { rest += session.duration } else { focus += session.duration }
        }
        if let live {
            if live.isBreak { rest += live.duration } else { focus += live.duration }
        }
        return (focus, rest)
    }
}
