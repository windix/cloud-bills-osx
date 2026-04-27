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

enum BackendMode: String, CaseIterable, Equatable {
    case local
    case remote
}

enum Provider: String, CaseIterable, Identifiable {
    case aws
    case oci
    case gcp
    case azure

    var id: String { rawValue }
    var filename: String { "\(rawValue).yaml" }
    var displayName: String { rawValue.uppercased() }
}
