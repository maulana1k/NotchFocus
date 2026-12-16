import Foundation
import Testing
@testable import NotchFocus

@MainActor
struct TaskStoreTests {
    private func makeStore(_ directory: URL = tempDirectory()) -> TaskStore {
        TaskStore(store: JSONStore(directory: directory))
    }

    private func titles(_ store: TaskStore) -> [String] { store.tasks.map(\.title) }

    // MARK: Ordering

    @Test func newTasksGoBelowOpenTasksAndAboveCompletedOnes() {
        let store = makeStore()
        let a = store.addTask("A", tagID: nil)!
        store.addTask("B", tagID: nil)
        store.toggle(a.id)
        store.addTask("C", tagID: nil)
        #expect(titles(store) == ["B", "C", "A"])
    }

    @Test func completingSinksAndReopeningReturnsToTheBottomOfTheOpenTasks() {
        let store = makeStore()
        let a = store.addTask("A", tagID: nil)!
        store.addTask("B", tagID: nil)
        store.addTask("C", tagID: nil)
        store.toggle(a.id)
        #expect(titles(store) == ["B", "C", "A"])
        store.toggle(a.id)
        #expect(titles(store) == ["B", "C", "A"])
        let b = store.tasks[0]
        store.toggle(b.id)
        store.toggle(a.id)
        store.toggle(a.id)
        #expect(titles(store) == ["C", "A", "B"])
    }

    @Test func dragReordersOpenTasksOnly() {
        let store = makeStore()
        let done = store.addTask("Done", tagID: nil)!
        store.addTask("A", tagID: nil)
        store.addTask("B", tagID: nil)
        store.addTask("C", tagID: nil)
        store.toggle(done.id)
        store.moveOpen(from: IndexSet(integer: 2), to: 0)
        #expect(titles(store) == ["C", "A", "B", "Done"])
        store.moveOpen(from: IndexSet(integer: 3), to: 0)
        #expect(titles(store) == ["C", "A", "B", "Done"])
        store.moveOpen(from: IndexSet(integer: 0), to: 99)
        #expect(titles(store) == ["A", "B", "C", "Done"])
    }

    @Test func keyboardMovesShiftPriorityAndStopAtTheEdges() {
        let store = makeStore()
        let a = store.addTask("A", tagID: nil)!
        let b = store.addTask("B", tagID: nil)!
        let done = store.addTask("Done", tagID: nil)!
        store.toggle(done.id)
        store.moveUp(b.id)
        #expect(titles(store) == ["B", "A", "Done"])
        store.moveUp(b.id)
        #expect(titles(store) == ["B", "A", "Done"])
        store.moveDown(a.id)
        #expect(titles(store) == ["B", "A", "Done"])
        store.moveDown(b.id)
        #expect(titles(store) == ["A", "B", "Done"])
    }

    @Test func blankTitlesAreIgnoredAndOnlyOpenTasksAreCounted() {
        let store = makeStore()
        #expect(store.addTask("   ", tagID: nil) == nil)
        store.addTask("A", tagID: nil)
        let p = store.addTask("P", tagID: nil)!
        #expect(store.openCount == 2)
        store.toggle(p.id)
        #expect(store.openCount == 1)
    }

    // MARK: Tags

    @Test func tagsStartEmpty() {
        let store = makeStore()
        #expect(store.tags.isEmpty)
    }

    @Test func newTagsCycleThroughThePaletteSoNeighboursDiffer() {
        let store = makeStore()
        let colors = (0..<12).map { store.createTag(named: "T\($0)")!.color }
        #expect(Array(colors.prefix(11)) == TagColor.allCases)
        #expect(colors[11] == TagColor.allCases[0])
        #expect(zip(colors, colors.dropFirst()).allSatisfy { $0 != $1 })
    }

    @Test func creatingAnExistingNameReturnsTheExistingTag() {
        let store = makeStore()
        let first = store.createTag(named: "Bug fix")!
        let again = store.createTag(named: "  bug FIX ")!
        #expect(first.id == again.id)
        #expect(store.tags.count == 1)
        #expect(store.createTag(named: "  ") == nil)
    }

    @Test func renamingATagUpdatesEveryTaskThatUsesIt() {
        let store = makeStore()
        let tag = store.createTag(named: "Meeting")!
        let task = store.addTask("Sync", tagID: tag.id)!
        store.addTask("Plan", tagID: tag.id)
        #expect(store.renameTag(tag.id, to: "Calls"))
        let names = store.tasks.map { store.tag($0.tagID)?.name }
        #expect(names == ["Calls", "Calls"])
        #expect(store.tasks.first?.id == task.id)
    }

    @Test func renameRejectsEmptyAndDuplicateNames() {
        let store = makeStore()
        let a = store.createTag(named: "A")!
        store.createTag(named: "B")
        #expect(!store.renameTag(a.id, to: " "))
        #expect(!store.renameTag(a.id, to: "b"))
        #expect(store.renameTag(a.id, to: "a"))
    }

    @Test func deletingATagKeepsItsTasksUntagged() {
        let store = makeStore()
        let tag = store.createTag(named: "Review")!
        store.addTask("PR", tagID: tag.id)
        store.deleteTag(tag.id)
        #expect(store.tasks.count == 1)
        #expect(store.tasks[0].tagID == nil)
        #expect(store.lastUsedTag == nil)
    }

    @Test func theLastUsedTagIsRememberedAndOrdersThePopover() {
        let store = makeStore()
        let a = store.createTag(named: "A")!
        let b = store.createTag(named: "B")!
        store.addTask("one", tagID: a.id)
        store.addTask("two", tagID: b.id)
        #expect(store.lastUsedTag?.id == b.id)
        #expect(store.tags.map(\.name) == ["B", "A"])
        store.setLastUsedTag(nil)
        #expect(store.lastUsedTag == nil)
    }

    // MARK: Persistence

    @Test func everythingPersistsAcrossReload() {
        let directory = tempDirectory()
        let store = makeStore(directory)
        let tag = store.createTag(named: "Bug fix")!
        let a = store.addTask("A", tagID: tag.id)!
        store.addTask("B", tagID: nil)
        store.toggle(a.id)

        let reloaded = makeStore(directory)
        #expect(titles(reloaded) == ["B", "A"])
        #expect(reloaded.tasks[1].isDone)
        #expect(reloaded.tags == store.tags)
        #expect(reloaded.lastUsedTag?.id == store.lastUsedTag?.id)
        let next = reloaded.createTag(named: "Next")!
        #expect(next.color == TagColor.allCases[1])
    }

    @Test func aCorruptFileIsMovedAsideNotOverwritten() throws {
        let directory = tempDirectory()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try Data("not json".utf8).write(to: directory.appendingPathComponent("tasks.json"))
        let store = makeStore(directory)
        #expect(store.tasks.isEmpty)
        #expect(FileManager.default.fileExists(atPath: directory.appendingPathComponent("tasks.json.corrupt").path))
    }

    // MARK: Archive

    @Test func tasksDoneEarlierDaysMoveToTheArchiveAtDayEnd() {
        let box = ClockBox(utcDate(2026, 12, 14, 10))
        let store = TaskStore(store: JSONStore(directory: tempDirectory()), clock: { box.now })
        let old = store.addTask("Yesterday's", tagID: nil)!
        store.addTask("Open", tagID: nil)
        store.toggle(old.id)
        box.now = utcDate(2026, 12, 15, 9)
        let today = store.addTask("Today's", tagID: nil)!
        store.toggle(today.id)

        store.archiveFinished(asOf: box.now, calendar: utc)
        #expect(titles(store) == ["Open", "Today's"])
        #expect(store.archived.map(\.title) == ["Yesterday's"])
        #expect(store.archived.count == 1)

        store.archiveFinished(asOf: utcDate(2026, 12, 16, 0, 0, 1), calendar: utc)
        #expect(titles(store) == ["Open"])
        #expect(store.archived.map(\.title) == ["Today's", "Yesterday's"])
    }

    @Test func reopeningATaskClearsItsCompletionTimeSoItIsNeverArchived() {
        let box = ClockBox(utcDate(2026, 12, 14, 10))
        let store = TaskStore(store: JSONStore(directory: tempDirectory()), clock: { box.now })
        let task = store.addTask("A", tagID: nil)!
        store.toggle(task.id)
        store.toggle(task.id)
        store.archiveFinished(asOf: utcDate(2026, 12, 20), calendar: utc)
        #expect(titles(store) == ["A"])
        #expect(store.archived.count == 0)
    }

    @Test func archivedTasksCanBeDeletedAndTheyLoseDeletedTags() {
        let box = ClockBox(utcDate(2026, 12, 14, 10))
        let store = TaskStore(store: JSONStore(directory: tempDirectory()), clock: { box.now })
        let tag = store.createTag(named: "Review")!
        let task = store.addTask("PR", tagID: tag.id)!
        store.toggle(task.id)
        store.archiveFinished(asOf: utcDate(2026, 12, 15), calendar: utc)
        store.deleteTag(tag.id)
        #expect(store.archived[0].tagID == nil)
        store.deleteArchived(task.id)
        #expect(store.archived.count == 0)
    }

    @Test func theArchiveSurvivesReload() {
        let directory = tempDirectory()
        let box = ClockBox(utcDate(2026, 12, 14, 10))
        let store = TaskStore(store: JSONStore(directory: directory), clock: { box.now })
        let task = store.addTask("A", tagID: nil)!
        store.toggle(task.id)
        store.archiveFinished(asOf: utcDate(2026, 12, 15), calendar: utc)
        #expect(makeStore(directory).archived.map(\.title) == ["A"])
    }

    // MARK: Migration

    @Test func theOldWorkAndPersonalListsMergeWithoutLosingTasksOrTags() throws {
        let directory = tempDirectory()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let json = #"""
        {"work":{"tasks":[{"id":"00000000-0000-0000-0000-000000000001","title":"W open","isDone":false},
                          {"id":"00000000-0000-0000-0000-000000000002","title":"W done","isDone":true}],
                 "tags":[{"id":"00000000-0000-0000-0000-0000000000A1","name":"Review","color":"red","useStamp":1}],
                 "nextColorIndex":1,"useCounter":1},
         "personal":{"tasks":[{"id":"00000000-0000-0000-0000-000000000003","title":"P open","isDone":false,
                               "tagID":"00000000-0000-0000-0000-0000000000B1"}],
                     "archive":[{"id":"00000000-0000-0000-0000-000000000004","title":"P old","isDone":true}],
                     "tags":[{"id":"00000000-0000-0000-0000-0000000000B1","name":"review","color":"red","useStamp":0}],
                     "nextColorIndex":1,"useCounter":0}}
        """#
        try Data(json.utf8).write(to: directory.appendingPathComponent("tasks.json"))
        let store = makeStore(directory)
        #expect(titles(store) == ["W open", "P open", "W done"])
        #expect(store.archived.map(\.title) == ["P old"])
        #expect(store.tags.map(\.name) == ["Review"])
        #expect(store.tag(store.tasks[1].tagID)?.name == "Review")

        store.addTask("New", tagID: nil)
        #expect(titles(makeStore(directory)) == ["W open", "P open", "New", "W done"])
    }
}
