import XCTest
@testable import CloudBills

@MainActor
final class AppStateTests: XCTestCase {

    func test_menuBarTitle_initialState() {
        let state = AppState(autoStart: false)
        XCTAssertEqual(state.menuBarTitle, "☁ …")
    }

    func test_menuBarTitle_offline() {
        let state = AppState(autoStart: false)
        state.fetchError = "Connection refused"
        XCTAssertEqual(state.menuBarTitle, "☁ offline")
    }

    func test_menuBarTitle_withData() {
        let state = AppState(autoStart: false)
        state.balances = [
            BalanceItem(provider: "aws", account: "prod", totalCost: 14.73,
                        currency: "USD", lastUpdated: "2026-04-22T00:00:00Z", error: nil),
            BalanceItem(provider: "gcp", account: "main", totalCost: 8.20,
                        currency: "USD", lastUpdated: "2026-04-22T00:00:00Z", error: nil),
        ]
        XCTAssertEqual(state.menuBarTitle, "☁ $22.93")
    }

    func test_menuBarTitle_skipsErrorAccounts() {
        let state = AppState(autoStart: false)
        state.balances = [
            BalanceItem(provider: "aws", account: "prod", totalCost: 14.73,
                        currency: "USD", lastUpdated: "2026-04-22T00:00:00Z", error: nil),
            BalanceItem(provider: "oci", account: "prod", totalCost: nil,
                        currency: nil, lastUpdated: nil, error: "credentials expired"),
        ]
        XCTAssertEqual(state.menuBarTitle, "☁ $14.73")
    }

    func test_defaultBackendMode_isLocal() {
        UserDefaults.standard.removeObject(forKey: "backendMode")
        let state = AppState(autoStart: false)
        XCTAssertEqual(state.backendMode, .local)
    }

    func test_fetchSetsError_whenLocalAndNoPort() async {
        let state = AppState(autoStart: false)
        state.backendMode = .local
        // sidecar.port is nil — fetch should set fetchError without network call
        await state.fetch()
        XCTAssertNotNil(state.fetchError)
        XCTAssertTrue(state.balances.isEmpty)
    }
}
