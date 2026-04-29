import SwiftUI

@main
struct CloudBillsApp: App {
    @State private var state = AppState()
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        MenuBarExtra(state.menuBarTitle) {
            MenuBarView()
                .environment(state)
                .task { appDelegate.state = state }
        }
        .menuBarExtraStyle(.window)

        Settings {
            PreferencesView()
                .environment(state)
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    var state: AppState?

    func applicationWillTerminate(_ notification: Notification) {
        state?.sidecar.stop()
    }
}
