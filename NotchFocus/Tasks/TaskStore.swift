import Foundation
import Observation

@Observable @MainActor
final class TaskStore {
    private static let file = "tasks.json"

    private var data: TaskData

    @ObservationIgnored private let store: JSONStore
    @ObservationIgnored private let clock: () -> Date

    init(store: JSONStore, clock: @escaping () -> Date = { Date() }) {
        self.store = store
        self.clock = clock
        data = store.load(TaskData.self, from: Self.file) ?? TaskData()
    }

    // MARK: Queries

    var tasks: [TodoTask] { data.tasks }

    var openCount: Int { data.tasks.filter { !$0.isDone }.count }

    /// Most recently used first.
    var tags: [Tag] {
        data.tags.sorted { $0.useStamp != $1.useStamp ? $0.useStamp > $1.useStamp : $0.name < $1.name }
    }

    func tag(_ id: UUID?) -> Tag? {
        guard let id else { return nil }
        return data.tags.first { $0.id == id }
    }

    var lastUsedTag: Tag? { tag(data.lastUsedTagID) }

    /// Tasks completed on earlier days, newest first.
    var archived: [TodoTask] { data.archive }

    // MARK: Tasks

    @discardableResult
    func addTask(_ title: String, tagID: UUID?) -> TodoTask? {
        let title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return nil }
        let validTag = tag(tagID)?.id
        let task = TodoTask(title: title, tagID: validTag)
        mutate { data in
            data.tasks.insert(task, at: data.tasks.prefix { !$0.isDone }.count)
        }
        setLastUsedTag(validTag)
        return task
    }

    func toggle(_ id: UUID) {
        mutate { data in
            guard let index = data.tasks.firstIndex(where: { $0.id == id }) else { return }
            var task = data.tasks.remove(at: index)
            task.isDone.toggle()
            task.completedAt = task.isDone ? clock() : nil
            if task.isDone {
                data.tasks.append(task)
            } else {
                data.tasks.insert(task, at: data.tasks.prefix { !$0.isDone }.count)
            }
        }
    }

    func editTitle(_ id: UUID, to title: String) {
        let title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return }
        mutate { data in
            if let index = data.tasks.firstIndex(where: { $0.id == id }) { data.tasks[index].title = title }
        }
    }

    func setTag(_ tagID: UUID?, on id: UUID) {
        let validTag = tag(tagID)?.id
        mutate { data in
            if let index = data.tasks.firstIndex(where: { $0.id == id }) { data.tasks[index].tagID = validTag }
        }
    }

    func delete(_ id: UUID) {
        mutate { $0.tasks.removeAll { $0.id == id } }
    }

    /// Reorders open tasks only; completed tasks stay at the bottom.
    func moveOpen(from source: IndexSet, to destination: Int) {
        let open = openCount
        guard source.allSatisfy({ $0 < open }) else { return }
        mutate { $0.tasks.move(fromOffsets: source, toOffset: min(destination, open)) }
    }

    func moveUp(_ id: UUID) { shift(id, by: -1) }

    func moveDown(_ id: UUID) { shift(id, by: 1) }

    private func shift(_ id: UUID, by offset: Int) {
        let open = openCount
        mutate { data in
            guard let index = data.tasks.firstIndex(where: { $0.id == id }), index < open else { return }
            let target = index + offset
            guard (0..<open).contains(target) else { return }
            data.tasks.swapAt(index, target)
        }
    }

    // MARK: Archive

    /// At the end of the day, completed tasks leave the list and move to the archive. Anything
    /// completed before today moves; what was finished today stays until midnight passes.
    func archiveFinished(asOf now: Date, calendar: Calendar) {
        let startOfToday = calendar.startOfDay(for: now)
        let moving = data.tasks.filter { $0.isDone && ($0.completedAt ?? .distantPast) < startOfToday }
        guard !moving.isEmpty else { return }
        let ids = Set(moving.map(\.id))
        mutate { data in
            data.tasks.removeAll { ids.contains($0.id) }
            data.archive = (moving + data.archive).sorted { ($0.completedAt ?? .distantPast) > ($1.completedAt ?? .distantPast) }
        }
    }

    func deleteArchived(_ id: UUID) {
        mutate { $0.archive.removeAll { $0.id == id } }
    }

    // MARK: Tags

    /// Creates a tag, or returns the existing one with the same name (case-insensitive).
    @discardableResult
    func createTag(named name: String) -> Tag? {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return nil }
        if let existing = data.tags.first(where: { $0.name.caseInsensitiveCompare(name) == .orderedSame }) {
            return existing
        }
        var created: Tag?
        mutate { data in
            let color = TagColor.allCases[data.nextColorIndex % TagColor.allCases.count]
            data.nextColorIndex += 1
            let tag = Tag(name: name, color: color)
            data.tags.append(tag)
            created = tag
        }
        return created
    }

    /// Returns false for an empty name or one already used by another tag.
    @discardableResult
    func renameTag(_ id: UUID, to name: String) -> Bool {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty,
              !data.tags.contains(where: { $0.id != id && $0.name.caseInsensitiveCompare(name) == .orderedSame })
        else { return false }
        mutate { data in
            if let index = data.tags.firstIndex(where: { $0.id == id }) { data.tags[index].name = name }
        }
        return true
    }

    /// Tasks keep existing and become untagged.
    func deleteTag(_ id: UUID) {
        mutate { data in
            data.tags.removeAll { $0.id == id }
            for index in data.tasks.indices where data.tasks[index].tagID == id { data.tasks[index].tagID = nil }
            for index in data.archive.indices where data.archive[index].tagID == id { data.archive[index].tagID = nil }
            if data.lastUsedTagID == id { data.lastUsedTagID = nil }
        }
    }

    /// Remembers the tag for the next new task; `nil` means "No tag".
    func setLastUsedTag(_ id: UUID?) {
        let valid = tag(id)?.id
        mutate { data in
            data.lastUsedTagID = valid
            if let valid, let index = data.tags.firstIndex(where: { $0.id == valid }) {
                data.useCounter += 1
                data.tags[index].useStamp = data.useCounter
            }
        }
    }

    // MARK: Private

    private func mutate(_ change: (inout TaskData) -> Void) {
        change(&data)
        store.save(data, to: Self.file)
    }
}
