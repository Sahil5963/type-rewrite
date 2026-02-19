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
                    .fill(Color.green)
                    .frame(width: 8, height: 8)

                Text("Ready")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            Text("Select text and press hotkey")
                .font(.caption2)
                .foregroundColor(.secondary)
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
