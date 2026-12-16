import Foundation
import Testing
@testable import NotchFocus

@MainActor
struct TimerEngineTests {
    @Test func startsIdle() {
        let rig = EngineRig()
        #expect(rig.engine.phase == .idle)
        #expect(!rig.engine.isRunning)
        #expect(rig.elapsed == 0)
    }

    @Test func playStartsFocusAndCountsUp() {
        let rig = EngineRig()
        rig.engine.togglePlayPause()
        rig.advance(90)
        #expect(rig.engine.phase == .focus)
        #expect(rig.engine.isRunning)
        #expect(rig.elapsed == 90)
    }

    @Test func pauseFreezesTimeAndResumeContinues() {
        let rig = EngineRig()
        rig.engine.togglePlayPause()
        rig.advance(60)
        rig.engine.togglePlayPause()
        rig.advance(500)
        #expect(!rig.engine.isRunning)
        #expect(rig.elapsed == 60)
        rig.engine.togglePlayPause()
        rig.advance(30)
        #expect(rig.elapsed == 90)
    }

    @Test func timeKeepsCountingWithNoTargetLength() {
        let rig = EngineRig()
        rig.engine.togglePlayPause()
        rig.advance(3 * 3600)
        #expect(rig.engine.phase == .focus)
        #expect(rig.engine.isRunning)
        #expect(rig.elapsed == 3 * 3600)
    }

    @Test func breakTimeIsLoggedApartFromFocus() {
        let rig = EngineRig()
        rig.engine.togglePlayPause()
        rig.advance(300)
        rig.engine.startBreak()
        rig.advance(100)
        rig.engine.resumeFocus()
        let today = rig.log.totals(on: rig.clock.now)
        #expect(today.focus == 300)
        #expect(today.rest == 100)
    }

    @Test func resetDuringABreakKeepsItsTime() {
        let rig = EngineRig()
        rig.engine.startBreak()
        rig.advance(60)
        rig.engine.reset()
        #expect(rig.log.totals(on: rig.clock.now).rest == 60)
    }

    @Test func breakButtonEndsFocusAndItsTimeStillCounts() {
        let rig = EngineRig()
        rig.engine.togglePlayPause()
        rig.advance(300)
        rig.engine.startBreak()
        #expect(rig.engine.phase == .rest)
        #expect(rig.log.totals(on: rig.clock.now).focus == 300)
    }

    @Test func pausedTimeDoesNotCountAsFocus() {
        let rig = EngineRig()
        rig.engine.togglePlayPause()
        rig.advance(100)
        rig.engine.pause()
        rig.advance(1000)
        rig.engine.resume()
        rig.advance(50)
        rig.engine.reset()
        #expect(rig.log.totals(on: rig.clock.now).focus == 150)
    }

    @Test func resetKeepsFocusedTimeAndReturnsToIdle() {
        let rig = EngineRig()
        rig.engine.togglePlayPause()
        rig.advance(120)
        rig.engine.reset()
        #expect(rig.engine.phase == .idle)
        #expect(rig.elapsed == 0)
        #expect(rig.log.sessions.map(\.duration) == [120])
    }

    @Test func resetDropsSessionsUnderTenSeconds() {
        let rig = EngineRig()
        rig.engine.togglePlayPause()
        rig.advance(9)
        rig.engine.reset()
        #expect(rig.log.sessions.isEmpty)
    }

    @Test func sleepPausesTheSessionSoSleepNeverCounts() {
        let rig = EngineRig()
        rig.engine.togglePlayPause()
        rig.advance(100)
        rig.engine.systemWillSleep()
        rig.advance(8 * 3600)
        #expect(!rig.engine.isRunning)
        #expect(rig.elapsed == 100)
    }

    @Test func relaunchWithinGraceKeepsTheSessionRunning() {
        let rig = EngineRig()
        rig.engine.togglePlayPause()
        rig.advance(100)
        let again = rig.relaunched(after: 30)
        #expect(again.engine.phase == .focus)
        #expect(again.engine.isRunning)
        #expect(again.elapsed == 130)
    }

    @Test func relaunchAfterLongDowntimeRestoresPausedAtTheLastHeartbeat() {
        let rig = EngineRig()
        rig.engine.togglePlayPause()
        rig.advance(100)
        let again = rig.relaunched(after: 3600)
        #expect(again.engine.phase == .focus)
        #expect(!again.engine.isRunning)
        #expect(again.elapsed == 100)
    }

    @Test func midnightSplitsARunningSessionIntoTwoDays() {
        let rig = EngineRig(start: utcDate(2026, 12, 15, 23, 50))
        rig.engine.togglePlayPause()
        rig.advance(20 * 60)
        #expect(rig.elapsed == 1200)
        #expect(rig.log.sessions.count == 1)
        #expect(rig.log.sessions[0].duration == 600)
        #expect(rig.log.sessions[0].end == utcDate(2026, 12, 16))
        rig.engine.reset()
        #expect(rig.log.totals(on: utcDate(2026, 12, 15, 12)).focus == 600)
        #expect(rig.log.totals(on: utcDate(2026, 12, 16, 12)).focus == 600)
    }

    @Test func aSessionPausedAcrossMidnightOnlyCreditsEachDayItsOwnTime() {
        let rig = EngineRig(start: utcDate(2026, 12, 15, 23, 50))
        rig.engine.togglePlayPause()
        rig.advance(5 * 60)
        rig.engine.pause()
        rig.advance(30 * 60)
        rig.engine.resume()
        rig.advance(120)
        rig.engine.reset()
        #expect(rig.log.totals(on: utcDate(2026, 12, 15, 12)).focus == 300)
        #expect(rig.log.totals(on: utcDate(2026, 12, 16, 12)).focus == 120)
    }

    @Test func liveReportsTheOpenSegmentAndItsKind() {
        let rig = EngineRig()
        #expect(rig.engine.live(at: rig.clock.now) == nil)
        rig.engine.togglePlayPause()
        rig.advance(42)
        #expect(rig.engine.live(at: rig.clock.now)?.duration == 42)
        #expect(rig.engine.live(at: rig.clock.now)?.isBreak == false)
        rig.engine.startBreak()
        rig.advance(7)
        #expect(rig.engine.live(at: rig.clock.now)?.duration == 7)
        #expect(rig.engine.live(at: rig.clock.now)?.isBreak == true)
    }
}
