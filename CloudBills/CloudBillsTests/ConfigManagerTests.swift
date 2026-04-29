import XCTest
@testable import CloudBills

final class ConfigManagerTests: XCTestCase {
    private var testDir: URL!

    override func setUpWithError() throws {
        testDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("CloudBillsTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: testDir, withIntermediateDirectories: true)
        ConfigManager.overrideDir = testDir
    }

    override func tearDownWithError() throws {
        ConfigManager.overrideDir = nil
        try? FileManager.default.removeItem(at: testDir)
    }

    func test_hasConfig_returnsFalseWhenMissing() {
        XCTAssertFalse(ConfigManager.hasConfig(for: .aws))
    }

    func test_saveAndLoad_roundTrip() throws {
        let content = "default: prod\nprod:\n  access_key_id: TESTKEY"
        try ConfigManager.save(content: content, for: .aws)
        XCTAssertEqual(ConfigManager.loadContent(for: .aws), content)
    }

    func test_hasConfig_returnsTrueAfterSave() throws {
        try ConfigManager.save(content: "default: main", for: .gcp)
        XCTAssertTrue(ConfigManager.hasConfig(for: .gcp))
    }

    func test_remove_deletesFile() throws {
        try ConfigManager.save(content: "default: main", for: .oci)
        try ConfigManager.remove(for: .oci)
        XCTAssertFalse(ConfigManager.hasConfig(for: .oci))
    }

    func test_remove_nonexistentDoesNotThrow() {
        XCTAssertNoThrow(try ConfigManager.remove(for: .azure))
    }

    func test_importFile_copiesContent() throws {
        let source = testDir.appendingPathComponent("source.yaml")
        let content = "default: dev\ndev:\n  access_key_id: IMPORTEDKEY"
        try content.write(to: source, atomically: true, encoding: .utf8)
        try ConfigManager.importFile(from: source, for: .aws)
        XCTAssertEqual(ConfigManager.loadContent(for: .aws), content)
    }

    func test_importFile_overwritesExisting() throws {
        try ConfigManager.save(content: "default: old", for: .aws)
        let source = testDir.appendingPathComponent("new.yaml")
        try "default: new".write(to: source, atomically: true, encoding: .utf8)
        try ConfigManager.importFile(from: source, for: .aws)
        XCTAssertEqual(ConfigManager.loadContent(for: .aws), "default: new")
    }
}
