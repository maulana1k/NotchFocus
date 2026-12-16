import SwiftUI

@main
struct NotchFocusApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate

    var body: some Scene {
        Settings { SettingsView(model: delegate.model) }
    }
}
