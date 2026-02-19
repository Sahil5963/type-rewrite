import AppKit
import SwiftUI

// MARK: - FloatingPanel

class FloatingPanel: NSPanel {

    init() {
        super.init(
            contentRect: .zero,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        level = .floating
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        isMovableByWindowBackground = false
        hidesOnDeactivate = false
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        isReleasedWhenClosed = false
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    func show(at origin: NSPoint, size: NSSize) {
        setFrame(NSRect(origin: origin, size: size), display: false)
        alphaValue = 0
        orderFrontRegardless()
        makeKey()

        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.2
            ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
            animator().alphaValue = 1.0
        }
    }

    func animateOut(then completion: @escaping () -> Void) {
        // Clear key handler immediately to allow typing elsewhere
        KeyHandler.shared.onKey = nil
        KeyHandler.shared.allowTyping = false

        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.15
            ctx.timingFunction = CAMediaTimingFunction(name: .easeIn)
            animator().alphaValue = 0
        }, completionHandler: {
            self.orderOut(nil)
            self.alphaValue = 1
            completion()
        })
    }
}

// MARK: - Selection Position

func selectionEndPoint(pid: pid_t) -> NSPoint? {
    guard AXIsProcessTrusted() else { return nil }
    let app = AXUIElementCreateApplication(pid)

    var focusedRef: CFTypeRef?
    guard AXUIElementCopyAttributeValue(app, kAXFocusedUIElementAttribute as CFString, &focusedRef) == .success,
          let focusedRef else { return nil }
    let focused = focusedRef as! AXUIElement

    var rangeRef: CFTypeRef?
    if AXUIElementCopyAttributeValue(focused, kAXSelectedTextRangeAttribute as CFString, &rangeRef) == .success,
       let rangeRef {
        var boundsRef: CFTypeRef?
        if AXUIElementCopyParameterizedAttributeValue(focused, kAXBoundsForRangeParameterizedAttribute as CFString, rangeRef, &boundsRef) == .success,
           let boundsRef {
            var rect = CGRect.zero
            if AXValueGetValue(boundsRef as! AXValue, .cgRect, &rect) {
                let screenH = NSScreen.main?.frame.height ?? 900
                return NSPoint(x: rect.maxX, y: screenH - rect.maxY)
            }
        }
    }

    var posRef: CFTypeRef?
    var sizeRef: CFTypeRef?
    if AXUIElementCopyAttributeValue(focused, kAXPositionAttribute as CFString, &posRef) == .success,
       AXUIElementCopyAttributeValue(focused, kAXSizeAttribute as CFString, &sizeRef) == .success,
       let posRef, let sizeRef {
        var pos = CGPoint.zero
        var size = CGSize.zero
        AXValueGetValue(posRef as! AXValue, .cgPoint, &pos)
        AXValueGetValue(sizeRef as! AXValue, .cgSize, &size)
        let screenH = NSScreen.main?.frame.height ?? 900
        return NSPoint(x: pos.x + size.width / 2, y: screenH - pos.y - size.height)
    }

    return nil
}

// MARK: - ActionPickerView

struct ActionPickerView: View {
    enum Phase: Equatable { case picker, custom, loading, success, error(String) }

    @State private var phase: Phase = .picker
    @State private var selected = 0
    @State private var prompt = ""
    @State private var spinAngle: Double = 0
    @FocusState private var focused: Bool

    let onFixTypos: () async throws -> Void
    let onCustomPrompt: (String) async throws -> Void
    let onDismiss: () -> Void

    private let smooth = Animation.easeInOut(duration: 0.25)

    var body: some View {
        ZStack {
            // Icon bar - blurs when custom, hides when loading/status
            iconBar
                .blur(radius: phase == .custom ? 6 : 0)
                .scaleEffect(phase == .custom ? 0.9 : 1)
                .opacity(phase == .picker ? 1 : (phase == .custom ? 0.3 : 0))

            // Loading spinner
            if phase == .loading {
                loadingSpinner
                    .transition(.opacity.combined(with: .scale(scale: 0.8)))
            }

            // Success
            if phase == .success {
                statusIcon(icon: "checkmark", color: .green)
                    .transition(.opacity.combined(with: .scale(scale: 0.8)))
            }

            // Error
            if case .error = phase {
                statusIcon(icon: "xmark", color: .red)
                    .transition(.opacity.combined(with: .scale(scale: 0.8)))
            }

            // Custom input floats on top
            if phase == .custom {
                customInput
                    .transition(.opacity.combined(with: .scale(scale: 0.85, anchor: .bottom)))
            }
        }
        .frame(width: 200, height: 100)
        .animation(.spring(response: 0.4, dampingFraction: 0.85), value: phase)
        .animation(.spring(response: 0.3, dampingFraction: 0.8), value: selected)
        .onAppear { KeyHandler.shared.onKey = handleKey }
        .onDisappear { KeyHandler.shared.onKey = nil }
    }

    // MARK: - Icon Bar

    private var iconBar: some View {
        HStack(spacing: 12) {
            iconBtn(idx: 0, icon: "textformat.abc.dottedunderline", gradient: [Color(hex: "8B5CF6"), Color(hex: "6366F1")])
            iconBtn(idx: 1, icon: "pencil", gradient: [Color(hex: "52525B"), Color(hex: "3F3F46")])
        }
    }

    private func iconBtn(idx: Int, icon: String, gradient: [Color]) -> some View {
        let active = selected == idx

        return Button {
            selected = idx
            confirm()
        } label: {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(LinearGradient(colors: gradient, startPoint: .topLeading, endPoint: .bottomTrailing))
                    .frame(width: 36, height: 36)
                    .shadow(color: active ? gradient[0].opacity(0.6) : .black.opacity(0.2), radius: active ? 8 : 4, y: active ? 4 : 2)
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .strokeBorder(Color.white.opacity(active ? 0.4 : 0.1), lineWidth: 1)
                    )

                Image(systemName: icon)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white)
            }
            .scaleEffect(active ? 1.1 : 1.0)
        }
        .buttonStyle(TapScale())
    }

    // MARK: - Loading Spinner

    private var loadingSpinner: some View {
        ZStack {
            Circle()
                .trim(from: 0, to: 0.7)
                .stroke(
                    LinearGradient(colors: [.blue, .cyan], startPoint: .leading, endPoint: .trailing),
                    style: StrokeStyle(lineWidth: 2.5, lineCap: .round)
                )
                .frame(width: 20, height: 20)
                .rotationEffect(.degrees(spinAngle))
        }
        .frame(width: 36, height: 36)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(.ultraThinMaterial)
                .shadow(color: .black.opacity(0.15), radius: 6, y: 3)
        )
        .onAppear {
            withAnimation(.linear(duration: 0.7).repeatForever(autoreverses: false)) {
                spinAngle = 360
            }
        }
    }

    // MARK: - Status Icon

    private func statusIcon(icon: String, color: Color) -> some View {
        Image(systemName: icon)
            .font(.system(size: 15, weight: .bold))
            .foregroundStyle(color)
            .frame(width: 36, height: 36)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(.ultraThinMaterial)
                    .shadow(color: color.opacity(0.3), radius: 6, y: 3)
            )
    }

    // MARK: - Custom Input

    private var customInput: some View {
        HStack(spacing: 8) {
            TextField("rewrite this...", text: $prompt)
                .textFieldStyle(.plain)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(.primary)
                .focused($focused)
                .onSubmit { submitCustom() }

            if !prompt.isEmpty {
                Button { submitCustom() } label: {
                    Image(systemName: "arrow.up.circle.fill")
                        .font(.system(size: 20))
                        .foregroundStyle(.blue)
                }
                .buttonStyle(TapScale())
                .transition(.scale.combined(with: .opacity))
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(
            Capsule()
                .fill(.ultraThinMaterial)
                .shadow(color: .black.opacity(0.15), radius: 12, y: 4)
        )
        .frame(width: 180)
        .onAppear {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                focused = true
            }
        }
    }

    // MARK: - Keys

    private func handleKey(_ code: UInt16) {
        switch phase {
        case .picker:
            switch code {
            case 123, 126: selected = 0
            case 124, 125: selected = 1
            case 36: confirm()
            case 53: onDismiss()
            default: break
            }
        case .custom:
            if code == 53 {
                KeyHandler.shared.allowTyping = false
                prompt = ""
                phase = .picker
            }
        default: break
        }
    }

    // MARK: - Actions

    private func confirm() {
        if selected == 0 {
            runTask { try await onFixTypos() }
        } else {
            KeyHandler.shared.allowTyping = true
            phase = .custom
        }
    }

    private func submitCustom() {
        let p = prompt.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !p.isEmpty else { return }
        KeyHandler.shared.allowTyping = false
        runTask { try await onCustomPrompt(p) }
    }

    private func runTask(_ work: @escaping () async throws -> Void) {
        spinAngle = 0
        phase = .loading
        Task { @MainActor in
            do {
                try await work()
                phase = .success
                try? await Task.sleep(nanoseconds: 400_000_000)
                onDismiss()
            } catch {
                phase = .error(error.localizedDescription)
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                onDismiss()
            }
        }
    }
}

// MARK: - Blur Transition

extension AnyTransition {
    static var blur: AnyTransition {
        .modifier(
            active: BlurModifier(radius: 8),
            identity: BlurModifier(radius: 0)
        )
    }
}

struct BlurModifier: ViewModifier {
    let radius: CGFloat
    func body(content: Content) -> some View {
        content.blur(radius: radius)
    }
}

// MARK: - Tap Scale

struct TapScale: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.9 : 1)
            .animation(.spring(response: 0.2, dampingFraction: 0.6), value: configuration.isPressed)
    }
}

// MARK: - Hex Color

extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let r, g, b: UInt64
        (r, g, b) = ((int >> 16) & 0xFF, (int >> 8) & 0xFF, int & 0xFF)
        self.init(red: Double(r) / 255, green: Double(g) / 255, blue: Double(b) / 255)
    }
}

// MARK: - Key Handler

final class KeyHandler {
    static let shared = KeyHandler()
    var onKey: ((UInt16) -> Void)?
    var allowTyping = false
    private var monitor: Any?

    private init() {
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, let handler = self.onKey else { return event }

            // Only capture keys if the event's window is a FloatingPanel
            guard event.window is FloatingPanel else { return event }

            if self.allowTyping {
                if event.keyCode == 53 {
                    handler(event.keyCode)
                    return nil
                }
                return event
            }

            handler(event.keyCode)
            return nil
        }
    }

    deinit {
        if let m = monitor { NSEvent.removeMonitor(m) }
    }
}
