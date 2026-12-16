import SwiftUI

struct TagCapsule: View {
    let tag: Tag

    var body: some View {
        Text(tag.name)
            .font(.caption.weight(.semibold))
            .lineLimit(1)
            .padding(.horizontal, 9)
            .padding(.vertical, 3)
            .foregroundStyle(.secondary)
            .background(.white.opacity(0.1), in: .capsule)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Tag: \(tag.name)")
    }
}

/// The pill beside the new task field that opens the tag popover. Frosted, like the field.
struct TagControl: View {
    let model: AppModel
    @State private var isOpen = false

    var body: some View {
        let current = model.tasks.lastUsedTag
        Button { isOpen.toggle() } label: {
            HStack(spacing: 6) {
                Text(current?.name ?? "Tag").lineLimit(1)
                Image(systemName: "chevron.down")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(.secondary)
            }
            .font(.system(size: 12, weight: .medium))
            .padding(.horizontal, 12)
            .frame(height: Metrics.fieldHeight)
            .glassEffect(.regular.tint(.white.opacity(0.04)), in: .capsule)
            .overlay(GlassRim())
            .contentShape(Capsule())
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel(current.map { "Tag: \($0.name). Choose a tag" } ?? "Choose a tag")
        .popover(isPresented: $isOpen, arrowEdge: .bottom) {
            TagPopover(model: model, isPresented: $isOpen)
        }
    }
}

struct TagPopover: View {
    let model: AppModel
    @Binding var isPresented: Bool
    @State private var newName = ""

    var body: some View {
        let tags = model.tasks.tags
        let selected = model.tasks.lastUsedTag?.id
        VStack(alignment: .leading, spacing: 0) {
            ScrollView {
                VStack(spacing: 0) {
                    Button {
                        model.tasks.setLastUsedTag(nil)
                        isPresented = false
                    } label: {
                        HStack(spacing: 8) {
                            Text("No tag")
                            Spacer()
                            if selected == nil { Image(systemName: "checkmark").font(.system(size: 11, weight: .bold)) }
                        }
                        .padding(.trailing, 24)  // lines the checkmark up with the rows' own
                        .frame(height: 28)
                        .contentShape(.rect)
                    }
                    .buttonStyle(PressStyle())
                    ForEach(tags) { tag in
                        TagRow(model: model, tag: tag, isSelected: tag.id == selected) {
                            model.tasks.setLastUsedTag(tag.id)
                            isPresented = false
                        }
                        .frame(height: 28)
                    }
                }
            }
            .frame(height: min(CGFloat(tags.count + 1) * 28, 196))
            Divider().padding(.vertical, 6)
            HStack(spacing: 8) {
                Image(systemName: "plus").font(.system(size: 11, weight: .bold)).foregroundStyle(.secondary)
                TextField("New tag", text: $newName)
                    .textFieldStyle(.plain)
                    .onSubmit(createTag)
            }
            .frame(height: 24)
        }
        .font(.system(size: 13))
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .frame(width: 200)
    }

    private func createTag() {
        guard let tag = model.tasks.createTag(named: newName) else { return }
        model.tasks.setLastUsedTag(tag.id)
        newName = ""
        isPresented = false
    }
}

/// One tag with rename and delete. Selecting is optional (Settings has none).
struct TagRow: View {
    let model: AppModel
    let tag: Tag
    var isSelected = false
    var onSelect: (() -> Void)?

    @State private var isRenaming = false
    @State private var draft = ""
    @FocusState private var fieldFocused: Bool

    var body: some View {
        HStack(spacing: 8) {
            if isRenaming {
                TextField("Tag name", text: $draft)
                    .textFieldStyle(.roundedBorder)
                    .focused($fieldFocused)
                    .onSubmit(commitRename)
                    .onExitCommand { isRenaming = false }
            } else {
                Button { onSelect?() } label: {
                    HStack(spacing: 8) {
                        Text(tag.name).lineLimit(1)
                        Spacer(minLength: 4)
                        if isSelected { Image(systemName: "checkmark").font(.system(size: 11, weight: .bold)) }
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(PressStyle())
                .allowsHitTesting(onSelect != nil)
            }
            Menu {
                Button("Rename…") {
                    draft = tag.name
                    isRenaming = true
                    fieldFocused = true
                }
                Divider()
                Button("Delete", role: .destructive) { model.tasks.deleteTag(tag.id) }
            } label: {
                Image(systemName: "ellipsis").foregroundStyle(.tertiary).frame(width: 16, height: 20)
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .accessibilityLabel("Edit tag \(tag.name)")
        }
    }

    private func commitRename() {
        model.tasks.renameTag(tag.id, to: draft)
        isRenaming = false
    }
}
