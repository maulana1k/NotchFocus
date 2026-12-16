import Foundation
import SwiftUI

/// The Apple system palette, in the order new tags cycle through it.
enum TagColor: String, Codable, CaseIterable, Identifiable, Sendable {
    case red, orange, yellow, green, mint, teal, cyan, blue, indigo, purple, pink

    var id: String { rawValue }
    var title: String { rawValue.capitalized }

    var color: Color {
        switch self {
        case .red: .red
        case .orange: .orange
        case .yellow: .yellow
        case .green: .green
        case .mint: .mint
        case .teal: .teal
        case .cyan: .cyan
        case .blue: .blue
        case .indigo: .indigo
        case .purple: .purple
        case .pink: .pink
        }
    }
}

struct Tag: Codable, Identifiable, Equatable, Sendable {
    var id = UUID()
    var name: String
    var color: TagColor
    /// Higher means used more recently; drives the popover ordering.
    var useStamp = 0
}

struct TodoTask: Codable, Identifiable, Equatable, Sendable {
    var id = UUID()
    var title: String
    var tagID: UUID?
    var isDone = false
    /// When it was completed; nil while open (and for tasks saved before this existed).
    var completedAt: Date?
}

/// Everything in `tasks.json`.
struct TaskData: Codable, Equatable, Sendable {
    /// Open tasks first (order is priority), completed tasks after, until the day ends.
    var tasks: [TodoTask] = []
    /// Tasks completed on an earlier day, newest first. Shown in the "All" tab.
    var archive: [TodoTask] = []
    var tags: [Tag] = []
    var nextColorIndex = 0
    var useCounter = 0
    var lastUsedTagID: UUID?

    init() {}

    private enum CodingKeys: String, CodingKey {
        case tasks, archive, tags, nextColorIndex, useCounter, lastUsedTagID
    }

    /// Files written before the single list held separate Work and Personal lists.
    private enum LegacyKeys: String, CodingKey { case work, personal }

    init(from decoder: Decoder) throws {
        let legacy = try decoder.container(keyedBy: LegacyKeys.self)
        if legacy.contains(.work) || legacy.contains(.personal) {
            let work = try legacy.decodeIfPresent(TaskData.self, forKey: .work) ?? TaskData()
            let personal = try legacy.decodeIfPresent(TaskData.self, forKey: .personal) ?? TaskData()
            self = work.merged(with: personal)
            return
        }
        let c = try decoder.container(keyedBy: CodingKeys.self)
        tasks = try c.decodeIfPresent([TodoTask].self, forKey: .tasks) ?? []
        archive = try c.decodeIfPresent([TodoTask].self, forKey: .archive) ?? []
        tags = try c.decodeIfPresent([Tag].self, forKey: .tags) ?? []
        nextColorIndex = try c.decodeIfPresent(Int.self, forKey: .nextColorIndex) ?? 0
        useCounter = try c.decodeIfPresent(Int.self, forKey: .useCounter) ?? 0
        lastUsedTagID = try c.decodeIfPresent(UUID.self, forKey: .lastUsedTagID)
    }

    /// Appends `other`, joining tags that share a name (case-insensitive) into this list's tag.
    private func merged(with other: TaskData) -> TaskData {
        var result = self
        var replacement: [UUID: UUID] = [:]
        for tag in other.tags {
            if let same = result.tags.first(where: { $0.name.caseInsensitiveCompare(tag.name) == .orderedSame }) {
                replacement[tag.id] = same.id
            } else {
                result.tags.append(tag)
                result.nextColorIndex += 1
            }
        }
        func retagged(_ task: TodoTask) -> TodoTask {
            var task = task
            if let id = task.tagID, let new = replacement[id] { task.tagID = new }
            return task
        }
        let all = tasks + other.tasks.map(retagged)
        result.tasks = all.filter { !$0.isDone } + all.filter { $0.isDone }
        result.archive = (archive + other.archive.map(retagged))
            .sorted { ($0.completedAt ?? .distantPast) > ($1.completedAt ?? .distantPast) }
        result.useCounter = max(useCounter, other.useCounter)
        result.lastUsedTagID = lastUsedTagID ?? other.lastUsedTagID.map { replacement[$0] ?? $0 }
        return result
    }
}
