import Foundation
@testable import NotchFocus

let utc: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "UTC")!
    return calendar
}()

func utcDate(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 0, _ minute: Int = 0, _ second: Int = 0) -> Date {
    utc.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute, second: second))!
}

func tempDirectory() -> URL {
    FileManager.default.temporaryDirectory.appendingPathComponent("NotchFocusTests-\(UUID().uuidString)", isDirectory: true)
}

@MainActor
final class ClockBox {
    var now: Date
    init(_ now: Date) { self.now = now }
}

/// A timer engine wired to a controllable clock and a throwaway directory.
@MainActor
struct EngineRig {
    let directory: URL
    let clock: ClockBox
    let log: FocusLog
    let engine: TimerEngine

    init(start: Date = utcDate(2026, 12, 15, 9), directory: URL = tempDirectory(), clock: ClockBox? = nil) {
        let box = clock ?? ClockBox(start)
        let store = JSONStore(directory: directory)
        let log = FocusLog(store: store, calendar: utc)
        self.directory = directory
        self.clock = box
        self.log = log
        engine = TimerEngine(log: log, store: store, calendar: utc, clock: { box.now })
    }

    var elapsed: TimeInterval { engine.elapsed(at: clock.now) }

    func advance(_ seconds: TimeInterval) {
        clock.now.addTimeInterval(seconds)
        engine.evaluate()
    }

    /// A fresh engine over the same files, as after quitting and reopening the app.
    func relaunched(after downtime: TimeInterval = 0) -> EngineRig {
        clock.now.addTimeInterval(downtime)
        return EngineRig(directory: directory, clock: clock)
    }
}
