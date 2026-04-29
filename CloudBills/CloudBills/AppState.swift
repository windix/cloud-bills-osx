import SwiftUI

@Observable
@MainActor
final class AppState {
    let sidecar = SidecarManager()

    var balances: [BalanceItem] = []
    var isLoading = false
    var fetchError: String? = nil
    var lastUpdated: Date? = nil

    var backendMode: BackendMode {
        didSet { UserDefaults.standard.set(backendMode.rawValue, forKey: "backendMode") }
    }
    var remoteAPIURL: String {
        didSet { UserDefaults.standard.set(remoteAPIURL, forKey: "remoteAPIURL") }
    }

    private var refreshTimer: Timer?

    var menuBarTitle: String {
        if balances.isEmpty {
            return fetchError != nil ? "☁ offline" : "☁ …"
        }
        let total = balances.compactMap(\.totalCost).reduce(0, +)
        return String(format: "☁ $%.2f", total)
    }

    /// `autoStart: false` skips the initial fetch and timer — used in tests.
    init(autoStart: Bool = true) {
        self.backendMode = BackendMode(
            rawValue: UserDefaults.standard.string(forKey: "backendMode") ?? ""
        ) ?? .local
        self.remoteAPIURL = UserDefaults.standard.string(forKey: "remoteAPIURL")
            ?? "http://localhost:3000"

        guard autoStart else { return }
        Task {
            if backendMode == .local {
                await sidecar.start()
            }
            await fetch()
        }
        scheduleTimer()
    }

    func fetch() async {
        let urlString: String
        switch backendMode {
        case .local:
            guard let port = sidecar.port else {
                fetchError = sidecar.error ?? "Backend not running"
                return
            }
            urlString = "http://localhost:\(port)"
        case .remote:
            urlString = remoteAPIURL
        }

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

    func setBackendMode(_ mode: BackendMode) async {
        backendMode = mode
        switch mode {
        case .local:
            await sidecar.start()
        case .remote:
            sidecar.stop()
        }
        await fetch()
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
