import XCTest
@testable import CloudBills

@MainActor
final class ModelsTests: XCTestCase {

    func test_decodeSuccessItem() throws {
        let json = """
        {"provider":"aws","account":"prod","totalCost":14.73,"currency":"USD","lastUpdated":"2026-04-22T00:00:00Z"}
        """.data(using: .utf8)!
        let item = try JSONDecoder().decode(BalanceItem.self, from: json)
        XCTAssertEqual(item.provider, "aws")
        XCTAssertEqual(item.account, "prod")
        let totalCost = try XCTUnwrap(item.totalCost)
        XCTAssertEqual(totalCost, 14.73, accuracy: 0.001)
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
        let totalCost = try XCTUnwrap(items[0].totalCost)
        XCTAssertEqual(totalCost, 14.73, accuracy: 0.001)
        XCTAssertEqual(items[1].error, "credentials expired")
    }
}
