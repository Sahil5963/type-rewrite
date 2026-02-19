import KeyboardShortcuts
import SwiftUI

struct SettingsView: View {
    var body: some View {
        TabView {
            GeneralSettingsTab()
                .tabItem {
                    Label("General", systemImage: "gearshape.fill")
                }

            AISettingsTab()
                .tabItem {
                    Label("AI", systemImage: "cpu.fill")
                }
        }
        .frame(width: 450, height: 340)
    }
}

// MARK: - Settings Icon

struct SettingsIcon: View {
    let icon: String
    let color: Color

    var body: some View {
        Image(systemName: icon)
            .font(.system(size: 10, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: 22, height: 22)
            .background(
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .fill(color.gradient)
            )
    }
}

// MARK: - General Settings Tab

struct GeneralSettingsTab: View {
    @ObservedObject private var settings = AppSettings.shared

    private var accessibilityGranted: Bool {
        AXIsProcessTrusted()
    }

    var body: some View {
        Form {
            Section {
                HStack {
                    SettingsIcon(icon: "power", color: .green)
                    Toggle("Launch at Login", isOn: $settings.launchAtLogin)
                }

                HStack {
                    SettingsIcon(icon: "menubar.rectangle", color: .blue)
                    Toggle("Show Menu Bar Icon", isOn: $settings.showMenuBarIcon)
                }

                HStack {
                    SettingsIcon(icon: "bolt.fill", color: .orange)
                    Toggle("Auto-Fix Mode", isOn: $settings.autoFixOnTrigger)
                }
            }

            Section {
                HStack {
                    SettingsIcon(icon: "keyboard.fill", color: .purple)
                    Text("Trigger Shortcut")
                    Spacer()
                    KeyboardShortcuts.Recorder(for: .triggerTypeRewrite)
                }
            }

            Section {
                HStack {
                    SettingsIcon(icon: "lock.shield.fill", color: accessibilityGranted ? .green : .red)
                    Text("Accessibility")
                    Spacer()
                    HStack(spacing: 6) {
                        Circle()
                            .fill(accessibilityGranted ? Color.green : Color.red)
                            .frame(width: 8, height: 8)
                        Text(accessibilityGranted ? "Enabled" : "Not Enabled")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    }
                }

                HStack {
                    Button("Open System Settings") {
                        let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!
                        NSWorkspace.shared.open(url)
                    }

                    Button("Restart App") {
                        restartApp()
                    }
                }
            }
        }
        .formStyle(.grouped)
    }

    private func restartApp() {
        let url = URL(fileURLWithPath: Bundle.main.resourcePath!)
        let path = url.deletingLastPathComponent().deletingLastPathComponent().absoluteString
        let task = Process()
        task.launchPath = "/usr/bin/open"
        task.arguments = [path]
        task.launch()
        NSApp.terminate(nil)
    }
}

// MARK: - AI Settings Tab

struct AISettingsTab: View {
    @ObservedObject private var settings = AppSettings.shared
    @State private var showingAPIKey = false
    @State private var apiKeyText: String = ""
    @State private var apiKeySaved = false

    var body: some View {
        Form {
            Section {
                HStack {
                    SettingsIcon(icon: "key.fill", color: .purple)
                    Text("API Key")
                    Spacer()
                    Group {
                        if showingAPIKey {
                            TextField("", text: $apiKeyText)
                        } else {
                            SecureField("", text: $apiKeyText)
                        }
                    }
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 200)
                }

                HStack {
                    Link("Get API Key →", destination: URL(string: "https://console.anthropic.com/settings/keys")!)
                    Spacer()
                    Button {
                        showingAPIKey.toggle()
                    } label: {
                        Image(systemName: showingAPIKey ? "eye.slash" : "eye")
                    }
                    .buttonStyle(.borderless)

                    Button(apiKeySaved ? "Saved!" : "Save") {
                        settings.apiKey = apiKeyText
                        apiKeySaved = true
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                            apiKeySaved = false
                        }
                    }
                    .disabled(apiKeyText == settings.apiKey)
                }
            }

            Section {
                HStack {
                    SettingsIcon(icon: "cpu.fill", color: .blue)
                    Picker("Model", selection: $settings.selectedModel) {
                        ForEach(ClaudeModel.allCases) { model in
                            Text(model.displayName).tag(model)
                        }
                    }
                    .pickerStyle(.menu)
                }
            }

            Section {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        SettingsIcon(icon: "text.bubble.fill", color: .indigo)
                        Text("System Prompt")
                        Spacer()
                        Button("Reset") {
                            settings.resetSystemPrompt()
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(.blue)
                    }

                    TextEditor(text: $settings.systemPrompt)
                        .font(.system(size: 12))
                        .frame(height: 70)
                        .scrollContentBackground(.hidden)
                        .padding(6)
                        .background(Color(NSColor.textBackgroundColor))
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                        .overlay(
                            RoundedRectangle(cornerRadius: 6)
                                .stroke(Color.primary.opacity(0.15), lineWidth: 1)
                        )
                }
            }
        }
        .formStyle(.grouped)
        .onAppear {
            apiKeyText = settings.apiKey
        }
    }
}

#Preview {
    SettingsView()
}
