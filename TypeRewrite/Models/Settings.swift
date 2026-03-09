import Combine
import Foundation
import KeyboardShortcuts
import ServiceManagement
import SwiftUI

// MARK: - Keyboard Shortcuts

extension KeyboardShortcuts.Name {
    static let triggerTypeRewrite = Self("triggerTypeRewrite", default: .init(.j, modifiers: [.command, .shift]))
}

// MARK: - App Settings

class AppSettings: ObservableObject {
    static let shared = AppSettings()

    // Keys
    private let anthropicAPIKeyKey = "anthropic_api_key"
    private let openaiAPIKeyKey = "openai_api_key"
    private let minimaxAPIKeyKey = "minimax_api_key"
    private let systemPromptKey = "system_prompt"
    private let providerKey = "selected_provider"
    private let modelKey = "selected_model"
    private let launchAtLoginKey = "launch_at_login"
    private let showMenuBarIconKey = "show_menu_bar_icon"
    private let autoFixOnTriggerKey = "auto_fix_on_trigger"

    private let defaultSystemPrompt = """
    Fix English spelling and grammar in this message. Return ONLY the corrected text. No explanations, no alternatives, no extra text. Just the fixed message.
    """

    // MARK: - API Keys (per provider)
    
    @Published var anthropicAPIKey: String {
        didSet { UserDefaults.standard.set(anthropicAPIKey, forKey: anthropicAPIKeyKey) }
    }
    
    @Published var openaiAPIKey: String {
        didSet { UserDefaults.standard.set(openaiAPIKey, forKey: openaiAPIKeyKey) }
    }
    
    @Published var minimaxAPIKey: String {
        didSet { UserDefaults.standard.set(minimaxAPIKey, forKey: minimaxAPIKeyKey) }
    }

    // MARK: - Provider & Model Selection
    
    @Published var selectedProvider: AIProvider {
        didSet {
            UserDefaults.standard.set(selectedProvider.rawValue, forKey: providerKey)
            // Reset to default model for this provider if current model doesn't belong
            if selectedModel.provider != selectedProvider {
                selectedModel = selectedProvider.defaultModel
            }
        }
    }
    
    @Published var selectedModel: AIModel {
        didSet {
            UserDefaults.standard.set(selectedModel.rawValue, forKey: modelKey)
        }
    }

    // MARK: - System Prompt
    
    @Published var systemPrompt: String {
        didSet { UserDefaults.standard.set(systemPrompt, forKey: systemPromptKey) }
    }

    // MARK: - General Settings
    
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
        didSet { UserDefaults.standard.set(autoFixOnTrigger, forKey: autoFixOnTriggerKey) }
    }

    // MARK: - Computed Properties
    
    var isConfigured: Bool {
        !currentAPIKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
    
    var currentAPIKey: String {
        switch selectedProvider {
        case .anthropic: return anthropicAPIKey
        case .openai: return openaiAPIKey
        case .minimax: return minimaxAPIKey
        }
    }
    
    // Legacy compatibility
    var apiKey: String {
        get { anthropicAPIKey }
        set { anthropicAPIKey = newValue }
    }

    // MARK: - Initialization
    
    private init() {
        // Load API keys
        self.anthropicAPIKey = UserDefaults.standard.string(forKey: anthropicAPIKeyKey) ?? ""
        self.openaiAPIKey = UserDefaults.standard.string(forKey: openaiAPIKeyKey) ?? ""
        self.minimaxAPIKey = UserDefaults.standard.string(forKey: minimaxAPIKeyKey) ?? ""
        
        // Load system prompt
        self.systemPrompt = UserDefaults.standard.string(forKey: systemPromptKey) ?? defaultSystemPrompt
        
        // Load general settings
        self.launchAtLogin = UserDefaults.standard.bool(forKey: launchAtLoginKey)
        self.showMenuBarIcon = UserDefaults.standard.object(forKey: showMenuBarIconKey) as? Bool ?? true
        self.autoFixOnTrigger = UserDefaults.standard.bool(forKey: autoFixOnTriggerKey)

        // Load provider
        if let savedProvider = UserDefaults.standard.string(forKey: providerKey),
           let provider = AIProvider(rawValue: savedProvider) {
            self.selectedProvider = provider
        } else {
            self.selectedProvider = .anthropic
        }
        
        // Load model
        if let savedModel = UserDefaults.standard.string(forKey: modelKey),
           let model = AIModel(rawValue: savedModel) {
            self.selectedModel = model
        } else {
            self.selectedModel = selectedProvider.defaultModel
        }
    }

    // MARK: - Methods
    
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
    
    // MARK: - Service Factory
    
    func getService() -> AIProviderService {
        switch selectedProvider {
        case .anthropic: return AnthropicService()
        case .openai: return OpenAIService()
        case .minimax: return MinimaxService()
        }
    }
}

// MARK: - Notification Names

extension Notification.Name {
    static let menuBarIconVisibilityChanged = Notification.Name("menuBarIconVisibilityChanged")
}
