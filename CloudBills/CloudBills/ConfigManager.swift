import Foundation

enum ConfigManager {
    /// Set in tests to redirect file operations away from real Application Support.
    nonisolated(unsafe) static var overrideDir: URL? = nil

    nonisolated static func configDir() throws -> URL {
        if let dir = overrideDir {
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            return dir
        }
        let appSupport = try FileManager.default.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        let dir = appSupport.appendingPathComponent("CloudBills/config")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    nonisolated static func hasConfig(for provider: Provider) -> Bool {
        guard let dir = try? configDir() else { return false }
        return FileManager.default.fileExists(
            atPath: dir.appendingPathComponent(provider.filename).path
        )
    }

    nonisolated static func loadContent(for provider: Provider) -> String? {
        guard let dir = try? configDir() else { return nil }
        return try? String(
            contentsOf: dir.appendingPathComponent(provider.filename),
            encoding: .utf8
        )
    }

    nonisolated static func save(content: String, for provider: Provider) throws {
        let dir = try configDir()
        try content.write(
            to: dir.appendingPathComponent(provider.filename),
            atomically: true,
            encoding: .utf8
        )
    }

    nonisolated static func importFile(from url: URL, for provider: Provider) throws {
        let dir = try configDir()
        let dest = dir.appendingPathComponent(provider.filename)
        if FileManager.default.fileExists(atPath: dest.path) {
            try FileManager.default.removeItem(at: dest)
        }
        try FileManager.default.copyItem(at: url, to: dest)
    }

    nonisolated static func remove(for provider: Provider) throws {
        let dir = try configDir()
        let file = dir.appendingPathComponent(provider.filename)
        guard FileManager.default.fileExists(atPath: file.path) else { return }
        try FileManager.default.removeItem(at: file)
    }
}
