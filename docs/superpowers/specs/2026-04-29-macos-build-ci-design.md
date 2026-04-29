# macOS App Build CI — Design Spec

**Date:** 2026-04-29  
**Status:** Approved  
**Scope:** GitHub Actions workflow to build the CloudBills macOS app after every merge to `main`, producing an unsigned internal artifact.

---

## 1. Trigger & Runner

- **Trigger:** `push` to `main` only. No PR builds, no tags, no manual dispatch.
- **Runner:** `macos-15` (GitHub-hosted, ships with Xcode 16).
- **Concurrency:** Cancel any in-progress run for `main` when a new merge arrives, preventing queued stale builds.

## 2. Job Steps

### 2.1 Checkout
Use `actions/checkout@v4` to clone the repo.

### 2.2 Download `cloud-bills-server` Binary
Download the pre-built binary from the `server-latest` release tag in `windix/cloud-bills`:

```bash
gh release download server-latest \
  --repo windix/cloud-bills \
  --pattern 'cloud-bills-server' \
  --dir CloudBills/CloudBills/Resources/

chmod +x CloudBills/CloudBills/Resources/cloud-bills-server
```

Uses `GITHUB_TOKEN` for authentication. If `windix/cloud-bills` is a private repo and the default token lacks access, a personal access token (PAT) must be stored as a repository secret (e.g., `CLOUD_BILLS_PAT`) and passed to the `gh` command via `GH_TOKEN`.

### 2.3 Build & Archive
Run `xcodebuild archive` with code signing disabled:

```bash
xcodebuild archive \
  -project CloudBills/CloudBills.xcodeproj \
  -scheme CloudBills \
  -configuration Release \
  -archivePath "$RUNNER_TEMP/CloudBills.xcarchive" \
  CODE_SIGN_IDENTITY="" \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGNING_ALLOWED=NO
```

### 2.4 Package
Extract the `.app` from the archive and zip it with the short commit SHA for traceability:

```bash
cp -r "$RUNNER_TEMP/CloudBills.xcarchive/Products/Applications/CloudBills.app" .
zip -r "CloudBills-${GITHUB_SHA::7}.zip" CloudBills.app
```

### 2.5 Upload Artifact
Upload via `actions/upload-artifact@v4`:

- **Artifact name:** `CloudBills-macos`
- **File:** `CloudBills-<7-char-sha>.zip`
- **Retention:** 30 days (GitHub default)

Artifacts are accessible from the **Actions tab → workflow run → Artifacts** section.

## 3. Artifact Output

| Property | Value |
|---|---|
| Format | `CloudBills-<sha>.zip` containing `CloudBills.app` |
| Signed | No (unsigned, internal use only) |
| Notarized | No |
| Retention | 30 days |
| Access | GitHub Actions UI, requires repo access |

---

## 4. Future Distribution Paths (Reference Only)

These sections describe what is needed to upgrade to signed distribution. No implementation is required now.

### 4A. GitHub Releases — Signed DMG

**Requirements:**
- Apple Developer Program membership
- Developer ID Application certificate + private key exported as a `.p12`
- Provisioning profile (or enable Hardened Runtime without a profile for Developer ID)

**Secrets to add:**
| Secret | Purpose |
|---|---|
| `APPLE_CERT_P12_BASE64` | Base64-encoded `.p12` certificate |
| `APPLE_CERT_PASSWORD` | Password for the `.p12` |
| `APPLE_TEAM_ID` | 10-character Apple Team ID |
| `APPLE_NOTARIZATION_APPLE_ID` | Apple ID email for notarytool |
| `APPLE_NOTARIZATION_PASSWORD` | App-specific password for notarytool |

**Additional build steps:**
1. Import the certificate into the runner keychain
2. Change `xcodebuild` export method to `developer-id` using an `ExportOptions.plist`
3. Run `xcrun notarytool submit` and `xcrun stapler staple` to notarize and staple
4. Package as a `.dmg` using [`create-dmg`](https://github.com/create-dmg/create-dmg)
5. Publish with `gh release create --tag v<version> CloudBills.dmg`

**Trigger change:** Add `on: push: tags: ['v*']` alongside or instead of the `main` push trigger.

### 4C. Mac App Store

**Requirements:**
- Apple Developer Program membership
- App Store Connect API key (Issuer ID + Key ID + `.p8` private key)
- App Store provisioning profile
- App record created in App Store Connect with correct bundle ID (update from `com.example.CloudBills`)

**Secrets to add:**
| Secret | Purpose |
|---|---|
| `APP_STORE_CONNECT_API_KEY_ID` | Key ID from App Store Connect |
| `APP_STORE_CONNECT_ISSUER_ID` | Issuer ID from App Store Connect |
| `APP_STORE_CONNECT_API_KEY_BASE64` | Base64-encoded `.p8` private key |

**Additional build steps:**
1. Change `xcodebuild` export method to `app-store`
2. Upload the `.ipa` / `.pkg` using `xcrun altool --upload-app` or the App Store Connect API
3. Optionally gate TestFlight distribution before full App Store review

**Bundle ID:** Must be updated from `com.example.CloudBills` to a real registered identifier before App Store submission.
