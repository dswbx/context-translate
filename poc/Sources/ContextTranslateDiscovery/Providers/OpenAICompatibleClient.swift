import Foundation

/// Client for OpenAI-style `/chat/completions` and `/models` APIs. Used by OpenRouter and OpenAI.
struct OpenAICompatibleClient: AIProviderClient {
    let baseURL: URL
    let apiKey: String
    let extraHeaders: [String: String]
    /// Nil means the field is not sent.
    let temperature: Double?
    /// Keeps only model IDs that pass. Nil keeps all.
    let modelFilter: ((String) -> Bool)?
    let http: HTTPJSONClient

    static let openRouterBaseURL = URL(string: "https://openrouter.ai/api/v1")!
    static let openAIBaseURL = URL(string: "https://api.openai.com/v1")!

    static func openRouter(apiKey: String) -> OpenAICompatibleClient {
        OpenAICompatibleClient(
            baseURL: openRouterBaseURL,
            apiKey: apiKey,
            extraHeaders: [:],
            temperature: 0.2,
            modelFilter: nil,
            http: .cloud(serviceName: "OpenRouter")
        )
    }

    static func openAI(apiKey: String) -> OpenAICompatibleClient {
        OpenAICompatibleClient(
            baseURL: openAIBaseURL,
            apiKey: apiKey,
            extraHeaders: [:],
            temperature: nil,
            modelFilter: isOpenAIChatModel,
            http: .cloud(serviceName: "OpenAI")
        )
    }

    func complete(prompt: String, model: String) async throws -> String {
        let request = try Self.makeChatRequest(
            baseURL: baseURL,
            apiKey: apiKey,
            model: model,
            prompt: prompt,
            temperature: temperature,
            extraHeaders: extraHeaders
        )
        return try Self.parseCompletion(data: await http.send(request))
    }

    func listModels() async throws -> [ProviderModel] {
        let request = Self.makeModelsRequest(baseURL: baseURL, apiKey: apiKey, extraHeaders: extraHeaders)
        let models = try Self.parseModels(data: await http.send(request))
        guard let modelFilter else {
            return models
        }
        return models.filter { modelFilter($0.id) }
    }

    static func makeChatRequest(
        baseURL: URL,
        apiKey: String,
        model: String,
        prompt: String,
        temperature: Double?,
        extraHeaders: [String: String] = [:]
    ) throws -> URLRequest {
        let body = ChatCompletionRequest(
            model: model,
            messages: [ChatMessage(role: "user", content: prompt)],
            temperature: temperature
        )
        return HTTPJSONClient.jsonRequest(
            url: baseURL.appendingPathComponent("chat/completions"),
            method: "POST",
            headers: headers(apiKey: apiKey, extraHeaders: extraHeaders),
            body: try JSONEncoder().encode(body)
        )
    }

    static func makeModelsRequest(baseURL: URL, apiKey: String, extraHeaders: [String: String] = [:]) -> URLRequest {
        HTTPJSONClient.jsonRequest(
            url: baseURL.appendingPathComponent("models"),
            method: "GET",
            headers: headers(apiKey: apiKey, extraHeaders: extraHeaders)
        )
    }

    static func parseCompletion(data: Data) throws -> String {
        let response = try HTTPJSONClient.decode(ChatCompletionResponse.self, from: data)
        guard let content = response.choices.first?.message.content?
            .trimmingCharacters(in: .whitespacesAndNewlines),
            !content.isEmpty else {
            throw ProviderError.emptyResponse
        }
        return content
    }

    /// Sorted by ID.
    static func parseModels(data: Data) throws -> [ProviderModel] {
        let response = try HTTPJSONClient.decode(ModelListResponse.self, from: data)
        return response.data
            .map { ProviderModel(id: $0.id, displayName: $0.name) }
            .sorted { $0.id < $1.id }
    }

    /// Chat models start with "gpt-", "chatgpt-", or "o" followed by a digit (for example "o3").
    static func isOpenAIChatModel(_ id: String) -> Bool {
        if id.hasPrefix("gpt-") || id.hasPrefix("chatgpt-") {
            return true
        }
        let characters = Array(id)
        return characters.count >= 2 && characters[0] == "o" && characters[1].isNumber
    }

    private static func headers(apiKey: String, extraHeaders: [String: String]) -> [String: String] {
        var headers = extraHeaders
        headers["Authorization"] = "Bearer \(apiKey)"
        return headers
    }

    private struct ChatCompletionRequest: Encodable {
        let model: String
        let messages: [ChatMessage]
        /// Synthesized encoding skips nil, so no temperature key is sent.
        let temperature: Double?
    }

    private struct ChatMessage: Codable {
        let role: String
        let content: String?
    }

    private struct ChatCompletionResponse: Decodable {
        let choices: [Choice]

        struct Choice: Decodable {
            let message: ChatMessage
        }
    }

    private struct ModelListResponse: Decodable {
        let data: [Model]

        struct Model: Decodable {
            let id: String
            /// OpenRouter sends a name. OpenAI does not.
            let name: String?
        }
    }
}
