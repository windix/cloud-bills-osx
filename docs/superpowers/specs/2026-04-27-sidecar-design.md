# Cloud Bills OSX — Sidecar & Config Management Design Spec

**Date:** 2026-04-27
**Extends:** `2026-04-27-cloud-bills-osx-design.md`

## Overview

Bundle the `cloud-bills` backend API as a sidecar executable inside the `.app` bundle. The app launches it on startup, auto-selects a free port, and tears it down on quit. A new Backend Mode toggle in Preferences lets the user switch between the embedded local backend and a manually-specified remote URL. Config files (provider credentials) are managed from Preferences via file picker or YAML paste, stored in Application Support.

---

## 1. Binary Packaging

The cloud-bills API is compiled to a single self-contained Mach-O binary using:

```bash
# run from /Users/windix/learn/cloud-bills
bun build --compile src/index.ts --outfile ../cloud-bills-osx/CloudBills/CloudBills/Resources/cloud-bills-server
```

The binary lives at `CloudBills/CloudBills/Resources/cloud-bills-server` and is embedded in the app bundle at `CloudBills.app/Contents/Resources/cloud-bills-server` via an Xcode "Copy Files" build phase.

A top-level `Makefile` exposes a `build-server` target. An Xcode "Run Script" build phase calls `make build-server` automatically before each build so the binary stays in sync.

**API-side change required:** `app.ts` must read a `CONFIG_DIR` env var and pass the resolved per-provider paths to each `load*Config()` call (all loaders already accept a `path` parameter). If `CONFIG_DIR` is unset, the existing default (`config/<provider>.yaml` relative to CWD) is preserved.

**Future distribution (option B):** the binary must be codesigned with a Developer ID alongside the app. No structural changes needed — it is already inside `Resources/`.

---

## 2. SidecarManager

A new `SidecarManager.swift` — `@Observable @MainActor` class, owned by `CloudBillsApp`, injected into the SwiftUI environment.

### Exposed state

| Property | Type | Meaning |
|---|---|---|
| `port` | `Int?` | `nil` while starting or after crash/stop |
| `error` | `String?` | Human-readable failure reason when `port == nil` |
| `isStarting` | `Bool` | `true` between `start()` and first successful launch |

### Lifecycle methods

- `start()` — find free port → locate binary → launch `Process` → set `port`
- `stop()` — terminates the process cleanly
- `restart()` — `stop()` then `start()`

### Port selection

Bind a socket to port 0, read back the assigned port, close the socket, pass it to the binary as `PORT=<N>`. This is the standard "find free port" trick and avoids race conditions better than scanning.

### Process launch

```
env: PORT=<N>, CONFIG_DIR=~/Library/Application Support/CloudBills/config
binary: Bundle.main.resourceURL/cloud-bills-server
```

The binary is `chmod +x`'d at launch if needed (Xcode strips execute bits on copy for non-framework resources).

### Termination handler

Fires on the main actor. Clears `port`, sets `error` based on exit code.

`SidecarManager` tracks a `didEverRun: Bool` flag that is set to `true` the first time `port` is assigned (i.e., the process responded successfully). This lets the handler distinguish startup failures from runtime crashes:

| Cause | `error` message |
|---|---|
| Binary not found in `Resources/` | `"Backend binary not found. Rebuild the app."` |
| Process exits while `didEverRun == false` | `"Backend failed to start (exit <code>)."` |
| Process exits while `didEverRun == true` | `"Backend stopped unexpectedly (exit <code>)."` |

---

## 3. Config Management

### Storage

`~/Library/Application Support/CloudBills/config/`

Contains up to four files: `aws.yaml`, `oci.yaml`, `gcp.yaml`, `azure.yaml` — same filenames the API already expects. The sidecar receives this directory path via `CONFIG_DIR`.

### ConfigManager.swift

A value-type namespace (no stored state):

| Function | What it does |
|---|---|
| `configDir() -> URL` | Returns (and creates if needed) the Application Support config dir |
| `hasConfig(for: Provider) -> Bool` | Checks if the YAML file exists |
| `loadContent(for: Provider) -> String?` | Reads file as string for display in paste sheet |
| `save(content: String, for: Provider) throws` | Writes YAML string to file |
| `importFile(from: URL, for: Provider) throws` | Copies user-selected file into config dir |
| `remove(for: Provider) throws` | Deletes the file |

```swift
enum Provider: String, CaseIterable {
    case aws, oci, gcp, azure
    var filename: String { "\(rawValue).yaml" }
    var displayName: String { rawValue.uppercased() }
}
```

After any write/remove, `PreferencesView` calls `sidecarManager.restart()` — config is read only at sidecar startup.

---

## 4. Preferences UI

### Backend Mode toggle

A `BackendMode` enum stored in `UserDefaults`:

```swift
enum BackendMode: String { case local, remote }
```

### Layout

```
┌─────────────────────────────────────────────┐
│  Backend                                    │
│  ─────────────────────────────────────────  │
│  Mode   ● Local (embedded)  ○ Remote        │
│                                             │
│  ── when Local ──────────────────────────   │
│  Status     ● Running (port 51234)          │
│             [ Restart ]                     │
│                                             │
│  ── when Remote ─────────────────────────   │
│  API Base URL  [ http://my-server:3000    ] │
│                                             │
│  General                                    │
│  ─────────────────────────────────────────  │
│  Refresh interval  [ 1 hour         ▾ ]     │
│                                             │
│  Cloud Providers  (Local mode only)         │
│  ─────────────────────────────────────────  │
│  AWS        ● Configured                    │
│             [ Choose file… ]  [ Paste… ]    │
│             [ Remove ]                      │
│                                             │
│  GCP        ○ Not configured                │
│             [ Choose file… ]  [ Paste… ]    │
│                                             │
│  Azure      ○ Not configured                │
│             [ Choose file… ]  [ Paste… ]    │
│                                             │
│  OCI        ● Configured                    │
│             [ Choose file… ]  [ Paste… ]    │
│             [ Remove ]                      │
└─────────────────────────────────────────────┘
```

### Interactions

- **Choose file…** — `NSOpenPanel` filtered to `.yaml`/`.yml`. On confirm: `ConfigManager.importFile`, then `sidecarManager.restart()`.
- **Paste…** — sheet with `TextEditor` pre-filled with current file content. Save button: `ConfigManager.save`, then `sidecarManager.restart()`.
- **Remove** — confirmation dialog, then `ConfigManager.remove` and `sidecarManager.restart()`.
- **Mode switch Local → Remote** — `sidecarManager.stop()`. Remote → Local — `sidecarManager.start()`.
- **Cloud Providers section** — hidden when mode is Remote (config is managed server-side).

---

## 5. AppState & Data Flow

### BackendMode integration

```swift
@AppStorage("backendMode") var backendMode: BackendMode = .local
@AppStorage("remoteAPIURL") var remoteAPIURL: String = "http://localhost:3000"
```

Computed base URL:

```swift
var baseURL: String {
    switch backendMode {
    case .local:  return "http://localhost:\(sidecarManager.port ?? 0)"
    case .remote: return remoteAPIURL
    }
}
```

`fetch()` short-circuits if `backendMode == .local && sidecarManager.port == nil` — sets offline state immediately with `sidecarManager.error` as the message, no network call made.

### Startup sequence

```
App launch
  → read BackendMode from UserDefaults
  → if .local: SidecarManager.start()
      → find free port
      → launch binary with PORT=N, CONFIG_DIR=…
      → port set → AppState.fetch() fires
  → if .remote: AppState.fetch() fires immediately against remoteAPIURL
```

### File map additions

| File | Responsibility |
|---|---|
| `SidecarManager.swift` | Process lifecycle, port selection, error state |
| `ConfigManager.swift` | Read/write YAML files in Application Support |
| `Makefile` | `build-server` target — compiles Bun binary |

Existing files modified:

| File | Change |
|---|---|
| `CloudBillsApp.swift` | Own `SidecarManager`; start/stop on launch/quit |
| `AppState.swift` | Remove `apiURL` @AppStorage; add `backendMode` + `sidecarManager` ref |
| `PreferencesView.swift` | Full redesign per Section 4 |

---

## 6. Error Handling

| Scenario | Menu bar | Popup |
|---|---|---|
| Local mode, sidecar not yet started | `☁ …` | Loading spinner |
| Local mode, sidecar failed/crashed | `☁ offline` | Specific error from `SidecarManager.error` |
| Remote mode, URL unreachable | `☁ offline` | "Cannot reach \<url\>" |
| Per-account API error | No change to total | Account row shows "error" in red |

---

## 7. Out of Scope (this iteration)

- Codesigning / notarization workflow (needed before distributing to others)
- Auto-updating the bundled binary when cloud-bills API updates
- Multiple remote backend profiles
- Editing YAML content inline (paste sheet is the edit surface)
