import SwiftUI
import AppKit

struct PreferencesView: View {
    @Environment(AppState.self) private var state
    @AppStorage("refreshInterval") private var refreshInterval: Double = 3600
    @State private var pasteProvider: Provider? = nil
    @State private var providerStatus: [Provider: Bool] = [:]

    var body: some View {
        Form {
            backendSection
            generalSection
            if state.backendMode == .local {
                providersSection
            }
        }
        .padding(20)
        .frame(width: 420)
        .onAppear { refreshStatus() }
        .sheet(item: $pasteProvider) { provider in
            PasteYAMLSheet(
                provider: provider,
                initial: ConfigManager.loadContent(for: provider) ?? ""
            ) { content in
                try ConfigManager.save(content: content, for: provider)
                refreshStatus()
                Task { await state.sidecar.restart() }
            }
        }
    }

    private func refreshStatus() {
        for p in Provider.allCases {
            providerStatus[p] = ConfigManager.hasConfig(for: p)
        }
    }

    // MARK: - Backend section

    private var backendSection: some View {
        Section("Backend") {
            Picker("Mode", selection: Binding(
                get: { state.backendMode },
                set: { mode in Task { await state.setBackendMode(mode) } }
            )) {
                Text("Local (embedded)").tag(BackendMode.local)
                Text("Remote").tag(BackendMode.remote)
            }
            .pickerStyle(.radioGroup)

            if state.backendMode == .local {
                localBackendStatus
            } else {
                TextField("API Base URL", text: Binding(
                    get: { state.remoteAPIURL },
                    set: { state.remoteAPIURL = $0 }
                ))
                .textFieldStyle(.roundedBorder)
            }
        }
    }

    private var localBackendStatus: some View {
        HStack {
            Circle()
                .fill(state.sidecar.port != nil ? Color.green : Color.red)
                .frame(width: 8, height: 8)
            Group {
                if state.sidecar.isStarting {
                    Text("Starting…").foregroundStyle(.secondary)
                } else if let port = state.sidecar.port {
                    Text("Running (port \(port))").foregroundStyle(.secondary)
                } else {
                    Text(state.sidecar.error ?? "Not running").foregroundStyle(.red)
                }
            }
            Spacer()
            Button("Restart") { Task { await state.sidecar.restart() } }
                .disabled(state.sidecar.isStarting)
        }
    }

    // MARK: - General section

    private var generalSection: some View {
        Section("General") {
            Picker("Refresh interval", selection: $refreshInterval) {
                Text("15 minutes").tag(900.0)
                Text("30 minutes").tag(1800.0)
                Text("1 hour").tag(3600.0)
                Text("2 hours").tag(7200.0)
            }
        }
    }

    // MARK: - Providers section

    private var providersSection: some View {
        Section("Cloud Providers") {
            ForEach(Provider.allCases) { provider in
                ProviderRow(
                    provider: provider,
                    configured: providerStatus[provider] ?? false,
                    onPaste: { pasteProvider = provider },
                    onChanged: {
                        refreshStatus()
                        Task { await state.sidecar.restart() }
                    }
                )
            }
        }
    }
}

// MARK: - ProviderRow

struct ProviderRow: View {
    let provider: Provider
    let configured: Bool
    let onPaste: () -> Void
    let onChanged: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(configured ? Color.green : Color.gray.opacity(0.4))
                .frame(width: 8, height: 8)
            Text(provider.displayName)
                .frame(width: 55, alignment: .leading)
            Text(configured ? "Configured" : "Not configured")
                .foregroundStyle(.secondary)
                .font(.caption)
            Spacer()
            Button("Choose file…") { pickFile() }
            Button("Paste…") { onPaste() }
            if configured {
                Button("Remove") { removeConfig() }
                    .foregroundStyle(.red)
            }
        }
    }

    private func pickFile() {
        let panel = NSOpenPanel()
        panel.allowedFileTypes = ["yaml", "yml"]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.message = "Select \(provider.displayName) YAML config"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try ConfigManager.importFile(from: url, for: provider)
            onChanged()
        } catch {
            // TODO: surface this as an alert in a follow-up
            print("Import failed for \(provider.displayName): \(error)")
        }
    }

    private func removeConfig() {
        do {
            try ConfigManager.remove(for: provider)
            onChanged()
        } catch {
            print("Remove failed for \(provider.displayName): \(error)")
        }
    }
}

// MARK: - PasteYAMLSheet

struct PasteYAMLSheet: View {
    let provider: Provider
    let initial: String
    let onSave: (String) throws -> Void

    @State private var content: String
    @State private var saveError: String? = nil
    @Environment(\.dismiss) private var dismiss

    init(provider: Provider, initial: String, onSave: @escaping (String) throws -> Void) {
        self.provider = provider
        self.initial = initial
        self.onSave = onSave
        _content = State(initialValue: initial)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("\(provider.displayName) — Paste YAML config")
                .font(.headline)
            TextEditor(text: $content)
                .font(.system(.body, design: .monospaced))
                .frame(minHeight: 200)
                .border(Color.gray.opacity(0.3))
            if let err = saveError {
                Text(err).foregroundStyle(.red).font(.caption)
            }
            HStack {
                Spacer()
                Button("Cancel") { dismiss() }
                Button("Save") {
                    do {
                        try onSave(content)
                        dismiss()
                    } catch {
                        saveError = error.localizedDescription
                    }
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .padding(20)
        .frame(width: 500)
    }
}
