import Foundation
import SwiftUI

// MARK: - AI Provider Protocol

protocol AIProviderService {
    func rewrite(_ text: String, model: AIModel, systemPrompt: String) async throws -> String
}

// MARK: - Provider Enum

enum AIProvider: String, CaseIterable, Identifiable {
    case anthropic = "anthropic"
    case openai = "openai"
    case minimax = "minimax"
    
    var id: String { rawValue }
    
    var displayName: String {
        switch self {
        case .anthropic: return "Anthropic"
        case .openai: return "OpenAI"
        case .minimax: return "Minimax"
        }
    }
    
    var icon: String {
        switch self {
        case .anthropic: return "brain.head.profile"
        case .openai: return "sparkles"
        case .minimax: return "bolt.circle.fill"
        }
    }
    
    var color: Color {
        switch self {
        case .anthropic: return .orange
        case .openai: return .green
        case .minimax: return .blue
        }
    }
    
    var apiKeyURL: URL {
        switch self {
        case .anthropic: return URL(string: "https://console.anthropic.com/settings/keys")!
        case .openai: return URL(string: "https://platform.openai.com/api-keys")!
        case .minimax: return URL(string: "https://platform.minimax.chat/")!
        }
    }
    
    var models: [AIModel] {
        switch self {
        case .anthropic:
            return [.claudeHaiku4, .claudeSonnet4, .claudeOpus4]
        case .openai:
            return [.gpt5Nano, .gpt5Mini, .gpt5, .gpt54, .gpt54Pro, .gpt41]
        case .minimax:
            return [.minimaxM25Highspeed, .minimaxM25, .minimaxM21Highspeed, .minimaxM21]
        }
    }
    
    var defaultModel: AIModel {
        switch self {
        case .anthropic: return .claudeHaiku4
        case .openai: return .gpt5Nano
        case .minimax: return .minimaxM25Highspeed
        }
    }
}

// MARK: - Model Enum

enum AIModel: String, CaseIterable, Identifiable {
    // Anthropic
    case claudeHaiku4 = "claude-4-haiku"
    case claudeSonnet4 = "claude-4-sonnet"
    case claudeOpus4 = "claude-4-opus"
    
    // OpenAI
    case gpt5Nano = "gpt-5-nano"
    case gpt5Mini = "gpt-5-mini"
    case gpt5 = "gpt-5"
    case gpt54 = "gpt-5.4"
    case gpt54Pro = "gpt-5.4-pro"
    case gpt41 = "gpt-4.1"
    
    // Minimax
    case minimaxM25Highspeed = "MiniMax-M2.5-highspeed"
    case minimaxM25 = "MiniMax-M2.5"
    case minimaxM21Highspeed = "MiniMax-M2.1-highspeed"
    case minimaxM21 = "MiniMax-M2.1"
    
    var id: String { rawValue }
    
    var displayName: String {
        switch self {
        // Anthropic
        case .claudeHaiku4: return "Haiku 4"
        case .claudeSonnet4: return "Sonnet 4"
        case .claudeOpus4: return "Opus 4"
        // OpenAI
        case .gpt5Nano: return "GPT-5 Nano"
        case .gpt5Mini: return "GPT-5 Mini"
        case .gpt5: return "GPT-5"
        case .gpt54: return "GPT-5.4"
        case .gpt54Pro: return "GPT-5.4 Pro"
        case .gpt41: return "GPT-4.1"
        // Minimax
        case .minimaxM25Highspeed: return "M2.5 Highspeed"
        case .minimaxM25: return "M2.5"
        case .minimaxM21Highspeed: return "M2.1 Highspeed"
        case .minimaxM21: return "M2.1"
        }
    }
    
    var description: String {
        switch self {
        // Anthropic
        case .claudeHaiku4: return "Fastest, best for quick fixes"
        case .claudeSonnet4: return "Balanced speed and quality"
        case .claudeOpus4: return "Most intelligent, complex tasks"
        // OpenAI
        case .gpt5Nano: return "Fastest, most cost-efficient"
        case .gpt5Mini: return "Fast, cost-efficient"
        case .gpt5: return "Intelligent reasoning"
        case .gpt54: return "Most capable"
        case .gpt54Pro: return "Smarter, more precise"
        case .gpt41: return "Smartest non-reasoning"
        // Minimax
        case .minimaxM25Highspeed: return "Fastest M2.5"
        case .minimaxM25: return "Best quality"
        case .minimaxM21Highspeed: return "Fast M2.1"
        case .minimaxM21: return "Previous gen"
        }
    }
    
    var icon: String {
        switch self {
        // Fast models
        case .claudeHaiku4, .gpt5Nano, .gpt5Mini, .minimaxM25Highspeed, .minimaxM21Highspeed:
            return "hare.fill"
        // Balanced models
        case .claudeSonnet4, .gpt5, .gpt41, .minimaxM21:
            return "bolt.fill"
        // Best models
        case .claudeOpus4, .gpt54, .gpt54Pro, .minimaxM25:
            return "brain.head.profile"
        }
    }
    
    var color: Color {
        switch self {
        // Fast models - green
        case .claudeHaiku4, .gpt5Nano, .gpt5Mini, .minimaxM25Highspeed, .minimaxM21Highspeed:
            return .green
        // Balanced models - blue
        case .claudeSonnet4, .gpt5, .gpt41, .minimaxM21:
            return .blue
        // Best models - purple
        case .claudeOpus4, .gpt54, .gpt54Pro, .minimaxM25:
            return .purple
        }
    }
    
    var provider: AIProvider {
        switch self {
        case .claudeHaiku4, .claudeSonnet4, .claudeOpus4:
            return .anthropic
        case .gpt5Nano, .gpt5Mini, .gpt5, .gpt54, .gpt54Pro, .gpt41:
            return .openai
        case .minimaxM25Highspeed, .minimaxM25, .minimaxM21Highspeed, .minimaxM21:
            return .minimax
        }
    }
}

// MARK: - Common Errors

enum AIProviderError: LocalizedError {
    case noAPIKey
    case apiError(String)
    case parseError
    case networkError(Error)
    
    var errorDescription: String? {
        switch self {
        case .noAPIKey: return "No API key configured"
        case .apiError(let message): return message
        case .parseError: return "Failed to parse response"
        case .networkError(let error): return error.localizedDescription
        }
    }
}
