import XCTest
@testable import CloudBills

// @MainActor matches AppState's isolation — all test methods run on the main actor.
@MainActor
final class AppStateTests: XCTestCase {

    func test_menuBarTitle_initialState() {
        let state = AppState(autoStart: false)
        // No balances, no error → show loading indicator
        XCTAssertEqual(state.menuBarTitle, "☁ …")
    }

    func test_menuBarTitle_offline() {
        let state = AppState(autoStart: false)
        state.fetchError = "Connection refused"
        // No balances but has error → show offline
        XCTAssertEqual(state.menuBarTitle, "☁ offline")
    }

    func test_menuBarTitle_withData() {
        let state = AppState(autoStart: false)
        state.balances = [
            BalanceItem(provider: "aws", account: "prod", totalCost: 14.73,
                        currency: "USD", lastUpdated: "2026-04-22T00:00:00Z", error: nil),
            BalanceItem(provider: "gcp", account: "main", totalCost: 8.20,
                        currency: "USD", lastUpdated: "2026-04-22T00:00:00Z", error: nil)
        ]
        XCTAssertEqual(state.menuBarTitle, "☁ $22.93")
    }

    func test_menuBarTitle_skipsErrorAccounts() {
        let state = AppState(autoStart: false)
        state.balances = [
            BalanceItem(provider: "aws", account: "prod", totalCost: 14.73,
                        currency: "USD", lastUpdated: "2026-04-22T00:00:00Z", error: nil),
            BalanceItem(provider: "oci", account: "prod", totalCost: nil,
                        currency: nil, lastUpdated: nil, error: "credentials expired")
        ]
        // Only the successful account ($14.73) contributes to the total
        XCTAssertEqual(state.menuBarTitle, "☁ $14.73")
    }
}
