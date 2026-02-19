import SwiftUI

@main
struct TypeRewriteApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        // No window — this is a menu bar only app.
        // The AppDelegate handles the status item and all UI.
        Settings {
            EmptyView()
        }
    }
}
