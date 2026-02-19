import Combine
import Foundation
import KeyboardShortcuts
import ServiceManagement
import SwiftUI

// MARK: - Keyboard Shortcuts

extension KeyboardShortcuts.Name {
    static let triggerTypeRewrite = Self("triggerTypeRewrite", default: .init(.j, modifiers: [.command, .shift]))
}

// MARK: - Claude Models

enum ClaudeModel: String, CaseIterable, Identifiable {
    case haiku = "claude-haiku-4-5"
    case sonnet = "claude-sonnet-4-6"
    case opus = "claude-opus-4-6"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .haiku: return "Haiku 4.5"
        case .sonnet: return "Sonnet 4.6"
        case .opus: return "Opus 4.6"
        }
    }

    var description: String {
        switch self {
        case .haiku: return "Fastest, best for quick fixes"
        case .sonnet: return "Balanced speed and quality"
        case .opus: return "Most intelligent, complex tasks"
        }
    }

    var icon: String {
        switch self {
        case .opus: return "brain.head.profile"
        case .sonnet: return "bolt.fill"
        case .haiku: return "hare.fill"
        }
    }

    var color: Color {
        switch self {
        case .opus: return .purple
        case .sonnet: return .blue
        case .haiku: return .green
        }
    }
}

// MARK: - App Settings

class AppSettings: ObservableObject {
    static let shared = AppSettings()

    private let apiKeyKey = "anthropic_api_key"
    private let systemPromptKey = "system_prompt"
    private let modelKey = "selected_model"
    private let launchAtLoginKey = "launch_at_login"
    private let showMenuBarIconKey = "show_menu_bar_icon"
    private let autoFixOnTriggerKey = "auto_fix_on_trigger"

    private let defaultSystemPrompt = """
    Fix English spelling and grammar in this message. Return ONLY the corrected text. No explanations, no alternatives, no extra text. Just the fixed message.
    """

    @Published var apiKey: String {
        didSet {
            UserDefaults.standard.set(apiKey, forKey: apiKeyKey)
        }
    }

    @Published var systemPrompt: String {
        didSet {
            UserDefaults.standard.set(systemPrompt, forKey: systemPromptKey)
        }
    }

    @Published var selectedModel: ClaudeModel {
        didSet {
            UserDefaults.standard.set(selectedModel.rawValue, forKey: modelKey)
        }
    }

    @Published var launchAtLogin: Bool {
        didSet {
            UserDefaults.standard.set(launchAtLogin, forKey: launchAtLoginKey)
            updateLaunchAtLogin()
        }
    }

    @Published var showMenuBarIcon: Bool {
        didSet {
            UserDefaults.standard.set(showMenuBarIcon, forKey: showMenuBarIconKey)
            NotificationCenter.default.post(name: .menuBarIconVisibilityChanged, object: nil)
        }
    }

    @Published var autoFixOnTrigger: Bool {
        didSet {
            UserDefaults.standard.set(autoFixOnTrigger, forKey: autoFixOnTriggerKey)
        }
    }

    var isConfigured: Bool {
        !apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private init() {
        self.apiKey = UserDefaults.standard.string(forKey: apiKeyKey) ?? ""
        self.systemPrompt = UserDefaults.standard.string(forKey: systemPromptKey) ?? defaultSystemPrompt
        self.launchAtLogin = UserDefaults.standard.bool(forKey: launchAtLoginKey)
        self.showMenuBarIcon = UserDefaults.standard.object(forKey: showMenuBarIconKey) as? Bool ?? true
        self.autoFixOnTrigger = UserDefaults.standard.bool(forKey: autoFixOnTriggerKey)

        if let savedModel = UserDefaults.standard.string(forKey: modelKey),
           let model = ClaudeModel(rawValue: savedModel) {
            self.selectedModel = model
        } else {
            self.selectedModel = .haiku
        }
    }

    func resetSystemPrompt() {
        systemPrompt = defaultSystemPrompt
    }

    func resetShortcut() {
        KeyboardShortcuts.reset(.triggerTypeRewrite)
    }

    private func updateLaunchAtLogin() {
        do {
            if launchAtLogin {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            print("Failed to update login item: \(error)")
        }
    }
}

// MARK: - Notification Names

extension Notification.Name {
    static let menuBarIconVisibilityChanged = Notification.Name("menuBarIconVisibilityChanged")
}
