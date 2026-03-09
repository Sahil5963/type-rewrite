import SwiftUI
import Carbon
import Combine

class AppDelegate: NSObject, NSApplicationDelegate, ObservableObject {

    // MARK: - Ivars

    private var statusItem:     NSStatusItem?
    private var popover:        NSPopover?
    private var hotkeyManager:  HotkeyManager?
    private var floatingPanel:  FloatingPanel?
    private var settingsWindow: NSWindow?

    private let textService = TextSelectionService()
    private let settings    = AppSettings.shared

    // MARK: - Lifecycle

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Check if running from proper location
        checkInstallLocation()

        if !AXIsProcessTrusted() {
            print("[AppDelegate] ⚠️ Requesting Accessibility permission…")
            let opts = [kAXTrustedCheckOptionPrompt.takeRetainedValue() as String: true]
            AXIsProcessTrustedWithOptions(opts as CFDictionary)
        } else {
            print("[AppDelegate] ✅ Accessibility granted")
        }
        setupMenuBar()
        setupFloatingPanel()
        setupHotkey()
    }

    private func checkInstallLocation() {
        let appPath = Bundle.main.bundlePath
        let isInApplications = appPath.hasPrefix("/Applications") ||
                               appPath.contains("/Applications/")
        let isInUserApplications = appPath.contains("/Users/") &&
                                   appPath.contains("/Applications/")

        // Warn if running from DMG, Downloads, or other temp location
        if !isInApplications && !isInUserApplications {
            if appPath.contains("/Volumes/") ||
               appPath.contains("/Downloads/") ||
               appPath.contains("/private/var/") {
                DispatchQueue.main.async {
                    let alert = NSAlert()
                    alert.messageText = "Install TypeRewrite"
                    alert.informativeText = "For accessibility permissions to work correctly, please drag TypeRewrite to your Applications folder and run it from there."
                    alert.alertStyle = .warning
                    alert.addButton(withTitle: "Open Applications Folder")
                    alert.addButton(withTitle: "Continue Anyway")

                    if alert.runModal() == .alertFirstButtonReturn {
                        NSWorkspace.shared.open(URL(fileURLWithPath: "/Applications"))
                        NSApp.terminate(nil)
                    }
                }
            }
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        hotkeyManager?.unregister()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication,
                                       hasVisibleWindows flag: Bool) -> Bool { false }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false  // Keep running when settings window is closed
    }

    // MARK: - Menu bar

    private func setupMenuBar() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let btn = statusItem?.button {
            btn.image  = NSImage(systemSymbolName: "text.badge.checkmark",
                                 accessibilityDescription: "TypeRewrite")
            btn.action = #selector(togglePopover)
            btn.target = self
        }
        popover = NSPopover()
        popover?.contentSize = NSSize(width: 280, height: 200)
        popover?.behavior    = .transient
        popover?.contentViewController = NSHostingController(
            rootView: MenuBarView(appDelegate: self)
        )
    }

    @objc private func togglePopover() {
        guard let btn = statusItem?.button, let pop = popover else { return }
        if pop.isShown { pop.performClose(nil) }
        else { pop.show(relativeTo: btn.bounds, of: btn, preferredEdge: .minY) }
    }

    // MARK: - Floating panel

    private func setupFloatingPanel() {
        floatingPanel = FloatingPanel()
    }

    // MARK: - Hotkey

    private func setupHotkey() {
        hotkeyManager = HotkeyManager()
        hotkeyManager?.register { [weak self] sourceApp in
            self?.showPicker(sourceApp: sourceApp)
        }
    }

    // MARK: - Picker presentation

    func showPicker(sourceApp: NSRunningApplication?) {
        print("[AppDelegate] 🚀 showPicker — \(sourceApp?.localizedName ?? "nil")")
        guard let panel = floatingPanel else { return }

        let pickerSize = NSSize(width: 240, height: 140)

        let view = ActionPickerView(
            onFixTypos: { [weak self] in
                guard let self else { return }
                try await self.runCorrection(sourceApp: sourceApp, prompt: nil)
            },
            onCustomPrompt: { [weak self] prompt in
                guard let self else { return }
                try await self.runCorrection(sourceApp: sourceApp, prompt: prompt)
            },
            onDismiss: { [weak self] in
                self?.floatingPanel?.animateOut { }
            }
        )

        panel.contentView = NSHostingView(rootView: view)
        panel.setContentSize(pickerSize)

        // Try to get the caret/selection end position; fall back to mouse
        let origin: NSPoint
        if let pid = sourceApp?.processIdentifier,
           let caretPt = selectionEndPoint(pid: pid) {
            // Place panel just below-right of selection end, clamped to screen
            origin = clampedOrigin(
                preferred: NSPoint(x: caretPt.x + 4,
                                   y: caretPt.y - pickerSize.height - 8),
                size: pickerSize
            )
        } else {
            let mouse = NSEvent.mouseLocation
            origin = clampedOrigin(
                preferred: NSPoint(x: mouse.x + 12,
                                   y: mouse.y - pickerSize.height - 8),
                size: pickerSize
            )
        }

        panel.show(at: origin, size: pickerSize)
    }

    /// Clamp a proposed origin so the panel stays fully on screen.
    private func clampedOrigin(preferred: NSPoint, size: NSSize) -> NSPoint {
        let screen = NSScreen.screens.first(where: {
            $0.frame.contains(preferred)
        }) ?? NSScreen.main ?? NSScreen.screens[0]
        let sf = screen.visibleFrame
        var x = preferred.x
        var y = preferred.y
        if x + size.width  > sf.maxX { x = sf.maxX - size.width  - 8 }
        if x < sf.minX               { x = sf.minX + 8 }
        if y + size.height > sf.maxY { y = sf.maxY - size.height - 8 }
        if y < sf.minY               { y = sf.minY + 8 }
        return NSPoint(x: x, y: y)
    }

    // MARK: - Core correction

    private func runCorrection(sourceApp: NSRunningApplication?,
                               prompt: String?) async throws {
        let text = try await textService.copySelectedText(from: sourceApp)
        guard !text.isEmpty else { throw TypeRewriteError.noTextSelected }
        
        // Build full prompt: either fix typos or custom instruction, both include base prompt
        let systemPrompt: String
        if let customPrompt = prompt {
            // Custom rewrite: user instruction + base prompt
            systemPrompt = settings.fullCustomPrompt(customPrompt)
        } else {
            // Fix typos: fix instruction + base prompt
            systemPrompt = settings.fullFixTyposPrompt
        }
        
        let service = settings.getService()
        let corrected = try await service.rewrite(text, model: settings.selectedModel, systemPrompt: systemPrompt)
        
        try await textService.pasteText(corrected)
    }

    // MARK: - Settings

    func openSettings() {
        popover?.performClose(nil)
        if settingsWindow == nil {
            settingsWindow = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 500, height: 480),
                styleMask: [.titled, .closable],
                backing: .buffered,
                defer: false
            )
            settingsWindow?.title = "TypeRewrite"
            settingsWindow?.contentView = NSHostingView(rootView: SettingsView())
            settingsWindow?.center()
            settingsWindow?.isReleasedWhenClosed = false
        }
        settingsWindow?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func quitApp() { NSApp.terminate(nil) }

    // MARK: - Errors

    enum TypeRewriteError: LocalizedError {
        case noTextSelected
        var errorDescription: String? { "No text selected" }
    }
}
