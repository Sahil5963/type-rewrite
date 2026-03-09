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
            
            PromptsSettingsTab()
                .tabItem {
                    Label("Prompts", systemImage: "text.bubble.fill")
                }
        }
        .frame(width: 500, height: 480)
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
            // Provider Selection
            Section {
                HStack {
                    SettingsIcon(icon: settings.selectedProvider.icon, color: settings.selectedProvider.color)
                    Picker("Provider", selection: $settings.selectedProvider) {
                        ForEach(AIProvider.allCases) { provider in
                            HStack {
                                Image(systemName: provider.icon)
                                Text(provider.displayName)
                            }
                            .tag(provider)
                        }
                    }
                    .pickerStyle(.menu)
                }
                .onChange(of: settings.selectedProvider) { _, _ in
                    // Update local API key text when provider changes
                    apiKeyText = settings.currentAPIKey
                }
            }
            
            // API Key
            Section {
                HStack {
                    SettingsIcon(icon: "key.fill", color: settings.selectedProvider.color)
                    Text("\(settings.selectedProvider.displayName) API Key")
                    Spacer()
                    Group {
                        if showingAPIKey {
                            TextField("", text: $apiKeyText)
                        } else {
                            SecureField("", text: $apiKeyText)
                        }
                    }
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 180)
                }

                HStack {
                    Link("Get API Key →", destination: settings.selectedProvider.apiKeyURL)
                        .font(.system(size: 12))
                    Spacer()
                    Button {
                        showingAPIKey.toggle()
                    } label: {
                        Image(systemName: showingAPIKey ? "eye.slash" : "eye")
                    }
                    .buttonStyle(.borderless)

                    Button(apiKeySaved ? "Saved!" : "Save") {
                        saveCurrentAPIKey()
                        apiKeySaved = true
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                            apiKeySaved = false
                        }
                    }
                    .disabled(apiKeyText == settings.currentAPIKey)
                }
            }

            // Model Selection
            Section {
                HStack {
                    SettingsIcon(icon: settings.selectedModel.icon, color: settings.selectedModel.color)
                    Picker("Model", selection: $settings.selectedModel) {
                        ForEach(settings.selectedProvider.models) { model in
                            VStack(alignment: .leading) {
                                Text(model.displayName)
                            }
                            .tag(model)
                        }
                    }
                    .pickerStyle(.menu)
                }
                
                // Model description
                HStack {
                    Spacer()
                    Text(settings.selectedModel.description)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
            }
        }
        .formStyle(.grouped)
        .onAppear {
            apiKeyText = settings.currentAPIKey
        }
    }
    
    private func saveCurrentAPIKey() {
        switch settings.selectedProvider {
        case .anthropic:
            settings.anthropicAPIKey = apiKeyText
        case .openai:
            settings.openaiAPIKey = apiKeyText
        case .minimax:
            settings.minimaxAPIKey = apiKeyText
        }
    }
}

// MARK: - Prompts Settings Tab

struct PromptsSettingsTab: View {
    @ObservedObject private var settings = AppSettings.shared
    
    var body: some View {
        Form {
            // Base Prompt (always applied)
            Section {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        SettingsIcon(icon: "doc.text.fill", color: .indigo)
                        Text("Base Prompt")
                        Spacer()
                        Button("Reset") {
                            settings.resetBasePrompt()
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(.blue)
                        .font(.system(size: 12))
                    }
                    
                    Text("Applied to ALL rewrites (output format rules)")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)

                    TextEditor(text: $settings.basePrompt)
                        .font(.system(size: 12, design: .monospaced))
                        .frame(height: 60)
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
            
            // Fix Typos Prompt
            Section {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        SettingsIcon(icon: "textformat.abc.dottedunderline", color: .purple)
                        Text("Fix Typos Instruction")
                        Spacer()
                        Button("Reset") {
                            settings.resetFixTyposPrompt()
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(.blue)
                        .font(.system(size: 12))
                    }
                    
                    Text("Used when you press the fix typos button")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)

                    TextEditor(text: $settings.fixTyposPrompt)
                        .font(.system(size: 12, design: .monospaced))
                        .frame(height: 50)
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
            
            // Preview
            Section {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        SettingsIcon(icon: "eye.fill", color: .gray)
                        Text("Preview: Full Fix Typos Prompt")
                    }
                    
                    Text(settings.fullFixTyposPrompt)
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .padding(8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color(NSColor.controlBackgroundColor))
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                }
            }
            
            // Custom Rewrite Info
            Section {
                HStack {
                    SettingsIcon(icon: "pencil", color: .orange)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Custom Rewrite")
                            .font(.system(size: 13, weight: .medium))
                        Text("Your instruction + Base Prompt")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .formStyle(.grouped)
    }
}

#Preview {
    SettingsView()
}
