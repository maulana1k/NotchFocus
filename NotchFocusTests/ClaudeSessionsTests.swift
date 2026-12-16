import Foundation
import Testing
@testable import NotchFocus

struct ClaudeSessionsTests {
    @Test func countsOnlyBusySessionsWithALiveProcess() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("sessions-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let files = [
            "1.json": #"{"pid":1,"status":"busy"}"#,
            "2.json": #"{"pid":2,"status":"idle"}"#,
            "3.json": #"{"pid":3,"status":"busy"}"#,  // crashed
            "4.json": "half-written",
            "1.key": #"{"pid":1,"status":"busy"}"#
        ]
        for (name, text) in files {
            try Data(text.utf8).write(to: directory.appendingPathComponent(name))
        }

        func running(_ directories: [URL]) -> Int {
            ClaudeSessions.live(in: directories, isAlive: { $0 != 3 }).count { $0.status == "busy" }
        }
        #expect(running([directory]) == 1)
        #expect(running([directory, directory.appendingPathComponent("missing")]) == 1)
    }

    @Test func findsEveryProfile() throws {
        let home = FileManager.default.temporaryDirectory.appendingPathComponent("home-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: home) }
        for folder in [".claude/sessions", ".claude2/sessions", ".claude-empty", "other/sessions"] {
            try FileManager.default.createDirectory(at: home.appendingPathComponent(folder), withIntermediateDirectories: true)
        }
        let found = ClaudeSessions.directories(home: home).map { $0.deletingLastPathComponent().lastPathComponent }
        #expect(found == [".claude", ".claude2"])
    }

    @Test func alertsOnWaitingAndOnGoingIdle() {
        func session(_ status: String, _ waitingFor: String? = nil) -> ClaudeSessions.Session {
            ClaudeSessions.Session(pid: 1, status: status, name: "Fix login", waitingFor: waitingFor)
        }
        var watcher = ClaudeSessions.Watcher()
        func alerts(_ session: ClaudeSessions.Session) -> [ClaudeSessions.Alert] {
            watcher.changes(in: [session], ending: { _ in .finished }).map(\.alert)
        }
        #expect(alerts(session("idle")) == [])  // nothing to report at launch
        #expect(alerts(session("busy")) == [])
        #expect(alerts(session("waiting", "input needed")) == [.asking])
        #expect(alerts(session("waiting", "input needed")) == [])
        #expect(alerts(session("busy")) == [])
        #expect(alerts(session("waiting", "approve Bash")) == [.approval])
        #expect(alerts(session("busy")) == [])
        #expect(alerts(session("waiting", "dialog open")) == [.blocked])
        #expect(alerts(session("idle")) == [.finished])
    }

    @Test func readsHowATurnEnded() {
        func line(_ text: String, extra: String = "") -> String {
            #"{"type":"assistant",\#(extra)"message":{"content":[{"type":"text","text":"\#(text)"}]}}"#
        }
        #expect(ClaudeSessions.Alert.ending(transcript: line("Done.")) == .finished)

        let ask = #"{"type":"user","message":{"content":"do it"}}"#
        let tasks = #"{"type":"assistant","message":{"content":[{"type":"tool_use","name":"TodoWrite"}]}}"#
        let goal = #"{"type":"attachment","attachment":{"type":"goal_status","met":true}}"#
        #expect(ClaudeSessions.Alert.ending(transcript: [ask, tasks, line("Done.")].joined(separator: "\n")) == .done)
        #expect(ClaudeSessions.Alert.ending(transcript: [ask, line("Done."), goal].joined(separator: "\n")) == .done)
        // A task list from an earlier turn does not count.
        #expect(ClaudeSessions.Alert.ending(transcript: [tasks, ask, line("Yes.")].joined(separator: "\n")) == .finished)
        #expect(ClaudeSessions.Alert.ending(transcript: line("**Install it?**") + "\n" + #"{"type":"system"}"#) == .asking)
        #expect(ClaudeSessions.Alert.ending(transcript: line("Limit reached", extra: #""isApiErrorMessage":true,"#)) == .blocked)
    }
}
