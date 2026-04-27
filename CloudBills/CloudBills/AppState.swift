import SwiftUI

@Observable
@MainActor
final class AppState {
    var balances: [BalanceItem] = []
    var isLoading = false
    var fetchError: String? = nil
    var lastUpdated: Date? = nil

    private var refreshTimer: Timer?

    /// Text shown in the menu bar item at all times.
    var menuBarTitle: String {
        if balances.isEmpty {
            return fetchError != nil ? "☁ offline" : "☁ …"
        }
        let total = balances.compactMap(\.totalCost).reduce(0, +)
        return String(format: "☁ $%.2f", total)
    }

    /// `autoStart: false` skips the initial fetch and timer — used in tests.
    init(autoStart: Bool = true) {
        guard autoStart else { return }
        Task { await fetch() }
        scheduleTimer()
    }

    func fetch() async {
        let urlString = UserDefaults.standard.string(forKey: "apiURL") ?? "http://localhost:3000"
        guard let url = URL(string: urlString) else { return }
        isLoading = true
        fetchError = nil
        do {
            balances = try await APIClient(baseURL: url).fetchBalance()
            lastUpdated = Date()
        } catch {
            fetchError = error.localizedDescription
        }
        isLoading = false
    }

    private func scheduleTimer() {
        let stored = UserDefaults.standard.double(forKey: "refreshInterval")
        let interval = stored > 0 ? stored : 3600
        refreshTimer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                await self?.fetch()
            }
        }
    }
}
