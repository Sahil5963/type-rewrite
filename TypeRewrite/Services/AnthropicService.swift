import Foundation

class AnthropicService: AIProviderService {
    private let useMock = false // Real API enabled
    private let apiURL = URL(string: "https://api.anthropic.com/v1/messages")!

    func rewrite(_ text: String, model: AIModel, systemPrompt: String) async throws -> String {
        if useMock { return try await mock(text) }

        let settings = AppSettings.shared
        let apiKey = settings.anthropicAPIKey.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !apiKey.isEmpty else {
            print("❌ [Anthropic] No API key configured")
            throw AIProviderError.noAPIKey
        }

        print("🚀 [Anthropic] Starting request...")
        print("   Key: \(apiKey.prefix(10))...*** (\(apiKey.count) chars)")
        print("   Model: \(model.displayName) (\(model.rawValue))")
        print("   Input: \"\(text.prefix(50))...\" (\(text.count) chars)")

        var request = URLRequest(url: apiURL)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(apiKey, forHTTPHeaderField: "x-api-key")
        request.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
        request.timeoutInterval = 30

        let body: [String: Any] = [
            "model": model.rawValue,
            "max_tokens": 4096,
            "system": systemPrompt,
            "messages": [["role": "user", "content": text]]
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let start = Date()
        let (data, response) = try await URLSession.shared.data(for: request)
        let elapsed = Date().timeIntervalSince(start)

        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        print("📡 [Anthropic] Response: HTTP \(status) in \(String(format: "%.2f", elapsed))s")

        guard status == 200 else {
            let errorMsg = String(data: data, encoding: .utf8) ?? "Unknown error"
            print("❌ [Anthropic] Error: \(errorMsg)")
            throw AIProviderError.apiError(errorMsg)
        }

        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]

        // Log usage
        if let usage = json?["usage"] as? [String: Any] {
            let input = usage["input_tokens"] as? Int ?? 0
            let output = usage["output_tokens"] as? Int ?? 0
            print("📊 [Anthropic] Tokens: \(input) in → \(output) out")
        }

        let content = (json?["content"] as? [[String: Any]])?.first
        guard let result = content?["text"] as? String else {
            print("❌ [Anthropic] Failed to parse response")
            throw AIProviderError.parseError
        }

        print("✅ [Anthropic] Success: \"\(result.prefix(50))...\" (\(result.count) chars)")
        return result
    }

    private func mock(_ text: String) async throws -> String {
        print("🎭 [Mock] Processing...")
        try await Task.sleep(nanoseconds: 600_000_000)
        let fixes = ["teh":"the","hte":"the","dont":"don't","cant":"can't","im":"I'm",
                     "hwo":"how","adn":"and","taht":"that","jsut":"just","yuo":"you"]
        var r = text
        for (k,v) in fixes { r = r.replacingOccurrences(of: k, with: v, options: .caseInsensitive) }
        return r.prefix(1).uppercased() + r.dropFirst()
    }
}
