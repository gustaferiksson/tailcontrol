import SwiftUI

@main
struct TailcontrolApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        Settings {
            SettingsView(tailnet: .shared)
                .environment(appDelegate.updater)
        }
    }
}
