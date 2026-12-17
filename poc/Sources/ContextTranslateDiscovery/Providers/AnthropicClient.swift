import Foundation

/// Client for the Anthropic Messages API.
struct AnthropicClient: AIProviderClient {
    let apiKey: String
    var http: HTTPJSONClient = .cloud(serviceName: "Anthropic")

    static let baseURL = URL(string: "https://api.anthropic.com/v1")!
    static let apiVersion = "2026-10-21"
    static let defaultModel = "claude-haiku-5-5"
    static let maxTokens = 4096

    func complete(prompt: String, model: String) async throws -> String {
        let request = try Self.makeMessagesRequest(apiKey: apiKey, model: model, prompt: prompt)
        return try Self.parseMessage(data: await http.send(request))
    }

    func listModels() async throws -> [ProviderModel] {
        try Self.parseModels(data: await http.send(Self.makeModelsRequest(apiKey: apiKey)))
    }

    /// API version 2026-10-21 rejects temperature, top_p and top_k, so none are sent.
    static func makeMessagesRequest(apiKey: String, model: String, prompt: String) throws -> URLRequest {
        let body = MessagesRequest(
            model: model,
            maxTokens: maxTokens,
            messages: [Message(role: "user", content: prompt)],
            outputConfig: OutputConfig(effort: "low")
        )
        return HTTPJSONClient.jsonRequest(
            url: baseURL.appendingPathComponent("messages"),
            method: "POST",
            headers: headers(apiKey: apiKey),
            body: try JSONEncoder().encode(body)
        )
    }

    static func makeModelsRequest(apiKey: String) -> URLRequest {
        var components = URLComponents(url: baseURL.appendingPathComponent("models"), resolvingAgainstBaseURL: false)!
        components.queryItems = [URLQueryItem(name: "limit", value: "1000")]
        return HTTPJSONClient.jsonRequest(url: components.url!, method: "GET", headers: headers(apiKey: apiKey))
    }

    /// Joins all text blocks. Throws `.refused` when the model refused.
    static func parseMessage(data: Data) throws -> String {
        let response = try HTTPJSONClient.decode(MessagesResponse.self, from: data)
        if response.stopReason == "refusal" {
            throw ProviderError.refused
        }
        let text = response.content
            .filter { $0.type == "text" }
            .compactMap(\.text)
            .joined()
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else {
            throw ProviderError.emptyResponse
        }
        return text
    }

    /// Keeps the API order (newest first).
    static func parseModels(data: Data) throws -> [ProviderModel] {
        let response = try HTTPJSONClient.decode(ModelListResponse.self, from: data)
        return response.data.map { ProviderModel(id: $0.id, displayName: $0.displayName) }
    }

    private static func headers(apiKey: String) -> [String: String] {
        [
            "x-api-key": apiKey,
            "anthropic-version": apiVersion,
            "content-type": "application/json"
        ]
    }

    private struct MessagesRequest: Encodable {
        let model: String
        let maxTokens: Int
        let messages: [Message]
        let outputConfig: OutputConfig

        enum CodingKeys: String, CodingKey {
            case model
            case maxTokens = "max_tokens"
            case messages
            case outputConfig = "output_config"
        }
    }

    private struct Message: Encodable {
        let role: String
        let content: String
    }

    private struct OutputConfig: Encodable {
        let effort: String
    }

    private struct MessagesResponse: Decodable {
        let content: [ContentBlock]
        let stopReason: String?

        enum CodingKeys: String, CodingKey {
            case content
            case stopReason = "stop_reason"
        }

        struct ContentBlock: Decodable {
            let type: String
            let text: String?
        }
    }

    private struct ModelListResponse: Decodable {
        let data: [Model]

        struct Model: Decodable {
            let id: String
            let displayName: String?

            enum CodingKeys: String, CodingKey {
                case id
                case displayName = "display_name"
            }
        }
    }
}
