# Cloud Bills OSX — Design Spec

**Date:** 2026-04-27
**Platform:** macOS 14 Sonoma+
**Framework:** SwiftUI (MenuBarExtra, .window style)

## Overview

A macOS menu bar app that connects to a local `cloud-bills` backend API and displays a quick summary of current-month cloud spend across all configured accounts. Lives in the menu bar — no Dock icon.

## Backend API

- Base URL: configurable (default `http://localhost:3000`)
- Endpoint: `GET /balance`
- Response: array of `BalanceItem` — either `{ provider, account, totalCost, currency, lastUpdated }` or `{ provider, account, error }`
- Providers: OCI, AWS, Azure, GCP

## UI

### Menu Bar Item

Static text label showing the sum of all account costs:

```
☁ $35.43
```

States:
- **Loading** (first launch, no data yet): `☁ …`
- **Loaded**: `☁ $35.43` (naive sum of all successful accounts' `totalCost` values, ignoring currency differences — see note below)
- **Offline** (backend unreachable): `☁ offline`

### Popup (MenuBarExtra .window style)

Opens when the user clicks the menu bar item. Layout:

```
Cloud Costs — Apr 2026

AWS
  prod          $14.73
GCP
  main           $8.20
Azure
  staging       $12.50
OCI
  prod           error       ← red text

─────────────────────
Total           $35.43
─────────────────────
Updated 2 min ago

[ Refresh ]   [ Preferences… ]   [ Quit ]
```

- Providers shown as section headers, accounts indented beneath
- Per-account errors shown as "error" in red (mirrors API's own error field)
- Total row sums `totalCost` values across all successful accounts regardless of currency (see note below)
- Each account row shows its own currency next to the amount (e.g. `$14.73 USD`)
- "Updated X ago" shows time since last successful fetch
- Loading spinner shown in place of list while first fetch is in progress

### Preferences Window

Opens via `Settings` SwiftUI scene (standard macOS Preferences). Fields:

| Field | Type | Default |
|-------|------|---------|
| API Base URL | Text field | `http://localhost:3000` |
| Refresh interval | Picker (15 min / 30 min / 1 hour / 2 hours) | 1 hour |

Settings persisted to `UserDefaults`.

## Architecture

Five source files, no third-party dependencies:

| File | Responsibility |
|------|---------------|
| `CloudBillsApp.swift` | `@main` App struct. Declares `MenuBarExtra` and `Settings` scene. Injects `AppState` as environment object. |
| `AppState.swift` | `@Observable` class. Holds `[BalanceItem]`, fetch state, last-updated date. Owns hourly `Timer`. Reads settings from `UserDefaults`. |
| `MenuBarView.swift` | SwiftUI view rendered inside the `MenuBarExtra` popup. Reads from `AppState`. |
| `PreferencesView.swift` | SwiftUI `Settings` scene content. Reads/writes `UserDefaults` via `@AppStorage`. |
| `APIClient.swift` + `Models.swift` | `async/await` URLSession call to `GET /balance`. `Codable` structs for `BalanceItem`. |

## Data Flow

```
App launch → AppState.fetch() → APIClient.fetchBalance(url)
           → GET /balance → decode [BalanceItem]
           → AppState.balances updated → UI re-renders

Hourly Timer → AppState.fetch() (same path)
User taps Refresh → AppState.fetch()
Preferences saved → UserDefaults → AppState reads on next fetch
```

## Error Handling

| Scenario | Menu bar | Popup |
|----------|----------|-------|
| Backend unreachable | `☁ offline` | Error message + last known data (if any) |
| Per-account API error | No change to total | Account row shows "error" in red |
| No data yet (first launch) | `☁ …` | Loading spinner |

## Xcode Project Setup

- **New Project → macOS → App**
- Interface: SwiftUI · Language: Swift
- Deployment target: macOS 14.0
- `Info.plist`: `LSUIElement = YES` (suppresses Dock icon and main window)
- No Swift Package dependencies required

## Currency Note (v1 limitation)

Each account in the API response carries its own `currency` field. Different providers may return costs in different currencies (e.g. AWS in USD, OCI in USD, GCP in USD, Azure in local currency). The backend does not perform currency conversion or aggregation.

For v1, the app naively sums all `totalCost` values as if they were the same unit and labels the result with `$`. Each individual account row shows its own currency. Proper multi-currency aggregation should be handled by the backend API in a future version.

## Out of Scope (v1)

- Rotating provider text in menu bar title
- Launch at login
- Notifications / alerts on cost threshold
- Multiple backend profiles
