import Foundation

/// Claude Code keeps one `<pid>.json` per live session (terminal and desktop Code tab)
/// in its config folder's `sessions`, with `status` "busy" while it is working.
enum ClaudeSessions {
    /// The `sessions` folder of every profile: `~/.claude`, and others such as `~/.claude2`
    /// that are used through `CLAUDE_CONFIG_DIR`.
    static func directories(home: URL = FileManager.default.homeDirectoryForCurrentUser) -> [URL] {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: home.path)) ?? []
        return names.filter { $0.hasPrefix(".claude") }.sorted()
            .map { home.appendingPathComponent($0).appendingPathComponent("sessions") }
            .filter { FileManager.default.fileExists(atPath: $0.path) }
    }

    struct Session: Decodable, Equatable {
        let pid: Int32
        var status: String?
        var name: String?
        var cwd: String?
        var kind: String?
        var updatedAt: Double?
        var sessionId: String?
        var waitingFor: String?
        /// The profile folder the session was found in, such as `~/.claude2`.
        var profile: URL?

        /// The session's title, or its folder when it has none yet.
        var title: String {
            if let name, !name.isEmpty { return name }
            return cwd.map { URL(fileURLWithPath: $0).lastPathComponent } ?? "Claude session"
        }
    }

    /// Sessions whose process exists, in every profile, most recently active first.
    /// A crashed session leaves its file behind, hence `isAlive`.
    static func live(in directories: [URL] = directories(), isAlive: (Int32) -> Bool = { kill($0, 0) == 0 }) -> [Session] {
        directories.flatMap { directory -> [Session] in
            let files = (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? []
            return files.filter { $0.pathExtension == "json" }.compactMap { file in
                guard let data = try? Data(contentsOf: file),
                      var session = try? JSONDecoder().decode(Session.self, from: data), isAlive(session.pid) else { return nil }
                session.profile = directory.deletingLastPathComponent()
                return session
            }
        }
        .sorted { ($0.updatedAt ?? 0) > ($1.updatedAt ?? 0) }
    }
}
