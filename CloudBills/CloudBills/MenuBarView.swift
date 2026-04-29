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
                Button("Quit") {
                    state.sidecar.stop()
                    NSApplication.shared.terminate(nil)
                }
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
