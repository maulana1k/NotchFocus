import KeyboardShortcuts
import ServiceManagement
import SwiftUI

struct SettingsView: View {
    let model: AppModel
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled
    @State private var launchError: String?

    var body: some View {
        Form {
            Section("General") {
                KeyboardShortcuts.Recorder("Toggle panel", name: .togglePanel)
                Toggle("Launch at login", isOn: Binding(get: { launchAtLogin }, set: setLaunchAtLogin))
                if let launchError {
                    Text(launchError).font(.caption).foregroundStyle(.red)
                }
            }
            TagManagerSection(model: model)
        }
        .formStyle(.grouped)
        .frame(width: 460, height: 600)
    }

    private func setLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            launchError = nil
        } catch {
            launchError = "Couldn't change launch at login: \(error.localizedDescription)"
        }
        launchAtLogin = SMAppService.mainApp.status == .enabled
    }
}

private struct TagManagerSection: View {
    let model: AppModel
    @State private var newName = ""

    var body: some View {
        Section("Tags") {
            let tags = model.tasks.tags
            if tags.isEmpty {
                Text("No tags yet").foregroundStyle(.secondary)
            }
            ForEach(tags) { tag in
                TagRow(model: model, tag: tag)
            }
            TextField("New tag", text: $newName)
                .onSubmit {
                    model.tasks.createTag(named: newName)
                    newName = ""
                }
        }
    }
}
