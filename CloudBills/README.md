# CloudBills

macOS menu bar app that shows cloud billing costs from the [cloud-bills](https://github.com/windix/cloud-bills) backend API.

![Screenshot](screenshot.png)

## Requirements

- macOS 14.0+
- [cloud-bills](https://github.com/windix/cloud-bills) backend running on `http://localhost:3000` (or a custom URL)
- Xcode 16+ (for building from source)

## Usage

1. Start the backend:
   ```bash
   cd ~/learn/cloud-bills && bun run dev
   ```

2. Open `CloudBills.xcodeproj` in Xcode and press **⌘R** to build and run.

3. Look for `☁ …` in the menu bar near the clock. Once data loads, it shows `☁ $XX.XX`.

4. Click the menu bar icon to open the popup with costs grouped by provider.

### Popup actions

- **Refresh** — manually trigger a new fetch
- **Preferences…** — open the settings window
- **Quit** — exit the app

### Preferences

- **API Base URL** — change the backend URL (default: `http://localhost:3000`)
- **Refresh interval** — how often to auto-refresh (15 min / 30 min / 1 hour / 2 hours)

## Development

### Project structure

```
CloudBills/
├── CloudBills/
│   ├── CloudBillsApp.swift    # @main: MenuBarExtra + Settings scene
│   ├── AppState.swift         # @Observable data, fetch, timer
│   ├── APIClient.swift        # async/await URLSession client
│   ├── MenuBarView.swift      # Popup UI with grouped provider list
│   ├── Models.swift           # BalanceItem Codable model
│   └── PreferencesView.swift  # Settings window
└── CloudBillsTests/
    ├── APIClientTests.swift   # MockURLProtocol-based network tests
    ├── AppStateTests.swift    # Menu bar title logic tests
    └── ModelsTests.swift      # JSON decode tests
```

### Running tests

```bash
xcodebuild test -scheme CloudBills -destination 'platform=macOS,name=My Mac'
```

### Architecture

- `AppState` (`@Observable @MainActor`) owns all data and fetch logic
- `APIClient` uses `async/await URLSession`, with injectable session for testing
- `MenuBarExtra` (`.window` style) renders the popup
- Costs are summed naively across all accounts regardless of currency (v1 limitation — currency conversion belongs on the backend)

## Notes

- The app has no Dock icon (`LSUIElement = YES`)
- Xcode 16 uses `PBXFileSystemSynchronizedRootGroup` — Swift files placed in the source directories are auto-included. No need to modify the `.xcodeproj` when adding new files.
