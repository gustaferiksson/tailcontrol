import AppIntents
import SwiftUI
import WidgetKit

@main
struct TailcontrolControlBundle: WidgetBundle {
    var body: some Widget {
        TailscaleToggle()
    }
}

struct TailscaleToggle: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: TailcontrolDefaults.controlKind, provider: Provider()) { isOn in
            ControlWidgetToggle("Tailscale", isOn: isOn, action: SetConnectedIntent()) { isOn in
                Label(isOn ? "Connected" : "Not Connected", systemImage: isOn ? "network" : "network.slash")
            }
        }
        .displayName("Tailscale")
        .description("Connect to or disconnect from your tailnet.")
    }

    struct Provider: ControlValueProvider {
        var previewValue: Bool { true }

        func currentValue() async throws -> Bool {
            UserDefaults(suiteName: TailcontrolDefaults.suiteName)?.bool(forKey: TailcontrolDefaults.isConnectedKey) ?? false
        }
    }
}
