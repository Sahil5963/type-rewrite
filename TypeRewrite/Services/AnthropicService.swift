import Foundation

class AnthropicService {
    private let useMock = false // Real API enabled
    private let api = URL(string: "https://api.anthropic.com/v1/messages")!

    func correctText(_ text: String, systemPrompt: String) async throws -> String {
        if useMock { return try await mock(text) }

        let settings = AppSettings.shared
        let apiKey = settings.apiKey.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !apiKey.isEmpty else {
            print("❌ [API] No API key configured")
            throw Err.noKey
        }

        print("🚀 [API] Starting request...")
        print("   Key: \(apiKey.prefix(10))...*** (\(apiKey.count) chars)")
        print("   Model: \(settings.selectedModel.displayName) (\(settings.selectedModel.rawValue))")
        print("   Input: \"\(text.prefix(50))...\" (\(text.count) chars)")

        var req = URLRequest(url: api)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue(apiKey, forHTTPHeaderField: "x-api-key")
        req.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
        req.timeoutInterval = 30

        let body: [String: Any] = [
            "model": settings.selectedModel.rawValue,
            "max_tokens": 4096,
            "system": systemPrompt,
            "messages": [["role": "user", "content": text]]
        ]
        req.httpBody = try JSONSerialization.data(withJSONObject: body)

        let start = Date()
        let (data, res) = try await URLSession.shared.data(for: req)
        let elapsed = Date().timeIntervalSince(start)

        let status = (res as? HTTPURLResponse)?.statusCode ?? 0
        print("📡 [API] Response: HTTP \(status) in \(String(format: "%.2f", elapsed))s")

        guard status == 200 else {
            let errMsg = String(data: data, encoding: .utf8) ?? "Unknown error"
            print("❌ [API] Error: \(errMsg)")
            throw Err.api(errMsg)
        }

        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]

        // Log usage
        if let usage = json?["usage"] as? [String: Any] {
            let input = usage["input_tokens"] as? Int ?? 0
            let output = usage["output_tokens"] as? Int ?? 0
            print("📊 [API] Tokens: \(input) in → \(output) out")
        }

        let content = (json?["content"] as? [[String: Any]])?.first
        guard let result = content?["text"] as? String else {
            print("❌ [API] Failed to parse response")
            throw Err.parse
        }

        print("✅ [API] Success: \"\(result.prefix(50))...\" (\(result.count) chars)")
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

    enum Err: LocalizedError {
        case noKey, api(String), parse
        var errorDescription: String? {
            switch self {
            case .noKey: return "No API key"
            case .api(let m): return m
            case .parse: return "Parse error"
            }
        }
    }
}
