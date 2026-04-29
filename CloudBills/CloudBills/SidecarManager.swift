import Foundation

@Observable
@MainActor
final class SidecarManager {
    private(set) var port: Int? = nil
    private(set) var error: String? = nil
    private(set) var isStarting: Bool = false

    private var process: Process? = nil
    private var didEverRun: Bool = false

    func start(binaryURL: URL? = nil) async {
        guard process == nil else { return }
        error = nil
        isStarting = true
        didEverRun = false

        let url: URL
        if let override = binaryURL {
            url = override
        } else if let bundled = Bundle.main.url(forResource: "cloud-bills-server", withExtension: nil) {
            url = bundled
        } else {
            error = "Backend binary not found. Rebuild the app."
            isStarting = false
            return
        }

        guard FileManager.default.fileExists(atPath: url.path) else {
            error = "Backend binary not found. Rebuild the app."
            isStarting = false
            return
        }

        // Xcode strips execute bit from copied resources — restore it
        try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: url.path)

        let freePort = findFreePort()
        let configDirPath = (try? ConfigManager.configDir().path) ?? ""

        let p = Process()
        p.executableURL = url
        p.environment = ["PORT": "\(freePort)", "CONFIG_DIR": configDirPath]
        p.terminationHandler = { [weak self] proc in
            Task { @MainActor [weak self] in
                self?.handleTermination(exitCode: proc.terminationStatus)
            }
        }

        do {
            try p.run()
        } catch {
            self.error = "Backend failed to start: \(error.localizedDescription)"
            isStarting = false
            return
        }

        process = p

        // Poll until the server responds (max 10 s)
        let deadline = Date().addingTimeInterval(10)
        while Date() < deadline {
            if process == nil { break }  // crashed during startup
            if await isServerReady(port: freePort) {
                self.port = freePort
                self.didEverRun = true
                self.isStarting = false
                return
            }
            try? await Task.sleep(nanoseconds: 200_000_000)
        }

        // Timeout or early crash
        if process != nil {
            process?.terminate()
            process = nil
        }
        if error == nil {
            error = "Backend failed to start (timeout)."
        }
        isStarting = false
    }

    func stop() {
        let p = process
        process = nil  // clear first so terminationHandler skips error reporting
        port = nil
        didEverRun = false
        p?.terminate()
    }

    func restart() async {
        stop()
        await start()
    }

    // Internal visibility so tests can call it directly
    func findFreePort() -> Int {
        var addr = sockaddr_in()
        addr.sin_family = sa_family_t(AF_INET)
        addr.sin_port = 0
        addr.sin_addr.s_addr = INADDR_ANY

        let sock = Darwin.socket(AF_INET, SOCK_STREAM, 0)
        defer { Darwin.close(sock) }

        withUnsafeMutablePointer(to: &addr) { ptr in
            ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                Darwin.bind(sock, $0, socklen_t(MemoryLayout<sockaddr_in>.size))
            }
        }

        var bound = sockaddr_in()
        var len = socklen_t(MemoryLayout<sockaddr_in>.size)
        withUnsafeMutablePointer(to: &bound) { ptr in
            ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                getsockname(sock, $0, &len)
            }
        }

        return Int(bound.sin_port.bigEndian)
    }

    private func handleTermination(exitCode: Int32) {
        // process == nil means stop() was called intentionally — don't report an error
        guard process != nil else { return }
        process = nil
        port = nil
        isStarting = false
        error = didEverRun
            ? "Backend stopped unexpectedly (exit \(exitCode))."
            : "Backend failed to start (exit \(exitCode))."
        didEverRun = false
    }

    private func isServerReady(port: Int) async -> Bool {
        guard let url = URL(string: "http://localhost:\(port)/balance") else { return false }
        var req = URLRequest(url: url)
        req.timeoutInterval = 1
        guard let (_, response) = try? await URLSession.shared.data(for: req) else { return false }
        return (response as? HTTPURLResponse)?.statusCode == 200
    }
}
