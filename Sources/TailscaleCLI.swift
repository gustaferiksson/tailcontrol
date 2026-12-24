import AppKit

struct TailscaleFailure: LocalizedError {
    let errorDescription: String?
}

enum TailscaleCLI {
    private static let appIDs = ["io.tailscale.ipn.macsys", "io.tailscale.ipn.macos"]

    static var app: URL? {
        appIDs.lazy.compactMap { NSWorkspace.shared.urlForApplication(withBundleIdentifier: $0) }.first
    }

    static var isAppRunning: Bool {
        appIDs.contains { !NSRunningApplication.runningApplications(withBundleIdentifier: $0).isEmpty }
    }

    private static var executable: URL? {
        if let app { return app.appending(path: "Contents/MacOS/Tailscale") }
        return ["/opt/homebrew/bin/tailscale", "/usr/local/bin/tailscale"]
            .first { FileManager.default.isExecutableFile(atPath: $0) }
            .map { URL(filePath: $0) }
    }

    static func backendState() async throws -> String {
        struct Status: Decodable {
            let BackendState: String
        }
        return try JSONDecoder().decode(Status.self, from: await run(["status", "--json", "--peers=false"])).BackendState
    }

    @concurrent @discardableResult
    static func run(_ arguments: [String]) async throws -> Data {
        guard let executable else { throw TailscaleFailure(errorDescription: "Tailscale isn’t installed.") }

        let process = Process()
        process.executableURL = executable
        process.arguments = arguments
        // The app's own binary doubles as the CLI; without this it may try to open its window instead.
        process.environment = ProcessInfo.processInfo.environment.merging(["TAILSCALE_BE_CLI": "1"]) { $1 }
        process.standardInput = FileHandle.nullDevice
        let output = Pipe()
        let errors = FileManager.default.temporaryDirectory.appending(path: "tailscale-\(UUID().uuidString).log")
        FileManager.default.createFile(atPath: errors.path, contents: nil)
        defer { try? FileManager.default.removeItem(at: errors) }
        process.standardOutput = output
        process.standardError = try FileHandle(forWritingTo: errors)
        try process.run()
        let timeout = Task {
            try await Task.sleep(for: .seconds(20))
            process.terminate()
        }
        defer { timeout.cancel() }

        let data = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else {
            let message = (try? String(contentsOf: errors, encoding: .utf8))?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            throw TailscaleFailure(errorDescription: message.isEmpty ? "Tailscale didn’t respond." : message)
        }
        return data
    }
}
