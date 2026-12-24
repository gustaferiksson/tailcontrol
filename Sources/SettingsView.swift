import ServiceManagement
import SwiftUI

struct SettingsView: View {
    let tailnet: Tailnet
    @Environment(AppUpdater.self) private var updater
    @State private var loginStatus = SMAppService.mainApp.status
    @State private var loginError: String?

    var body: some View {
        Form {
            Section {
                Toggle(isOn: Binding(
                    get: { tailnet.isConnected },
                    set: { on in Task { await tailnet.setConnected(on) } }
                )) {
                    Text("Tailscale")
                    Text(tailnet.isChanging ? "Changing…" : tailnet.isConnected ? "Connected" : "Not connected")
                }
                .disabled(tailnet.isChanging)
                if let problem = tailnet.problem {
                    Text(problem)
                        .font(.callout)
                        .foregroundStyle(.red)
                }
            } footer: {
                Text("Tailcontrol has no menu bar icon. Open it again to show this window.")
            }

            Section("Control Center") {
                LabeledContent {
                    Image(systemName: "switch.2")
                        .font(.title2)
                        .foregroundStyle(.secondary)
                } label: {
                    Text("Add the Tailscale control")
                    Text("Open Control Center, choose Edit Controls, then add Tailscale.")
                }
                LabeledContent {
                    Button("Open Menu Bar Settings…") {
                        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.ControlCenter-Settings.extension")!)
                    }
                } label: {
                    Text("Hide Tailscale’s own icon")
                    Text("Turn off Tailscale in the list. It keeps running.")
                }
            }

            Section {
                Toggle(isOn: Binding(
                    get: { loginStatus == .enabled || loginStatus == .requiresApproval },
                    set: setLaunchAtLogin
                )) {
                    Text("Launch at login")
                    Text("The control shows the right state only while Tailcontrol is running.")
                }
                if loginStatus == .requiresApproval {
                    LabeledContent {
                        Button("Open Login Items…") { SMAppService.openSystemSettingsLoginItems() }
                    } label: {
                        Text("Approval needed")
                        Text("Allow Tailcontrol in System Settings to finish turning this on.")
                    }
                }
                if let loginError {
                    Text(loginError)
                        .font(.callout)
                        .foregroundStyle(.red)
                }
            }

            Section("Updates") {
                LabeledContent("Version", value: AppUpdater.currentVersion)
                HStack(spacing: 8) {
                    updateStatus
                    Spacer()
                    if updater.isBusy {
                        ProgressView()
                            .controlSize(.small)
                            .accessibilityLabel(updater.status == .checking ? "Checking" : "Downloading")
                    }
                    if let staged = updater.staged {
                        Button("Install Tailcontrol \(staged.version) and Relaunch", action: updater.installAndRelaunch)
                    } else {
                        Button("Check for Updates") { updater.check(.manual) }
                            .disabled(updater.isBusy)
                    }
                }
            }
        }
        .formStyle(.grouped)
        .scrollDisabled(true)
        .fixedSize(horizontal: false, vertical: true)
        .frame(width: 480)
        .onAppear {
            #if DEBUG
            guard SettingsSnapshot.output == nil else { return }
            #endif
            // Without a Dock icon, macOS leaves the menu bar blank after a Space switch while Settings is key.
            NSApp.setActivationPolicy(.regular)
            NSApp.activate()
        }
        .onDisappear {
            #if DEBUG
            guard SettingsSnapshot.output == nil else { return }
            #endif
            NSApp.setActivationPolicy(.accessory)
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            loginStatus = SMAppService.mainApp.status
        }
    }

    @ViewBuilder private var updateStatus: some View {
        if updater.status == .checking {
            Text("Checking for updates…").font(.callout).foregroundStyle(.secondary)
        } else if updater.status == .downloading {
            Text("Downloading the update…").font(.callout).foregroundStyle(.secondary)
        } else if case .upToDate(let version) = updater.status {
            Text("Tailcontrol \(version) is the latest version.").font(.callout).foregroundStyle(.secondary)
        } else if case .ready(let version) = updater.status {
            Text("Tailcontrol \(version) is ready to install.").font(.callout)
        } else if case .blocked(let message) = updater.status {
            Text(message).font(.callout).foregroundStyle(.orange)
        } else if case .failed(let message) = updater.status {
            Text(message).font(.callout).foregroundStyle(.red)
        }
    }

    private func setLaunchAtLogin(_ isOn: Bool) {
        do {
            if isOn { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            loginError = nil
        } catch {
            loginError = "Couldn't change Launch at login: \(error.localizedDescription)"
        }
        loginStatus = SMAppService.mainApp.status
    }
}
