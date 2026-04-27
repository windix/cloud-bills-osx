# Cloud Bills OSX — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build a macOS 14+ menu bar app that fetches cloud spend from the cloud-bills backend API (`GET /balance`) and shows a grouped per-provider cost summary in a SwiftUI popup.

**Architecture:** Pure SwiftUI using `MenuBarExtra` (`.window` style) for the menu bar item and popup, and a SwiftUI `Settings` scene for Preferences. An `@Observable @MainActor AppState` class owns all data, fetching, and auto-refresh logic. No third-party dependencies.

**Tech Stack:** Swift 6, SwiftUI, XCTest, URLSession (async/await), UserDefaults (@AppStorage)

---

## File Map

All files live inside an Xcode project created at `/Users/windix/learn/cloud-bills-osx/CloudBills/`.

| Path | Role |
|------|------|
| `CloudBills/CloudBills/CloudBillsApp.swift` | `@main` App struct — `MenuBarExtra` + `Settings` scenes |
| `CloudBills/CloudBills/Models.swift` | `BalanceItem` Codable struct |
| `CloudBills/CloudBills/APIClient.swift` | `async/await` `GET /balance` fetch |
| `CloudBills/CloudBills/AppState.swift` | `@Observable` data, fetch, timer, menu bar title |
| `CloudBills/CloudBills/MenuBarView.swift` | Popup UI — grouped list, footer buttons |
| `CloudBills/CloudBills/PreferencesView.swift` | Settings window — API URL, refresh interval |
| `CloudBills/CloudBillsTests/ModelsTests.swift` | JSON decode tests |
| `CloudBills/CloudBillsTests/APIClientTests.swift` | URLSession mock + fetch tests |
| `CloudBills/CloudBillsTests/AppStateTests.swift` | Menu bar title logic tests |

---

## Task 1: Create Xcode Project

**Files:**
- Create: `CloudBills/` (whole project, via Xcode UI)

- [ ] **Step 1: Open Xcode and create a new project**

  In Xcode menu bar: **File → New → Project…**

  - Template: **macOS → App**
  - Product Name: `CloudBills`
  - Interface: **SwiftUI**
  - Language: **Swift**
  - ☑ **Include Tests** (important — adds the test target)
  - Leave "Use Core Data" unchecked

  When asked for a save location: navigate to `/Users/windix/learn/cloud-bills-osx/` and click **Create**. Xcode creates a `CloudBills/` folder there.

- [ ] **Step 2: Set deployment target to macOS 14**

  In the Project Navigator (left sidebar), click the **CloudBills** project (blue icon). Under **Targets → CloudBills → General → Minimum Deployments**, set macOS to **14.0**.

- [ ] **Step 3: Suppress the Dock icon with LSUIElement**

  In Project Navigator, select **CloudBills → Info** tab (at the top of the target settings, not the file). Click the **+** at the bottom of the Custom macOS Application Target Properties section and add:

  - Key: `Application is agent (UIElement)`
  - Type: `Boolean`
  - Value: `YES`

  (Xcode displays the human-readable name; the underlying key written to Info.plist is `LSUIElement`.)

- [ ] **Step 4: Delete the auto-generated ContentView.swift**

  In Project Navigator, right-click `ContentView.swift` → **Delete → Move to Trash**.

- [ ] **Step 5: Build to confirm clean state**

  Press **⌘B**. Expected: **Build Succeeded** in the toolbar. (There will be a compile error about the missing `ContentView` reference in `CloudBillsApp.swift` — that's fine, we replace it in Task 7.)

  If the error prevents a clean build, open `CloudBillsApp.swift` and temporarily replace the body with:
  ```swift
  var body: some Scene {
      Settings { Text("placeholder") }
  }
  ```
  We'll overwrite this entirely in Task 7.

- [ ] **Step 6: Commit**

  ```bash
  cd /Users/windix/learn/cloud-bills-osx
  git add CloudBills/
  git commit -m "feat: scaffold CloudBills Xcode project (macOS 14, SwiftUI, LSUIElement)"
  ```

---

## Task 2: Models

**Files:**
- Create: `CloudBills/CloudBills/Models.swift`
- Create: `CloudBills/CloudBillsTests/ModelsTests.swift`

- [ ] **Step 1: Create the test file**

  In Project Navigator, right-click the **CloudBillsTests** group → **New File… → Swift File** → name it `ModelsTests.swift`. Make sure the **CloudBillsTests** target is checked in the file's target membership panel on the right.

- [ ] **Step 2: Write the failing tests**

  Replace the full contents of `CloudBills/CloudBillsTests/ModelsTests.swift`:

  ```swift
  import XCTest
  @testable import CloudBills

  final class ModelsTests: XCTestCase {

      func test_decodeSuccessItem() throws {
          let json = """
          {"provider":"aws","account":"prod","totalCost":14.73,"currency":"USD","lastUpdated":"2026-04-22T00:00:00Z"}
          """.data(using: .utf8)!
          let item = try JSONDecoder().decode(BalanceItem.self, from: json)
          XCTAssertEqual(item.provider, "aws")
          XCTAssertEqual(item.account, "prod")
          XCTAssertEqual(item.totalCost, 14.73, accuracy: 0.001)
          XCTAssertEqual(item.currency, "USD")
          XCTAssertNil(item.error)
      }

      func test_decodeErrorItem() throws {
          let json = """
          {"provider":"oci","account":"prod","error":"credentials expired"}
          """.data(using: .utf8)!
          let item = try JSONDecoder().decode(BalanceItem.self, from: json)
          XCTAssertEqual(item.provider, "oci")
          XCTAssertEqual(item.error, "credentials expired")
          XCTAssertNil(item.totalCost)
          XCTAssertNil(item.currency)
      }

      func test_decodeBalanceArray() throws {
          let json = """
          [
            {"provider":"aws","account":"prod","totalCost":14.73,"currency":"USD","lastUpdated":"2026-04-22T00:00:00Z"},
            {"provider":"oci","account":"prod","error":"credentials expired"}
          ]
          """.data(using: .utf8)!
          let items = try JSONDecoder().decode([BalanceItem].self, from: json)
          XCTAssertEqual(items.count, 2)
          XCTAssertEqual(items[0].totalCost, 14.73, accuracy: 0.001)
          XCTAssertEqual(items[1].error, "credentials expired")
      }
  }
  ```

- [ ] **Step 3: Run tests — verify they fail**

  Press **⌘U** (or **Product → Test**).
  Expected: compile error — `cannot find type 'BalanceItem' in scope`.

- [ ] **Step 4: Create Models.swift**

  Right-click the **CloudBills** source group (not the Tests group) → **New File… → Swift File** → `Models.swift`. Ensure the **CloudBills** app target is checked.

  ```swift
  import Foundation

  struct BalanceItem: Codable, Identifiable {
      let provider: String
      let account: String
      let totalCost: Double?
      let currency: String?
      let lastUpdated: String?
      let error: String?

      var id: String { "\(provider)/\(account)" }
  }
  ```

  `totalCost`, `currency`, `lastUpdated`, and `error` are all optional because the API returns only one of two shapes: a success shape (has `totalCost`/`currency`/`lastUpdated`, no `error`) or an error shape (has `error`, no cost fields). Missing JSON keys decode to `nil` automatically for optional properties.

- [ ] **Step 5: Run tests — verify they pass**

  Press **⌘U**.
  Expected: all 3 tests pass — **Test Succeeded**.

- [ ] **Step 6: Commit**

  ```bash
  git add CloudBills/CloudBills/Models.swift CloudBills/CloudBillsTests/ModelsTests.swift
  git commit -m "feat: add BalanceItem Codable model"
  ```

---

## Task 3: APIClient

**Files:**
- Create: `CloudBills/CloudBills/APIClient.swift`
- Create: `CloudBills/CloudBillsTests/APIClientTests.swift`

- [ ] **Step 1: Create the test file**

  Right-click **CloudBillsTests** group → **New File… → Swift File** → `APIClientTests.swift`. Ensure **CloudBillsTests** target is checked.

- [ ] **Step 2: Write the failing tests**

  Full contents of `CloudBills/CloudBillsTests/APIClientTests.swift`:

  ```swift
  import XCTest
  @testable import CloudBills

  // Intercepts all URLSession traffic so tests never hit the network.
  final class MockURLProtocol: URLProtocol {
      static var handler: ((URLRequest) throws -> (HTTPURLResponse, Data))?

      override class func canInit(with request: URLRequest) -> Bool { true }
      override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

      override func startLoading() {
          do {
              let (response, data) = try MockURLProtocol.handler!(request)
              client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
              client?.urlProtocol(self, didLoad: data)
              client?.urlProtocolDidFinishLoading(self)
          } catch {
              client?.urlProtocol(self, didFailWithError: error)
          }
      }

      override func stopLoading() {}
  }

  final class APIClientTests: XCTestCase {
      private var client: APIClient!

      override func setUp() {
          let config = URLSessionConfiguration.ephemeral
          config.protocolClasses = [MockURLProtocol.self]
          client = APIClient(
              baseURL: URL(string: "http://localhost:3000")!,
              session: URLSession(configuration: config)
          )
      }

      func test_fetchBalance_success() async throws {
          let json = """
          [{"provider":"aws","account":"prod","totalCost":14.73,"currency":"USD","lastUpdated":"2026-04-22T00:00:00Z"}]
          """.data(using: .utf8)!
          MockURLProtocol.handler = { request in
              XCTAssertEqual(request.url?.path, "/balance")
              let response = HTTPURLResponse(
                  url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!
              return (response, json)
          }
          let items = try await client.fetchBalance()
          XCTAssertEqual(items.count, 1)
          XCTAssertEqual(items[0].provider, "aws")
          XCTAssertEqual(items[0].totalCost, 14.73, accuracy: 0.001)
      }

      func test_fetchBalance_serverError_throws() async {
          MockURLProtocol.handler = { request in
              let response = HTTPURLResponse(
                  url: request.url!, statusCode: 500, httpVersion: nil, headerFields: nil)!
              return (response, Data())
          }
          do {
              _ = try await client.fetchBalance()
              XCTFail("Expected error to be thrown")
          } catch {
              XCTAssertTrue(error is URLError)
          }
      }
  }
  ```

- [ ] **Step 3: Run tests — verify they fail**

  Press **⌘U**.
  Expected: compile error — `cannot find type 'APIClient' in scope`.

- [ ] **Step 4: Create APIClient.swift**

  Right-click **CloudBills** source group → **New File… → Swift File** → `APIClient.swift`. Ensure **CloudBills** app target is checked.

  ```swift
  import Foundation

  struct APIClient {
      let baseURL: URL
      let session: URLSession

      init(baseURL: URL, session: URLSession = .shared) {
          self.baseURL = baseURL
          self.session = session
      }

      func fetchBalance() async throws -> [BalanceItem] {
          let url = baseURL.appendingPathComponent("balance")
          let (data, response) = try await session.data(from: url)
          guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
              throw URLError(.badServerResponse)
          }
          return try JSONDecoder().decode([BalanceItem].self, from: data)
      }
  }
  ```

  The `session` parameter defaults to `.shared` so production code needs no arguments. Tests pass a session configured with `MockURLProtocol` to intercept all network calls.

- [ ] **Step 5: Run tests — verify they pass**

  Press **⌘U**.
  Expected: all 2 tests pass — **Test Succeeded**.

- [ ] **Step 6: Commit**

  ```bash
  git add CloudBills/CloudBills/APIClient.swift CloudBills/CloudBillsTests/APIClientTests.swift
  git commit -m "feat: add APIClient with injectable URLSession"
  ```

---

## Task 4: AppState

**Files:**
- Create: `CloudBills/CloudBills/AppState.swift`
- Create: `CloudBills/CloudBillsTests/AppStateTests.swift`

- [ ] **Step 1: Create the test file**

  Right-click **CloudBillsTests** group → **New File… → Swift File** → `AppStateTests.swift`. Ensure **CloudBillsTests** target is checked.

- [ ] **Step 2: Write the failing tests**

  Full contents of `CloudBills/CloudBillsTests/AppStateTests.swift`:

  ```swift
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
  ```

- [ ] **Step 3: Run tests — verify they fail**

  Press **⌘U**.
  Expected: compile error — `cannot find type 'AppState' in scope`.

- [ ] **Step 4: Create AppState.swift**

  Right-click **CloudBills** source group → **New File… → Swift File** → `AppState.swift`. Ensure **CloudBills** app target is checked.

  ```swift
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
              Task { await self?.fetch() }
          }
      }
  }
  ```

  **Notes for beginners:**
  - `@Observable` makes SwiftUI automatically re-render any view that reads a property when that property changes. It requires `import SwiftUI` (or `import Observation`).
  - `@MainActor` ensures all property reads/writes happen on the main thread, which is required for UI updates. The `@MainActor` annotation on the class applies to all its methods.
  - `Task { await fetch() }` inside `init` starts an async fetch without blocking the initializer.

- [ ] **Step 5: Run tests — verify they pass**

  Press **⌘U**.
  Expected: all 4 tests pass — **Test Succeeded**.

- [ ] **Step 6: Commit**

  ```bash
  git add CloudBills/CloudBills/AppState.swift CloudBills/CloudBillsTests/AppStateTests.swift
  git commit -m "feat: add AppState with fetch, auto-refresh timer, and menuBarTitle"
  ```

---

## Task 5: PreferencesView

**Files:**
- Create: `CloudBills/CloudBills/PreferencesView.swift`

- [ ] **Step 1: Create PreferencesView.swift**

  Right-click **CloudBills** source group → **New File… → Swift File** → `PreferencesView.swift`. Ensure **CloudBills** app target is checked.

  ```swift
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
  ```

- [ ] **Step 2: Build — verify no errors**

  Press **⌘B**.
  Expected: **Build Succeeded**.

- [ ] **Step 3: Commit**

  ```bash
  git add CloudBills/CloudBills/PreferencesView.swift
  git commit -m "feat: add PreferencesView with API URL and refresh interval"
  ```

---

## Task 6: MenuBarView

**Files:**
- Create: `CloudBills/CloudBills/MenuBarView.swift`

- [ ] **Step 1: Create MenuBarView.swift**

  Right-click **CloudBills** source group → **New File… → Swift File** → `MenuBarView.swift`. Ensure **CloudBills** app target is checked.

  ```swift
  import SwiftUI

  struct MenuBarView: View {
      @Environment(AppState.self) private var state
      @Environment(\.openSettings) private var openSettings

      // Preserve insertion order of providers as they appear in the API response.
      private var groups: [(provider: String, items: [BalanceItem])] {
          var seen = Set<String>()
          var order: [String] = []
          for item in state.balances {
              if seen.insert(item.provider).inserted { order.append(item.provider) }
          }
          return order.map { p in (provider: p, items: state.balances.filter { $0.provider == p }) }
      }

      private var naiveTotal: Double {
          state.balances.compactMap(\.totalCost).reduce(0, +)
      }

      private var updatedText: String {
          guard let date = state.lastUpdated else { return "" }
          let mins = Int(Date().timeIntervalSince(date) / 60)
          return mins < 1 ? "Updated just now" : "Updated \(mins) min ago"
      }

      var body: some View {
          VStack(alignment: .leading, spacing: 0) {
              headerSection
              Divider()
              if state.isLoading && state.balances.isEmpty {
                  loadingSection
              } else {
                  accountsSection
              }
              Divider()
              footerSection
          }
          .frame(width: 280)
      }

      private var headerSection: some View {
          Text("Cloud Costs — \(Date().formatted(.dateTime.month(.abbreviated).year()))")
              .font(.caption)
              .foregroundStyle(.secondary)
              .frame(maxWidth: .infinity, alignment: .leading)
              .padding(.horizontal, 16)
              .padding(.vertical, 8)
      }

      private var loadingSection: some View {
          HStack {
              ProgressView()
              Text("Loading…").font(.callout)
          }
          .padding(16)
      }

      private var accountsSection: some View {
          VStack(alignment: .leading, spacing: 0) {
              ForEach(groups, id: \.provider) { group in
                  Text(group.provider.uppercased())
                      .font(.caption2)
                      .foregroundStyle(.secondary)
                      .padding(.horizontal, 16)
                      .padding(.top, 8)
                      .padding(.bottom, 2)
                  ForEach(group.items) { item in
                      AccountRowView(item: item)
                  }
              }
              Divider().padding(.vertical, 4)
              HStack {
                  Text("Total").fontWeight(.semibold)
                  Spacer()
                  Text(String(format: "$%.2f", naiveTotal)).fontWeight(.semibold)
              }
              .font(.callout)
              .padding(.horizontal, 16)
              .padding(.vertical, 4)
              if let error = state.fetchError {
                  Text(error)
                      .font(.caption)
                      .foregroundStyle(.red)
                      .padding(.horizontal, 16)
                      .padding(.bottom, 4)
              }
          }
      }

      private var footerSection: some View {
          VStack(alignment: .leading, spacing: 0) {
              if state.lastUpdated != nil {
                  Text(updatedText)
                      .font(.caption2)
                      .foregroundStyle(.secondary)
                      .padding(.horizontal, 16)
                      .padding(.top, 6)
              }
              HStack {
                  Button("Refresh") { Task { await state.fetch() } }
                      .buttonStyle(.plain)
                      .foregroundStyle(.blue)
                  Spacer()
                  Button("Preferences…") { openSettings() }
                      .buttonStyle(.plain)
                  Button("Quit") { NSApplication.shared.terminate(nil) }
                      .buttonStyle(.plain)
                      .foregroundStyle(.secondary)
              }
              .padding(.horizontal, 16)
              .padding(.vertical, 8)
          }
      }
  }

  struct AccountRowView: View {
      let item: BalanceItem

      var body: some View {
          HStack {
              Text(item.account)
                  .padding(.leading, 12)
              Spacer()
              Group {
                  if item.error != nil {
                      Text("error")
                          .foregroundStyle(.red)
                  } else if let cost = item.totalCost, let currency = item.currency {
                      Text(String(format: "$%.2f %@", cost, currency))
                  }
              }
          }
          .font(.callout)
          .padding(.horizontal, 16)
          .padding(.vertical, 3)
      }
  }
  ```

- [ ] **Step 2: Build — verify no errors**

  Press **⌘B**.
  Expected: **Build Succeeded**.

- [ ] **Step 3: Commit**

  ```bash
  git add CloudBills/CloudBills/MenuBarView.swift
  git commit -m "feat: add MenuBarView with grouped provider list and footer actions"
  ```

---

## Task 7: Wire Together — CloudBillsApp

**Files:**
- Modify: `CloudBills/CloudBills/CloudBillsApp.swift`

- [ ] **Step 1: Replace CloudBillsApp.swift**

  Open `CloudBills/CloudBills/CloudBillsApp.swift` and replace the entire contents with:

  ```swift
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
  ```

  **How it works:**
  - `@State private var state = AppState()` creates the single app-wide instance. `AppState.init()` immediately kicks off the first fetch and starts the hourly timer.
  - Accessing `state.menuBarTitle` inside the `App.body` creates an observation dependency — SwiftUI re-evaluates the body (and updates the menu bar label) whenever `balances` or `fetchError` changes.
  - `.environment(state)` makes `state` available to `MenuBarView` via `@Environment(AppState.self)`.
  - The `Settings` scene wires up the standard macOS **Preferences** window opened by `openSettings()` in `MenuBarView`.

- [ ] **Step 2: Build and run**

  Press **⌘R**. The app launches with no Dock icon. Look for `☁ …` in the menu bar at the top-right of your screen (near Wi-Fi / battery icons).

  If you can't find it, check: **System Settings → Control Centre → Menu Bar Only** — some items are hidden there.

- [ ] **Step 3: Start the cloud-bills backend**

  In a separate terminal window:
  ```bash
  cd ~/learn/cloud-bills && bun run dev
  ```
  Leave it running. The backend serves on `http://localhost:3000`.

- [ ] **Step 4: Verify the app**

  Click the `☁` menu bar item. Confirm:
  - While loading: popup shows a spinner
  - After load: menu bar shows `☁ $XX.XX`; popup shows providers grouped with accounts and costs
  - **Refresh** button triggers a new fetch
  - **Preferences…** opens the settings window (try changing the URL and saving)
  - **Quit** exits the app and removes the menu bar item

- [ ] **Step 5: Run all tests one final time**

  Press **⌘U**.
  Expected: all 9 tests pass — **Test Succeeded**.

- [ ] **Step 6: Commit**

  ```bash
  git add CloudBills/CloudBills/CloudBillsApp.swift
  git commit -m "feat: wire CloudBillsApp with MenuBarExtra and Settings scene"
  ```

---

## Task 8: Smoke Test Checklist

No code changes — manual verification against the spec.

- [ ] **Menu bar states**
  - Restart app with backend stopped → shows `☁ …` then `☁ offline`
  - Start backend → click Refresh → shows `☁ $XX.XX`

- [ ] **Popup: grouped layout**
  - Providers appear as uppercase headers (AWS, GCP, etc.)
  - Accounts indented under their provider
  - Each account shows cost + currency e.g. `$14.73 USD`
  - Error accounts show `error` in red

- [ ] **Popup: total row**
  - Total sums only successful accounts (errors do not contribute)

- [ ] **Popup: updated timestamp**
  - "Updated just now" appears immediately after a fresh fetch
  - Wait a minute and re-open popup → shows "Updated 1 min ago"

- [ ] **Preferences**
  - Change API URL to something invalid → Refresh → popup shows error message
  - Restore correct URL → Refresh → costs appear again

- [ ] **Quit**
  - Click Quit → app exits, menu bar item disappears

- [ ] **Final commit**

  ```bash
  git add -A
  git commit -m "feat: complete CloudBills v1 menu bar app"
  ```
