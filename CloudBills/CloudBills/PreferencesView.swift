import SwiftUI

struct PreferencesView: View {
    // @AppStorage reads/writes UserDefaults under the given key automatically.
    // The keys "apiURL" and "refreshInterval" must exactly match what AppState reads.
    @AppStorage("apiURL") private var apiURL = "http://localhost:3000"
    @AppStorage("refreshInterval") private var refreshInterval: Double = 3600

    var body: some View {
        Form {
            TextField("API Base URL", text: $apiURL)
            Picker("Refresh interval", selection: $refreshInterval) {
                Text("15 minutes").tag(900.0)
                Text("30 minutes").tag(1800.0)
                Text("1 hour").tag(3600.0)
                Text("2 hours").tag(7200.0)
            }
        }
        .padding(20)
        .frame(width: 340)
    }
}
