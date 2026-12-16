import Foundation
import Observation

enum TimerPhase: String, Codable, Sendable {
    case idle, focus, rest
}

struct TimerSnapshot: Codable, Equatable {
    var phase: TimerPhase
    var accumulated: TimeInterval
    var runStartedAt: Date?
    var segmentStart: Date?
    var segmentBase: TimeInterval
    var continuation: Bool
    var heartbeat: Date
}

/// Open-ended count-up focus/break timer, with no target length. Elapsed time is derived from timestamps
/// (`accumulated + now - runStartedAt`), never from counting ticks, so sleep,
/// relaunch and midnight are handled by arithmetic on an injected clock.
@Observable @MainActor
final class TimerEngine {
    /// A focus or break session shorter than this is discarded when it ends.
    static let minimumSession: TimeInterval = 10
    /// A running session restored after a relaunch keeps running only if the app was down this briefly.
    static let relaunchGrace: TimeInterval = 120
    private static let heartbeatInterval: Duration = .seconds(5)
    private static let file = "timer-state.json"

    private(set) var phase: TimerPhase = .idle

    private var accumulated: TimeInterval = 0
    private var runStartedAt: Date?
    /// Start of the log segment currently open; segments never cross midnight.
    private var segmentStart: Date?
    /// Display elapsed time at the moment the current segment began.
    private var segmentBase: TimeInterval = 0
    private var continuation = false

    @ObservationIgnored private let log: FocusLog
    @ObservationIgnored private let store: JSONStore
    @ObservationIgnored private let calendar: Calendar
    @ObservationIgnored private let clock: @MainActor () -> Date
    @ObservationIgnored private var heartbeatTask: Task<Void, Never>?

    init(log: FocusLog, store: JSONStore,
         calendar: Calendar = .autoupdatingCurrent,
         clock: @escaping @MainActor () -> Date = { Date() }) {
        self.log = log
        self.store = store
        self.calendar = calendar
        self.clock = clock
        restore()
    }

    // MARK: Derived state

    var isRunning: Bool { runStartedAt != nil }

    func elapsed(at now: Date) -> TimeInterval {
        accumulated + (runStartedAt.map { max(0, now.timeIntervalSince($0)) } ?? 0)
    }

    /// The part of the open session not yet logged, for today's totals.
    func live(at now: Date) -> LiveSegment? {
        guard phase != .idle, segmentStart != nil else { return nil }
        return LiveSegment(duration: max(0, elapsed(at: now) - segmentBase), isBreak: phase == .rest)
    }

    // MARK: Actions

    func togglePlayPause() {
        switch (phase, isRunning) {
        case (.idle, _): begin(.focus)
        case (_, true): pause()
        case (_, false): resume()
        }
    }

    func pause() {
        guard let started = runStartedAt else { return }
        accumulated += max(0, clock().timeIntervalSince(started))
        runStartedAt = nil
        evaluate()
    }

    func resume() {
        guard phase != .idle, runStartedAt == nil else { return }
        runStartedAt = clock()
        evaluate()
    }

    /// Ends the session and returns to idle. Time already done still counts.
    func reset() {
        endSession(at: clock())
        phase = .idle
        clearSessionState()
        evaluate()
    }

    func startBreak() { begin(.rest) }

    func resumeFocus() { begin(.focus) }

    /// Sleep never counts: a running session pauses and stays paused on wake.
    func systemWillSleep() { pause() }

    // MARK: Evaluation

    /// Rolls the session over midnight, then persists and re-arms the heartbeat. Safe to call at any time.
    func evaluate(now: Date? = nil) {
        let now = now ?? clock()
        rollOverDays(to: now)
        persist(heartbeat: now)
        reschedule()
    }

    // MARK: Private

    private func begin(_ newPhase: TimerPhase) {
        let now = clock()
        endSession(at: now)
        phase = newPhase
        clearSessionState()
        runStartedAt = now
        segmentStart = now
        evaluate(now: now)
    }

    private func clearSessionState() {
        accumulated = 0
        runStartedAt = nil
        segmentStart = nil
        segmentBase = 0
        continuation = false
    }

    private func endSession(at now: Date) {
        guard phase != .idle, segmentStart != nil else { return }
        guard elapsed(at: now) >= Self.minimumSession else { return }
        closeSegment(at: now)
    }

    /// Logs the open segment ending at `end` and opens the next one there.
    private func closeSegment(at end: Date) {
        guard let start = segmentStart else { return }
        let elapsedAtEnd = elapsed(at: end)
        let duration = elapsedAtEnd - segmentBase
        if duration > 0 {
            log.record(FocusSession(start: start, end: end, duration: duration, continuesFromPreviousDay: continuation,
                                    isBreak: phase == .rest))
        }
        segmentStart = end
        segmentBase = elapsedAtEnd
        continuation = true
    }

    private func rollOverDays(to now: Date) {
        guard phase != .idle, var start = segmentStart else { return }
        while !calendar.isDate(start, inSameDayAs: now) {
            guard let nextDay = calendar.date(byAdding: .day, value: 1, to: start) else { return }
            let midnight = calendar.startOfDay(for: nextDay)
            closeSegment(at: midnight)
            start = midnight
        }
    }

    private func reschedule() {
        guard isRunning else {
            heartbeatTask?.cancel()
            heartbeatTask = nil
            return
        }
        if heartbeatTask == nil {
            heartbeatTask = Task { [weak self] in
                while !Task.isCancelled {
                    try? await Task.sleep(for: Self.heartbeatInterval)
                    guard !Task.isCancelled, let self else { return }
                    self.persist()
                }
            }
        }
    }

    private func persist(heartbeat: Date? = nil) {
        store.save(TimerSnapshot(
            phase: phase, accumulated: accumulated, runStartedAt: runStartedAt,
            segmentStart: segmentStart, segmentBase: segmentBase, continuation: continuation,
            heartbeat: heartbeat ?? clock()), to: Self.file)
    }

    private func restore() {
        let now = clock()
        if let snapshot = store.load(TimerSnapshot.self, from: Self.file), snapshot.phase != .idle {
            phase = snapshot.phase
            accumulated = snapshot.accumulated
            runStartedAt = snapshot.runStartedAt
            segmentStart = snapshot.segmentStart
            segmentBase = snapshot.segmentBase
            continuation = snapshot.continuation
            if let started = snapshot.runStartedAt,
               now.timeIntervalSince(snapshot.heartbeat) > Self.relaunchGrace {
                // Down too long to trust: credit time up to the last heartbeat and wait for the user.
                accumulated += max(0, snapshot.heartbeat.timeIntervalSince(started))
                runStartedAt = nil
            }
        }
        evaluate(now: now)
    }
}
