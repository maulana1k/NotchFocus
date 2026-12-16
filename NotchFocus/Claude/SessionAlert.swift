import Foundation

extension ClaudeSessions {
    /// Why a session wants the user's attention.
    enum Alert: Equatable {
        /// `done` is a finished turn that worked through a task list or met a `/goal`.
        case finished, done, approval, asking, blocked

        var needsUser: Bool { self != .finished && self != .done }

        var label: String {
            switch self {
            case .finished: "Finished"
            case .done: "Task complete"
            case .approval: "Needs approval"
            case .asking: "Asking you"
            case .blocked: "Blocked"
            }
        }

        /// From the `waitingFor` text of a waiting session, such as "input needed" or "approve Bash".
        static func waiting(for reason: String?) -> Alert {
            let reason = reason?.lowercased() ?? ""
            if reason.hasPrefix("approve") || reason.contains("permission") || reason.contains("sandbox") { return .approval }
            if reason.contains("input") || reason.contains("question") { return .asking }
            return .blocked
        }

        /// How a turn ended, from the last lines of its transcript, newest first back to
        /// the user's message that started the turn.
        static func ending(transcript: String) -> Alert {
            var reply: String?
            var workedThrough = false
            for line in transcript.split(separator: "\n").reversed() {
                guard let entry = try? JSONSerialization.jsonObject(with: Data(line.utf8)) as? [String: Any],
                      entry["isSidechain"] as? Bool != true else { continue }
                if let attachment = entry["attachment"] as? [String: Any], attachment["type"] as? String == "goal_status",
                   attachment["met"] as? Bool == true, attachment["sentinel"] == nil {
                    workedThrough = true
                }
                let content = (entry["message"] as? [String: Any])?["content"]
                let blocks = content as? [[String: Any]] ?? []
                if entry["type"] as? String == "user", entry["isMeta"] as? Bool != true,
                   content is String || blocks.contains(where: { $0["type"] as? String == "text" }) {
                    break
                }
                guard entry["type"] as? String == "assistant" else { continue }
                if reply == nil, let text = blocks.last(where: { $0["type"] as? String == "text" })?["text"] as? String {
                    if entry["isApiErrorMessage"] as? Bool == true { return .blocked }
                    reply = text
                }
                if blocks.contains(where: { isTaskList($0["name"] as? String) }) { workedThrough = true }
            }
            let end = reply?.trimmingCharacters(in: .whitespacesAndNewlines.union(CharacterSet(charactersIn: "*_`)\"")))
            if end?.hasSuffix("?") == true { return .asking }
            return workedThrough ? .done : .finished
        }

        /// The task list tools of the terminal and the desktop app.
        private static func isTaskList(_ tool: String?) -> Bool {
            guard let tool else { return false }
            return tool == "TodoWrite" || tool == "TaskUpdate" || tool.hasSuffix("__update_plan")
        }

        /// Reads the tail of the session's transcript in its profile's `projects`.
        static func ending(of session: Session) -> Alert {
            guard let id = session.sessionId, let profile = session.profile else { return .finished }
            let projects = profile.appendingPathComponent("projects")
            let folders = (try? FileManager.default.contentsOfDirectory(at: projects, includingPropertiesForKeys: nil)) ?? []
            for folder in folders {
                guard let file = try? FileHandle(forReadingFrom: folder.appendingPathComponent("\(id).jsonl")) else { continue }
                defer { try? file.close() }
                let size = (try? file.seekToEnd()) ?? 0
                try? file.seek(toOffset: size > 262_144 ? size - 262_144 : 0)
                return ending(transcript: String(decoding: (try? file.readToEnd()) ?? Data(), as: UTF8.self))
            }
            return .finished
        }
    }
}
