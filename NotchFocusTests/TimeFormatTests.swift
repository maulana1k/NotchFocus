import Testing
@testable import NotchFocus

@MainActor
struct TimeFormatTests {
    @Test func clockAddsHoursFromSixtyMinutes() {
        #expect(TimeFormat.clock(0) == "00:00")
        #expect(TimeFormat.clock(3599) == "59:59")
        #expect(TimeFormat.clock(3600) == "1:00:00")
        #expect(TimeFormat.clock(117 * 60 + 51) == "1:57:51")
        #expect(TimeFormat.clockParts(3599) == ("59:59", ""))
        #expect(TimeFormat.clockParts(3600) == ("1:00", ":00"))
        #expect(TimeFormat.clockParts(36_000 + 7071) == ("11:57", ":51"))
    }

    @Test func spokenTimeSaysHours() {
        #expect(TimeFormat.spoken(5) == "5 seconds")
        #expect(TimeFormat.spoken(3661) == "1 hour 1 minute 1 second")
    }
}
