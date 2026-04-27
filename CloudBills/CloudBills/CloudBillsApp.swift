import SwiftUI

@main
struct CloudBillsApp: App {
    @State private var state = AppState()

    var body: some Scene {
        MenuBarExtra(state.menuBarTitle) {
            MenuBarView()
                .environment(state)
        }
        .menuBarExtraStyle(.window)

        Settings {
            PreferencesView()
        }
    }
}
