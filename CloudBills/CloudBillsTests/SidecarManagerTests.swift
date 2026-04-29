import XCTest
@testable import CloudBills

@MainActor
final class SidecarManagerTests: XCTestCase {

    func test_initialState() {
        let sidecar = SidecarManager()
        XCTAssertNil(sidecar.port)
        XCTAssertNil(sidecar.error)
        XCTAssertFalse(sidecar.isStarting)
    }

    func test_findFreePort_returnsEphemeralPort() {
        let sidecar = SidecarManager()
        let port = sidecar.findFreePort()
        XCTAssertGreaterThan(port, 1024, "Port should be in ephemeral range")
        XCTAssertLessThan(port, 65536)
    }

    func test_startWithMissingBinary_setsErrorImmediately() async {
        let sidecar = SidecarManager()
        let missing = URL(fileURLWithPath: "/nonexistent/binary-\(UUID().uuidString)")
        await sidecar.start(binaryURL: missing)
        XCTAssertNil(sidecar.port)
        XCTAssertNotNil(sidecar.error)
        XCTAssertFalse(sidecar.isStarting)
        XCTAssertTrue(
            sidecar.error!.lowercased().contains("not found") ||
            sidecar.error!.lowercased().contains("failed"),
            "Unexpected error: \(sidecar.error!)"
        )
    }

    func test_stopWhenIdleDoesNotCrash() {
        let sidecar = SidecarManager()
        sidecar.stop()  // nothing running — should not throw or crash
        XCTAssertNil(sidecar.port)
        XCTAssertFalse(sidecar.isStarting)
    }
}
