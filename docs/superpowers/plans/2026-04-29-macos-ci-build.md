# macOS CI Build Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add a GitHub Actions workflow that builds an unsigned CloudBills.app after every merge to `main` and uploads it as a 30-day artifact.

**Architecture:** A single workflow file (`.github/workflows/build.yml`) runs on `macos-15`, downloads the pre-built `cloud-bills-server` binary from the `server-latest` release in `windix/cloud-bills`, archives the Xcode project with signing disabled, zips the resulting `.app`, and uploads it as a GitHub Actions artifact.

**Tech Stack:** GitHub Actions, `xcodebuild`, `gh` CLI (pre-installed on GitHub-hosted runners), `actions/checkout@v4`, `actions/upload-artifact@v4`

---

### Task 1: Create the GitHub Actions workflow

**Files:**
- Create: `.github/workflows/build.yml`

- [ ] **Step 1: Create the `.github/workflows/` directory**

```bash
mkdir -p .github/workflows
```

- [ ] **Step 2: Write the workflow file**

Create `.github/workflows/build.yml` with the following content:

```yaml
name: Build macOS App

on:
  push:
    branches: [main]

concurrency:
  group: build-main
  cancel-in-progress: true

jobs:
  build:
    name: Build CloudBills.app
    runs-on: macos-15

    steps:
      - name: Checkout
        uses: actions/checkout@v4

      - name: Download cloud-bills-server binary
        env:
          GH_TOKEN: ${{ secrets.GITHUB_TOKEN }}
        run: |
          gh release download server-latest \
            --repo windix/cloud-bills \
            --pattern 'cloud-bills-server' \
            --dir CloudBills/CloudBills/Resources/
          chmod +x CloudBills/CloudBills/Resources/cloud-bills-server

      - name: Build & archive
        run: |
          xcodebuild archive \
            -project CloudBills/CloudBills.xcodeproj \
            -scheme CloudBills \
            -configuration Release \
            -archivePath "$RUNNER_TEMP/CloudBills.xcarchive" \
            CODE_SIGN_IDENTITY="" \
            CODE_SIGNING_REQUIRED=NO \
            CODE_SIGNING_ALLOWED=NO

      - name: Package .app
        run: |
          cp -r "$RUNNER_TEMP/CloudBills.xcarchive/Products/Applications/CloudBills.app" .
          zip -r "CloudBills-${GITHUB_SHA::7}.zip" CloudBills.app

      - name: Upload artifact
        uses: actions/upload-artifact@v4
        with:
          name: CloudBills-macos
          path: CloudBills-*.zip
          retention-days: 30
```

- [ ] **Step 3: Verify the YAML is valid**

```bash
python3 -c "import yaml; yaml.safe_load(open('.github/workflows/build.yml'))" && echo "YAML valid"
```

Expected output: `YAML valid`

If Python's `yaml` module is not available, check the structure manually — indentation errors are the most common issue.

- [ ] **Step 4: Commit**

```bash
git add .github/workflows/build.yml
git commit -m "feat: add GitHub Actions workflow for macOS app build"
```

- [ ] **Step 5: Push and open PR**

```bash
git push -u origin feat/macos-ci-build
gh pr create \
  --title "feat: add macOS CI build workflow" \
  --body "$(cat <<'EOF'
## Summary

- Adds `.github/workflows/build.yml` triggered on push to `main`
- Downloads pre-built `cloud-bills-server` from `windix/cloud-bills` `server-latest` release
- Builds unsigned `CloudBills.app` via `xcodebuild archive` on `macos-15`
- Uploads zipped `.app` as a 30-day GitHub Actions artifact (`CloudBills-macos`)
- Cancels in-progress builds when a new merge lands on `main`

## Test plan

- [ ] Merge this PR to `main` and confirm the workflow triggers in the Actions tab
- [ ] Verify the `CloudBills-macos` artifact appears under the completed workflow run
- [ ] Download and unzip the artifact; confirm `CloudBills.app` launches locally
- [ ] Merge a second commit to `main` while a build is in progress; confirm the first run is cancelled

🤖 Generated with [Claude Code](https://claude.com/claude-code)
EOF
)"
```

---

## Notes

**If `windix/cloud-bills` is a private repo:** The default `GITHUB_TOKEN` only has access to the current repository. Add a fine-grained PAT with `contents: read` access to `windix/cloud-bills` as a repository secret named `CLOUD_BILLS_PAT`, then change the download step's env to:

```yaml
env:
  GH_TOKEN: ${{ secrets.CLOUD_BILLS_PAT }}
```

**Artifact access:** Artifacts are only downloadable by users with at least read access to the repository. They expire automatically after 30 days.
