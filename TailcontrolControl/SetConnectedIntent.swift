import AppIntents

// A foreground mode cannot run in an extension, so the system runs this in the app, launching it if needed.
struct SetConnectedIntent: SetValueIntent {
    static let title: LocalizedStringResource = "Connect Tailscale"
    static let supportedModes: IntentModes = .foreground(.dynamic)

    @Parameter(title: "Connected")
    var value: Bool

    @MainActor
    func perform() async throws -> some IntentResult {
#if CONTROL_EXTENSION
        throw CocoaError(.featureUnsupported)
#else
        await Tailnet.shared.setConnected(value)
#endif
        return .result()
    }
}
