import AppKit
import Observation
import WidgetKit

@MainActor @Observable
final class Tailnet {
    static let shared = Tailnet()

    private(set) var isConnected = false
    private(set) var isChanging = false
    private(set) var problem: String?

    func watch() async {
        await refresh()
        for await _ in networkChanges() {
            // One connect or disconnect changes several keys over a second or so.
            try? await Task.sleep(for: .seconds(1))
            if !isChanging { await refresh() }
        }
    }

    func setConnected(_ on: Bool) async {
        guard !isChanging else { return }

        isChanging = true
        defer { isChanging = false }
        do {
            if on { try await connect() } else { try await TailscaleCLI.run(["down"]) }
            await refresh()
        } catch {
            await refresh()
            problem = error.localizedDescription
        }
    }

    func refresh() async {
        do {
            isConnected = try await TailscaleCLI.backendState() == "Running"
            problem = nil
        } catch {
            isConnected = false
            problem = TailscaleCLI.app != nil && !TailscaleCLI.isAppRunning ? nil : error.localizedDescription
        }
        UserDefaults(suiteName: TailcontrolDefaults.suiteName)?.set(isConnected, forKey: TailcontrolDefaults.isConnectedKey)
        ControlCenter.shared.reloadControls(ofKind: TailcontrolDefaults.controlKind)
    }

    private func connect() async throws {
        if let app = TailscaleCLI.app, !TailscaleCLI.isAppRunning {
            let configuration = NSWorkspace.OpenConfiguration()
            configuration.activates = false
            _ = try await NSWorkspace.shared.openApplication(at: app, configuration: configuration)
        }

        let state = try await readyState()
        if state == "NeedsLogin" || state == "NeedsMachineAuth" {
            if let app = TailscaleCLI.app { NSWorkspace.shared.open(app) }
            throw TailscaleFailure(errorDescription: "Sign in to Tailscale first.")
        }
        // Any flag, even --timeout, makes `up` fail unless every non-default setting is repeated.
        try await TailscaleCLI.run(["up"])
    }

    private func readyState() async throws -> String {
        for _ in 0..<20 {
            if let state = try? await TailscaleCLI.backendState(), state != "NoState" { return state }
            try await Task.sleep(for: .milliseconds(500))
        }
        return try await TailscaleCLI.backendState()
    }
}
