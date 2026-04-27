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
