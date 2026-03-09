import SwiftUI

struct MenuBarView: View {
    @ObservedObject var appDelegate: AppDelegate
    @ObservedObject private var settings = AppSettings.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            headerSection

            Divider()

            statusSection

            Divider()

            actionsSection
        }
        .padding()
    }

    private var headerSection: some View {
        HStack {
            Image(systemName: "text.badge.checkmark")
                .font(.title2)
                .foregroundColor(.accentColor)

            VStack(alignment: .leading) {
                Text("TypeRewrite")
                    .font(.headline)
                Text("Cmd+Shift+J to fix typos")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
    }

    private var statusSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Circle()
                    .fill(settings.isConfigured ? Color.green : Color.orange)
                    .frame(width: 8, height: 8)

                Text(settings.isConfigured ? "Ready" : "No API Key")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            // Show current provider and model
            HStack(spacing: 6) {
                Image(systemName: settings.selectedProvider.icon)
                    .font(.system(size: 10))
                    .foregroundColor(settings.selectedProvider.color)
                
                Text(settings.selectedProvider.displayName)
                    .font(.caption2)
                    .foregroundColor(.secondary)
                
                Text("•")
                    .font(.caption2)
                    .foregroundColor(.secondary.opacity(0.5))
                
                Text(settings.selectedModel.displayName)
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
        }
    }

    private var actionsSection: some View {
        VStack(spacing: 8) {
            Button(action: { appDelegate.openSettings() }) {
                HStack {
                    Image(systemName: "gear")
                    Text("Settings...")
                    Spacer()
                }
            }
            .buttonStyle(.borderless)

            Divider()

            Button(action: { appDelegate.quitApp() }) {
                HStack {
                    Image(systemName: "power")
                    Text("Quit TypeRewrite")
                    Spacer()
                }
            }
            .buttonStyle(.borderless)
        }
    }
}
