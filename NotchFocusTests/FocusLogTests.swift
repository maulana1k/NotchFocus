import Foundation
import Testing
@testable import NotchFocus

@MainActor
struct FocusLogTests {
    private func session(_ start: Date, minutes: Double, continuation: Bool = false) -> FocusSession {
        FocusSession(start: start, end: start.addingTimeInterval(minutes * 60), duration: minutes * 60,
                     continuesFromPreviousDay: continuation)
    }

    @Test func totalsArePerLocalDayAndSplitFocusFromBreak() {
        let log = FocusLog(store: JSONStore(directory: tempDirectory()), calendar: utc)
        log.record(session(utcDate(2026, 12, 14, 10), minutes: 50))
        log.record(session(utcDate(2026, 12, 15, 9), minutes: 30))
        var rest = session(utcDate(2026, 12, 15, 10), minutes: 10)
        rest.isBreak = true
        log.record(rest)
        let today = log.totals(on: utcDate(2026, 12, 15, 18))
        #expect(today.focus == 30 * 60)
        #expect(today.rest == 10 * 60)
        #expect(log.totals(on: utcDate(2026, 12, 14, 8)).focus == 50 * 60)
    }

    @Test func theDayResetsAtMidnightButHistoryStays() {
        let log = FocusLog(store: JSONStore(directory: tempDirectory()), calendar: utc)
        log.record(session(utcDate(2026, 12, 15, 23, 0), minutes: 30))
        #expect(log.totals(on: utcDate(2026, 12, 16)).focus == 0)
        #expect(log.sessions.count == 1)
    }

    @Test func theRunningSegmentIsAddedToItsOwnSide() {
        let log = FocusLog(store: JSONStore(directory: tempDirectory()), calendar: utc)
        log.record(session(utcDate(2026, 12, 15, 9), minutes: 60))
        let now = utcDate(2026, 12, 15, 12)
        #expect(log.totals(on: now, live: LiveSegment(duration: 600, isBreak: false)).focus == 4200)
        #expect(log.totals(on: now, live: LiveSegment(duration: 600, isBreak: true)).rest == 600)
    }

    @Test func sessionsPersistAcrossReload() {
        let store = JSONStore(directory: tempDirectory())
        let log = FocusLog(store: store, calendar: utc)
        let saved = session(utcDate(2026, 12, 15, 9, 0, 7), minutes: 25)
        log.record(saved)
        let reloaded = FocusLog(store: store, calendar: utc)
        #expect(reloaded.sessions == [saved])
    }
}
