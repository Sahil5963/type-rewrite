import AppKit
import Carbon
import CoreGraphics

class TextSelectionService {
    enum TextSelectionError: LocalizedError {
        case copyFailed
        case pasteFailed
        case noTextSelected

        var errorDescription: String? {
            switch self {
            case .copyFailed:
                return "Failed to copy selected text. Make sure accessibility permissions are granted."
            case .pasteFailed:
                return "Failed to paste text. Make sure accessibility permissions are granted."
            case .noTextSelected:
                return "No text is currently selected."
            }
        }
    }

    // MARK: - Copy

    func copySelectedText(from sourceApp: NSRunningApplication?) async throws -> String {
        let previousBundleID = sourceApp?.bundleIdentifier ?? ""

        print("""
        [TextSelectionService] ─────────────────────────────────
        [TextSelectionService] 📋 copySelectedText BEGIN
          - sourceApp bundle:  \(previousBundleID.isEmpty ? "EMPTY ⚠️" : previousBundleID)
          - sourceApp name:    \(sourceApp?.localizedName ?? "nil")
          - AX trusted:        \(AXIsProcessTrusted())
          - Current frontmost: \(NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? "nil")
        """)

        // ── Strategy 1: Read directly via Accessibility API ──────────────────
        // This doesn't touch focus, doesn't touch the pasteboard, and doesn't
        // require the app to be frontmost. It just reads the selected text
        // attribute straight from the target app's AX element.
        if let pid = sourceApp?.processIdentifier {
            print("[TextSelectionService] 🔍 Trying AX API for PID \(pid)...")
            if let axText = selectedTextViaAX(pid: pid) {
                print("[TextSelectionService] ✅ AX SUCCESS — \(axText.count) chars: \"\(axText.prefix(60))\"")
                print("[TextSelectionService] ─────────────────────────────────")
                return axText
            } else {
                print("[TextSelectionService] ⚠️ AX returned nothing — falling back to CGEvent copy")
            }
        }

        // ── Strategy 2: CGEvent Cmd+C into the target PID ────────────────────
        // Only used as a fallback for apps that don't expose AX selected text
        // (e.g. some Electron apps). We preserve and restore the pasteboard.
        let pasteboard = NSPasteboard.general
        let previousContents = pasteboard.string(forType: .string)
        print("[TextSelectionService] 📌 Pasteboard BEFORE clear: \(previousContents.map { "\"\($0.prefix(60))\"" } ?? "empty")")
        pasteboard.clearContents()
        print("[TextSelectionService] 🧹 Pasteboard cleared")

        // Wait for hotkey modifiers (Cmd+Shift) to physically release so the
        // synthetic Cmd+C isn't seen as Cmd+Shift+C by the target app.
        print("[TextSelectionService] ⏱ Waiting 200ms for modifier keys to release...")
        try await Task.sleep(nanoseconds: 200_000_000)
        print("[TextSelectionService] ⏱ Done. Frontmost: \(NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? "nil")")

        print("[TextSelectionService] ⌨️ Posting Cmd+C via CGEvent to PID \(sourceApp?.processIdentifier ?? -1)...")
        postCmdC(to: sourceApp)

        // Poll the pasteboard for up to 500ms instead of a fixed sleep —
        // faster on quick apps, still works on slow ones.
        let deadline = Date().addingTimeInterval(0.5)
        var copiedText: String?
        while Date() < deadline {
            try await Task.sleep(nanoseconds: 50_000_000) // 50ms poll interval
            if let text = pasteboard.string(forType: .string), !text.isEmpty {
                copiedText = text
                break
            }
        }

        print("[TextSelectionService] 📋 Pasteboard AFTER copy: \(copiedText.map { "\"\($0.prefix(60))\"" } ?? "still empty ⚠️")")
        print("[TextSelectionService] 📋 Pasteboard change count: \(pasteboard.changeCount)")

        guard let text = copiedText, !text.isEmpty else {
            if let previous = previousContents {
                pasteboard.clearContents()
                pasteboard.setString(previous, forType: .string)
                print("[TextSelectionService] ↩️ Restored previous pasteboard contents")
            }
            print("[TextSelectionService] ❌ copySelectedText FAILED — throwing noTextSelected")
            print("[TextSelectionService] ─────────────────────────────────")
            throw TextSelectionError.noTextSelected
        }

        print("[TextSelectionService] ✅ copySelectedText SUCCESS — \(text.count) chars")
        print("[TextSelectionService] ─────────────────────────────────")
        return text
    }

    // MARK: - Paste

    func pasteText(_ text: String) async throws {
        print("[TextSelectionService] 📤 pasteText BEGIN — \(text.count) chars")

        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
        print("[TextSelectionService] ✅ Text written to pasteboard")

        // Small pause to let the pasteboard write settle
        try await Task.sleep(nanoseconds: 50_000_000) // 50ms

        // Post Cmd+V to the frontmost app (which should still be the source app)
        let frontmost = NSWorkspace.shared.frontmostApplication
        print("[TextSelectionService] ⌨️ Posting Cmd+V to: \(frontmost?.bundleIdentifier ?? "nil")")
        postCmdV(to: frontmost)

        print("[TextSelectionService] ✅ pasteText END")
    }

    // MARK: - Private helpers

    /// Read selected text directly from a process's AX element tree.
    /// Returns nil if the app doesn't expose it or nothing is selected.
    private func selectedTextViaAX(pid: pid_t) -> String? {
        // If AX is not trusted, none of this will work — bail early with a clear message.
        guard AXIsProcessTrusted() else {
            print("[TextSelectionService] AX: ❌ NOT TRUSTED — open System Settings → Privacy & Security → Accessibility and enable TypeRewrite, then QUIT and RELAUNCH the app")
            return nil
        }

        let appElement = AXUIElementCreateApplication(pid)

        // Check we can talk to the app at all
        var windowsRef: CFTypeRef?
        let windowsResult = AXUIElementCopyAttributeValue(appElement, kAXWindowsAttribute as CFString, &windowsRef)
        print("[TextSelectionService] AX: kAXWindowsAttribute result: \(windowsResult.rawValue) (0=success)")

        var focusedElementRef: CFTypeRef?
        let focusedResult = AXUIElementCopyAttributeValue(
            appElement,
            kAXFocusedUIElementAttribute as CFString,
            &focusedElementRef
        )
        print("[TextSelectionService] AX: kAXFocusedUIElement result: \(focusedResult.rawValue) (0=success)")

        guard focusedResult == .success, let focusedElementRef else {
            print("[TextSelectionService] AX: could not get focused element (error \(focusedResult.rawValue))")
            return nil
        }

        let focusedElement = focusedElementRef as! AXUIElement

        // Log what kind of element this is
        var roleRef: CFTypeRef?
        AXUIElementCopyAttributeValue(focusedElement, kAXRoleAttribute as CFString, &roleRef)
        print("[TextSelectionService] AX: focused element role: \(roleRef as? String ?? "unknown")")

        var selectedTextRef: CFTypeRef?
        let selectedResult = AXUIElementCopyAttributeValue(
            focusedElement,
            kAXSelectedTextAttribute as CFString,
            &selectedTextRef
        )
        print("[TextSelectionService] AX: kAXSelectedText result: \(selectedResult.rawValue) (0=success)")

        guard selectedResult == .success else {
            print("[TextSelectionService] AX: could not read kAXSelectedTextAttribute (error \(selectedResult.rawValue))")
            return nil
        }

        guard let selectedText = selectedTextRef as? String, !selectedText.isEmpty else {
            print("[TextSelectionService] AX: attribute returned empty or non-string value: \(String(describing: selectedTextRef))")
            return nil
        }

        return selectedText
    }

    /// Post a Cmd+C key down+up pair to a specific app's PID.
    private func postCmdC(to app: NSRunningApplication?) {
        let src = CGEventSource(stateID: .hidSystemState)
        let keyDown = CGEvent(keyboardEventSource: src, virtualKey: 0x08, keyDown: true)
        let keyUp   = CGEvent(keyboardEventSource: src, virtualKey: 0x08, keyDown: false)
        keyDown?.flags = .maskCommand
        keyUp?.flags   = .maskCommand
        if let pid = app?.processIdentifier {
            keyDown?.postToPid(pid)
            keyUp?.postToPid(pid)
        } else {
            keyDown?.post(tap: .cghidEventTap)
            keyUp?.post(tap: .cghidEventTap)
        }
    }

    /// Post a Cmd+V key down+up pair to a specific app's PID.
    private func postCmdV(to app: NSRunningApplication?) {
        let src = CGEventSource(stateID: .hidSystemState)
        let keyDown = CGEvent(keyboardEventSource: src, virtualKey: 0x09, keyDown: true)
        let keyUp   = CGEvent(keyboardEventSource: src, virtualKey: 0x09, keyDown: false)
        keyDown?.flags = .maskCommand
        keyUp?.flags   = .maskCommand
        if let pid = app?.processIdentifier {
            keyDown?.postToPid(pid)
            keyUp?.postToPid(pid)
        } else {
            keyDown?.post(tap: .cghidEventTap)
            keyUp?.post(tap: .cghidEventTap)
        }
    }
}
