import AppKit
import KeyboardShortcuts

class HotkeyManager {
    private var callback: ((NSRunningApplication?) -> Void)?

    func register(callback: @escaping (NSRunningApplication?) -> Void) {
        self.callback = callback

        KeyboardShortcuts.onKeyUp(for: .triggerTypeRewrite) { [weak self] in
            self?.handleHotkey()
        }

        print("[HotkeyManager] Registered shortcut using KeyboardShortcuts library")
    }

    func unregister() {
        KeyboardShortcuts.disable(.triggerTypeRewrite)
        callback = nil
    }

    private func handleHotkey() {
        // Capture the frontmost app RIGHT NOW, synchronously
        let sourceApp = NSWorkspace.shared.frontmostApplication

        print("""
        [HotkeyManager] ⌨️  Hotkey fired
          - Thread: \(Thread.isMainThread ? "main" : "background")
          - Frontmost app bundle: \(sourceApp?.bundleIdentifier ?? "nil")
          - Frontmost app name:   \(sourceApp?.localizedName ?? "nil")
        """)

        DispatchQueue.main.async { [weak self] in
            self?.callback?(sourceApp)
        }
    }

    deinit {
        unregister()
    }
}
