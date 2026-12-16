import SwiftUI

struct TasksColumn: View {
    let model: AppModel

    var body: some View {
        VStack(spacing: Metrics.sectionGap) {
            TabSwitcher(model: model)
            if model.showsAll {
                ArchiveListView(model: model)
                    .frame(minHeight: 0, maxHeight: .infinity)
            } else {
                TaskListView(model: model)
                    .frame(minHeight: 0, maxHeight: .infinity)
                AddTaskRow(model: model)
            }
        }
        .frame(maxHeight: .infinity)
    }
}

/// The two tabs: the current list, and "All" (completed on earlier days).
private enum Section: String, CaseIterable, Identifiable {
    case today, all

    var id: String { rawValue }
    var title: String { self == .today ? "Today" : "All" }

    @MainActor
    func count(_ model: AppModel) -> Int {
        self == .today ? model.tasks.openCount : model.tasks.archived.count
    }

    @MainActor
    func isSelected(_ model: AppModel) -> Bool { model.showsAll == (self == .all) }

    @MainActor
    func select(_ model: AppModel) { model.showsAll = self == .all }
}

/// The "Tasks" title with the Today / All switch beside it.
struct TabSwitcher: View {
    let model: AppModel

    var body: some View {
        HStack(spacing: 12) {
            SectionTitle(text: "Tasks")
            Spacer()
            ForEach(Section.allCases) { section in
                let isSelected = section.isSelected(model)
                let count = section.count(model)
                Button { section.select(model) } label: {
                    Text("\(section.title) \(count)")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(isSelected ? Color.primary : Color.secondary.opacity(0.6))
                        .contentShape(Rectangle())
                }
                .buttonStyle(PressStyle())
                .accessibilityLabel(section == .all ? "All, \(count) completed" : "\(section.title), \(count) open task\(count == 1 ? "" : "s")")
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
    }
}

struct TaskListView: View {
    private static let rowHeight = Metrics.rowHeight

    let model: AppModel
    @State private var selection: UUID?
    @State private var editingID: UUID?
    /// Drag-to-reorder: the row being held, where it started, and how far the pointer has
    /// moved from the slot it currently occupies. The list reorders live as you drag, so the
    /// held row is already in its final place when you let go.
    @State private var draggingID: UUID?
    @State private var startIndex = 0
    @State private var dragOffset: CGFloat = 0

    var body: some View {
        let tasks = model.tasks.tasks
        ScrollView {
            VStack(spacing: 0) {
                ForEach(tasks) { task in
                    let isDragging = draggingID == task.id
                    TaskRow(model: model, task: task, editingID: $editingID,
                            onDragChanged: { drag(task.id, translation: $0) },
                            onDragEnded: endDrag)
                        .frame(height: Self.rowHeight)
                        .background(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(Color.white.opacity(isDragging ? 0.16 : selection == task.id ? 0.06 : 0)))
                        .scaleEffect(isDragging ? 1.03 : 1)
                        .shadow(color: .black.opacity(isDragging ? 0.35 : 0), radius: 12, y: 6)
                        .offset(y: isDragging ? dragOffset : 0)
                        .zIndex(isDragging ? 1 : 0)
                        .contentShape(Rectangle())
                        .onTapGesture { selection = task.id }
                }
            }
        }
        .overlay {
            if tasks.isEmpty {
                Text("No tasks yet").foregroundStyle(.secondary)
            }
        }
        .focusable()
        .focusEffectDisabled()
        .onKeyPress(.upArrow, phases: .down) { press in
            guard press.modifiers.contains(.command), let selection else { return .ignored }
            withAnimation(.smooth(duration: 0.3)) { model.tasks.moveUp(selection) }
            return .handled
        }
        .onKeyPress(.downArrow, phases: .down) { press in
            guard press.modifiers.contains(.command), let selection else { return .ignored }
            withAnimation(.smooth(duration: 0.3)) { model.tasks.moveDown(selection) }
            return .handled
        }
    }

    private func drag(_ id: UUID, translation: CGFloat) {
        let tasks = model.tasks.tasks
        guard let current = tasks.firstIndex(where: { $0.id == id }) else { return }
        if draggingID != id {
            draggingID = id
            startIndex = current
            selection = id
        }
        let openCount = model.tasks.openCount
        let target = min(max(startIndex + Int((translation / Self.rowHeight).rounded()), 0), openCount - 1)
        if target != current {
            withAnimation(.smooth(duration: 0.25)) {
                model.tasks.moveOpen(from: IndexSet(integer: current), to: target > current ? target + 1 : target)
            }
        }
        // The row's slot moved by (target - startIndex) rows; keep it under the pointer.
        dragOffset = translation - CGFloat(target - startIndex) * Self.rowHeight
    }

    private func endDrag() {
        withAnimation(.smooth(duration: 0.25)) {
            dragOffset = 0
            draggingID = nil
        }
    }
}

/// Everything completed on earlier days, newest first, grouped by the day it was finished.
struct ArchiveListView: View {
    let model: AppModel

    var body: some View {
        let calendar = Calendar.current
        let entries = model.tasks.archived  // already newest first
        let days = Dictionary(grouping: entries) { calendar.startOfDay(for: $0.completedAt ?? .distantPast) }
            .sorted { $0.key > $1.key }
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                ForEach(days, id: \.key) { day, items in
                    Text(Self.title(for: day, calendar: calendar))
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .padding(.top, 10)
                        .padding(.bottom, 4)
                    ForEach(items) { task in
                        ArchiveRow(model: model, task: task)
                    }
                }
            }
        }
        .overlay {
            if entries.isEmpty {
                Text("Finished tasks from earlier days show up here")
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
            }
        }
    }

    private static func title(for day: Date, calendar: Calendar) -> String {
        if calendar.isDateInYesterday(day) { return "Yesterday" }
        return day.formatted(.dateTime.weekday(.wide).day().month(.abbreviated))
    }
}

private struct ArchiveRow: View {
    let model: AppModel
    let task: TodoTask

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 18))
                .foregroundStyle(Color.green.opacity(0.7))
                .frame(width: 30, height: 30)
                .accessibilityHidden(true)
            Text(task.title)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Spacer(minLength: 4)
            if let tag = model.tasks.tag(task.tagID) { TagCapsule(tag: tag) }
        }
        .frame(height: Metrics.rowHeight)
        .contextMenu {
            Button("Delete", role: .destructive) {
                withAnimation(.smooth(duration: 0.3)) { model.tasks.deleteArchived(task.id) }
            }
        }
    }
}

struct TaskRow: View {
    let model: AppModel
    let task: TodoTask
    @Binding var editingID: UUID?
    var onDragChanged: (CGFloat) -> Void
    var onDragEnded: () -> Void
    @State private var draft = ""
    @FocusState private var fieldFocused: Bool

    var body: some View {
        HStack(spacing: 10) {
            Button { withAnimation(.smooth(duration: 0.3)) { model.tasks.toggle(task.id) } } label: {
                Image(systemName: task.isDone ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 18))
                    .foregroundStyle(task.isDone ? Color.green : Color.secondary)
                    .frame(width: 30, height: 30)  // the whole square is the click target
                    .contentShape(Rectangle())
            }
            .buttonStyle(PressStyle())
            .accessibilityLabel(task.isDone ? "Mark \(task.title) as not done" : "Mark \(task.title) as done")

            if editingID == task.id {
                TextField("Task", text: $draft)
                    .textFieldStyle(.plain)
                    .focused($fieldFocused)
                    .onSubmit(commitEdit)
                    .onExitCommand { editingID = nil }
                    .onAppear {
                        draft = task.title
                        fieldFocused = true
                    }
            } else {
                Text(task.title)
                    .strikethrough(task.isDone)
                    .foregroundStyle(task.isDone ? .secondary : .primary)
                    .lineLimit(1)
            }
            Spacer(minLength: 4)
            if let tag = model.tasks.tag(task.tagID) { TagCapsule(tag: tag) }
            if !task.isDone {
                // Drag handle: only open tasks reorder.
                Image(systemName: "line.3.horizontal")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
                    .frame(width: 24, height: 32)
                    .contentShape(Rectangle())
                    .gesture(
                        DragGesture(minimumDistance: 1, coordinateSpace: .global)  // not .local: the row moves under the pointer
                            .onChanged { onDragChanged($0.translation.height) }
                            .onEnded { _ in onDragEnded() }
                    )
                    .accessibilityHidden(true)
            }
        }
        .padding(.vertical, 2)
        .font(.body)
        .opacity(task.isDone ? 0.65 : 1)
        .contextMenu {
            Button("Edit") { editingID = task.id }
            Menu("Tag") {
                Button("No tag") { model.tasks.setTag(nil, on: task.id) }
                ForEach(model.tasks.tags) { tag in
                    Button(tag.name) { model.tasks.setTag(tag.id, on: task.id) }
                }
            }
            Divider()
            Button("Delete", role: .destructive) {
                withAnimation(.smooth(duration: 0.3)) { model.tasks.delete(task.id) }
            }
        }
    }

    private func commitEdit() {
        model.tasks.editTitle(task.id, to: draft)
        editingID = nil
    }
}

struct AddTaskRow: View {
    let model: AppModel
    @State private var title = ""
    @FocusState private var isFocused: Bool
    @GestureState private var isPressed = false

    var body: some View {
        HStack(spacing: 8) {
            TextField("New task", text: $title)
                .textFieldStyle(.plain)
                .font(.system(size: 13))
                .padding(.horizontal, 12)
                .frame(height: Metrics.fieldHeight)
                .focused($isFocused)
                .glassEffect(.regular.tint(.white.opacity(isPressed ? 0.2 : isFocused ? 0.08 : 0.04)), in: .capsule)
                .overlay(GlassRim())
                .scaleEffect(isPressed ? 0.97 : 1)
                .animation(.smooth(duration: 0.15), value: isPressed)
                .simultaneousGesture(DragGesture(minimumDistance: 0).updating($isPressed) { _, pressed, _ in pressed = true })
                .contentShape(Capsule())
                .pointerStyle(.horizontalText)  // text cursor over the whole field, not just the text
                .onTapGesture { isFocused = true }
                .onSubmit(add)
            TagControl(model: model)
        }
    }

    private func add() {
        let tagID = model.tasks.lastUsedTag?.id
        guard model.tasks.addTask(title, tagID: tagID) != nil else { return }
        title = ""
    }
}
