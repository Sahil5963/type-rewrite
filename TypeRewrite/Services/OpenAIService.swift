import Foundation

class OpenAIService: AIProviderService {
    private let apiURL = URL(string: "https://api.openai.com/v1/chat/completions")!
    
    func rewrite(_ text: String, model: AIModel, systemPrompt: String) async throws -> String {
        let settings = AppSettings.shared
        let apiKey = settings.openaiAPIKey.trimmingCharacters(in: .whitespacesAndNewlines)
        
        guard !apiKey.isEmpty else {
            print("❌ [OpenAI] No API key configured")
            throw AIProviderError.noAPIKey
        }
        
        print("🚀 [OpenAI] Starting request...")
        print("   Key: \(apiKey.prefix(10))...*** (\(apiKey.count) chars)")
        print("   Model: \(model.displayName) (\(model.rawValue))")
        print("   Input: \"\(text.prefix(50))...\" (\(text.count) chars)")
        
        var request = URLRequest(url: apiURL)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.timeoutInterval = 30
        
        let body: [String: Any] = [
            "model": model.rawValue,
            "max_tokens": 4096,
            "messages": [
                ["role": "system", "content": systemPrompt],
                ["role": "user", "content": text]
            ]
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        
        let start = Date()
        let (data, response) = try await URLSession.shared.data(for: request)
        let elapsed = Date().timeIntervalSince(start)
        
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        print("📡 [OpenAI] Response: HTTP \(status) in \(String(format: "%.2f", elapsed))s")
        
        guard status == 200 else {
            let errorMsg = String(data: data, encoding: .utf8) ?? "Unknown error"
            print("❌ [OpenAI] Error: \(errorMsg)")
            throw AIProviderError.apiError(errorMsg)
        }
        
        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        
        // Log usage
        if let usage = json?["usage"] as? [String: Any] {
            let input = usage["prompt_tokens"] as? Int ?? 0
            let output = usage["completion_tokens"] as? Int ?? 0
            print("📊 [OpenAI] Tokens: \(input) in → \(output) out")
        }
        
        let choices = json?["choices"] as? [[String: Any]]
        let message = choices?.first?["message"] as? [String: Any]
        guard let result = message?["content"] as? String else {
            print("❌ [OpenAI] Failed to parse response")
            throw AIProviderError.parseError
        }
        
        print("✅ [OpenAI] Success: \"\(result.prefix(50))...\" (\(result.count) chars)")
        return result
    }
}
