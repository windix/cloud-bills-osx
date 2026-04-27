import XCTest
@testable import CloudBills

// Intercepts all URLSession traffic so tests never hit the network.
final class MockURLProtocol: URLProtocol {
    nonisolated(unsafe) static var handler: ((URLRequest) throws -> (HTTPURLResponse, Data))?

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        do {
            let (response, data) = try MockURLProtocol.handler!(request)
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {}
}

@MainActor
final class APIClientTests: XCTestCase {
    private var client: APIClient!

    override func setUp() {
        super.setUp()
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [MockURLProtocol.self]
        client = APIClient(
            baseURL: URL(string: "http://localhost:3000")!,
            session: URLSession(configuration: config)
        )
    }

    override func tearDown() {
        MockURLProtocol.handler = nil
        client = nil
        super.tearDown()
    }

    func test_fetchBalance_success() async throws {
        let json = """
        [{"provider":"aws","account":"prod","totalCost":14.73,"currency":"USD","lastUpdated":"2026-04-22T00:00:00Z"}]
        """.data(using: .utf8)!
        MockURLProtocol.handler = { request in
            XCTAssertEqual(request.url?.path, "/balance")
            let response = HTTPURLResponse(
                url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!
            return (response, json)
        }
        let items = try await client.fetchBalance()
        XCTAssertEqual(items.count, 1)
        XCTAssertEqual(items[0].provider, "aws")
        let cost = try XCTUnwrap(items[0].totalCost)
        XCTAssertEqual(cost, 14.73, accuracy: 0.001)
    }

    func test_fetchBalance_serverError_throws() async {
        MockURLProtocol.handler = { request in
            let response = HTTPURLResponse(
                url: request.url!, statusCode: 500, httpVersion: nil, headerFields: nil)!
            return (response, Data())
        }
        do {
            _ = try await client.fetchBalance()
            XCTFail("Expected error to be thrown")
        } catch {
            XCTAssertTrue(error is URLError)
        }
    }
}
