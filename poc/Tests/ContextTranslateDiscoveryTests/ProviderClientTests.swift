@testable import ContextTranslateDiscovery
import Foundation
import XCTest

final class ProviderRequestTests: XCTestCase {
    private func jsonBody(_ request: URLRequest) throws -> [String: Any] {
        let body = try XCTUnwrap(request.httpBody)
        return try XCTUnwrap(JSONSerialization.jsonObject(with: body) as? [String: Any])
    }

    func testOpenAIChatRequest() throws {
        let request = try OpenAICompatibleClient.makeChatRequest(
            baseURL: OpenAICompatibleClient.openAIBaseURL,
            apiKey: "sk-test",
            model: "gpt-test",
            prompt: "Hello",
            temperature: nil
        )

        XCTAssertEqual(request.url?.absoluteString, "https://api.openai.com/v1/chat/completions")
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer sk-test")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")

        let body = try jsonBody(request)
        XCTAssertEqual(body["model"] as? String, "gpt-test")
        XCTAssertNil(body["temperature"])
        let messages = try XCTUnwrap(body["messages"] as? [[String: String]])
        XCTAssertEqual(messages, [["role": "user", "content": "Hello"]])
    }

    func testOpenRouterChatRequestKeepsTemperatureAndExtraHeaders() throws {
        let request = try OpenAICompatibleClient.makeChatRequest(
            baseURL: OpenAICompatibleClient.openRouterBaseURL,
            apiKey: "or-test",
            model: "openrouter/auto",
            prompt: "Hi",
            temperature: 0.2,
            extraHeaders: ["X-Title": "Test"]
        )

        XCTAssertEqual(request.url?.absoluteString, "https://openrouter.ai/api/v1/chat/completions")
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer or-test")
        XCTAssertEqual(request.value(forHTTPHeaderField: "X-Title"), "Test")

        let body = try jsonBody(request)
        XCTAssertEqual(body["model"] as? String, "openrouter/auto")
        XCTAssertEqual(body["temperature"] as? Double, 0.2)
    }

    func testOpenAIModelsRequest() {
        let request = OpenAICompatibleClient.makeModelsRequest(baseURL: OpenAICompatibleClient.openAIBaseURL, apiKey: "sk-test")

        XCTAssertEqual(request.url?.absoluteString, "https://api.openai.com/v1/models")
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer sk-test")
        XCTAssertNil(request.httpBody)
    }

    func testAnthropicMessagesRequest() throws {
        let request = try AnthropicClient.makeMessagesRequest(apiKey: "ant-test", model: "claude-haiku-5-5", prompt: "Hello")

        XCTAssertEqual(request.url?.absoluteString, "https://api.anthropic.com/v1/messages")
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.value(forHTTPHeaderField: "x-api-key"), "ant-test")
        XCTAssertEqual(request.value(forHTTPHeaderField: "anthropic-version"), "2026-10-21")
        XCTAssertEqual(request.value(forHTTPHeaderField: "content-type"), "application/json")
        XCTAssertNil(request.value(forHTTPHeaderField: "Authorization"))

        let body = try jsonBody(request)
        XCTAssertEqual(body["model"] as? String, "claude-haiku-5-5")
        XCTAssertEqual(body["max_tokens"] as? Int, 4096)
        XCTAssertEqual(body["messages"] as? [[String: String]], [["role": "user", "content": "Hello"]])
        XCTAssertEqual(body["output_config"] as? [String: String], ["effort": "low"])
        XCTAssertNil(body["temperature"])
        XCTAssertNil(body["top_p"])
        XCTAssertNil(body["top_k"])
    }

    func testAnthropicModelsRequest() {
        let request = AnthropicClient.makeModelsRequest(apiKey: "ant-test")

        XCTAssertEqual(request.url?.host, "api.anthropic.com")
        XCTAssertEqual(request.url?.path, "/v1/models")
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.value(forHTTPHeaderField: "x-api-key"), "ant-test")
        XCTAssertEqual(request.value(forHTTPHeaderField: "anthropic-version"), "2026-10-21")
    }

    func testAnthropicDefaultModel() {
        XCTAssertEqual(AIProvider.anthropic.defaultModel, "claude-haiku-5-5")
        XCTAssertEqual(AIProvider.openAI.defaultModel, "")
    }
}

final class ProviderResponseTests: XCTestCase {
    func testOpenAIParsesFirstChoice() throws {
        let data = Data(#"{"choices":[{"message":{"role":"assistant","content":"  Hallo Welt \n"}}]}"#.utf8)

        XCTAssertEqual(try OpenAICompatibleClient.parseCompletion(data: data), "Hallo Welt")
    }

    func testOpenAIEmptyContentThrows() {
        let data = Data(#"{"choices":[{"message":{"role":"assistant","content":"  "}}]}"#.utf8)

        XCTAssertThrowsError(try OpenAICompatibleClient.parseCompletion(data: data)) { error in
            XCTAssertEqual(error as? ProviderError, .emptyResponse)
        }
    }

    func testOpenAINullContentThrows() {
        let data = Data(#"{"choices":[{"message":{"role":"assistant","content":null}}]}"#.utf8)

        XCTAssertThrowsError(try OpenAICompatibleClient.parseCompletion(data: data)) { error in
            XCTAssertEqual(error as? ProviderError, .emptyResponse)
        }
    }

    func testOpenAIInvalidJSONThrows() {
        XCTAssertThrowsError(try OpenAICompatibleClient.parseCompletion(data: Data("nope".utf8))) { error in
            XCTAssertEqual(error as? ProviderError, .invalidResponse)
        }
    }

    func testAnthropicJoinsTextBlocks() throws {
        let data = Data(#"{"content":[{"type":"thinking","thinking":"..."},{"type":"text","text":"Hallo "},{"type":"text","text":"Welt"}],"stop_reason":"end_turn"}"#.utf8)

        XCTAssertEqual(try AnthropicClient.parseMessage(data: data), "Hallo Welt")
    }

    func testAnthropicRefusalThrows() {
        let data = Data(#"{"content":[],"stop_reason":"refusal"}"#.utf8)

        XCTAssertThrowsError(try AnthropicClient.parseMessage(data: data)) { error in
            XCTAssertEqual(error as? ProviderError, .refused)
            XCTAssertFalse((error as? ProviderError)?.message.isEmpty ?? true)
        }
    }

    func testAnthropicEmptyContentThrows() {
        let data = Data(#"{"content":[],"stop_reason":"end_turn"}"#.utf8)

        XCTAssertThrowsError(try AnthropicClient.parseMessage(data: data)) { error in
            XCTAssertEqual(error as? ProviderError, .emptyResponse)
        }
    }

    func testOpenAIModelListParsesAndSorts() throws {
        let data = Data(#"{"object":"list","data":[{"id":"gpt-b","object":"model"},{"id":"gpt-a","object":"model"}]}"#.utf8)

        let models = try OpenAICompatibleClient.parseModels(data: data)

        XCTAssertEqual(models, [ProviderModel(id: "gpt-a"), ProviderModel(id: "gpt-b")])
    }

    func testOpenAIChatModelFilter() {
        let ids = ["gpt-x", "o3", "o4-mini", "chatgpt-x", "omni-moderation-latest", "text-embedding-3-small", "dall-e-3", "whisper-1", "o"]

        XCTAssertEqual(ids.filter(OpenAICompatibleClient.isOpenAIChatModel), ["gpt-x", "o3", "o4-mini", "chatgpt-x"])
    }

    func testAnthropicModelListParsesDisplayNames() throws {
        let data = Data(#"{"data":[{"type":"model","id":"claude-haiku-5-5","display_name":"Claude Haiku 5.5","created_at":"2026-01-01T00:00:00Z"},{"type":"model","id":"claude-x"}],"has_more":false}"#.utf8)

        let models = try AnthropicClient.parseModels(data: data)

        XCTAssertEqual(models.map(\.id), ["claude-haiku-5-5", "claude-x"])
        XCTAssertEqual(models.map(\.displayName), ["Claude Haiku 5.5", "claude-x"])
    }
}

final class ProviderErrorMappingTests: XCTestCase {
    func testStatusMapping() {
        let body = Data()

        XCTAssertNil(HTTPJSONClient.error(forStatus: 200, body: body))
        XCTAssertEqual(HTTPJSONClient.error(forStatus: 401, body: body), .unauthorized(message: nil))
        XCTAssertEqual(HTTPJSONClient.error(forStatus: 403, body: body), .unauthorized(message: nil))
        let authBody = Data(#"{"type":"error","error":{"type":"authentication_error","message":"invalid x-api-key"}}"#.utf8)
        XCTAssertEqual(HTTPJSONClient.error(forStatus: 401, body: authBody), .unauthorized(message: "invalid x-api-key"))
        XCTAssertEqual(HTTPJSONClient.error(forStatus: 402, body: body), .insufficientCredits)
        XCTAssertEqual(HTTPJSONClient.error(forStatus: 429, body: body), .rateLimited)
    }

    func testServerErrorReadsMessageFromBody() {
        let body = Data(#"{"type":"error","error":{"type":"api_error","message":"Internal server error"}}"#.utf8)

        let error = HTTPJSONClient.error(forStatus: 500, body: body)

        XCTAssertEqual(error, .http(status: 500, message: "Internal server error"))
        XCTAssertEqual(error?.message, "Request failed (HTTP 500): Internal server error")
    }

    func testServerErrorWithoutJSONBody() {
        let error = HTTPJSONClient.error(forStatus: 500, body: Data("<html>".utf8))

        XCTAssertEqual(error, .http(status: 500, message: nil))
        XCTAssertEqual(error?.message, "Request failed (HTTP 500).")
    }

    func testOllamaStringErrorBody() {
        XCTAssertEqual(HTTPJSONClient.errorMessage(from: Data(#"{"error":"model not found"}"#.utf8)), "model not found")
    }

    func testValidateThrowsForNon2xx() throws {
        let url = try XCTUnwrap(URL(string: "https://api.openai.com/v1/models"))
        let response = try XCTUnwrap(HTTPURLResponse(url: url, statusCode: 429, httpVersion: nil, headerFields: nil))

        XCTAssertThrowsError(try HTTPJSONClient.validate(data: Data(), response: response)) { error in
            XCTAssertEqual(error as? ProviderError, .rateLimited)
        }
    }

    func testMissingKeyMessageNamesProvider() {
        XCTAssertThrowsError(try AIProvider.openAI.makeClient(apiKey: nil)) { error in
            XCTAssertEqual(error as? ProviderError, .missingAPIKey(provider: "OpenAI"))
        }
    }
}

final class APIKeyDictionaryTests: XCTestCase {
    func testRoundTrip() throws {
        let keys: [AIProvider: String] = [.openRouter: "or-1", .openAI: "sk-2", .anthropic: "ant-3"]

        let data = try APIKeyDictionary.encode(keys)

        XCTAssertEqual(String(data: data, encoding: .utf8), #"{"anthropic":"ant-3","openAI":"sk-2","openRouter":"or-1"}"#)
        XCTAssertEqual(APIKeyDictionary.decode(data), keys)
    }

    func testDecodeIgnoresUnknownProvidersAndEmptyKeys() {
        let data = Data(#"{"codexCLI":"x","openAI":"","anthropic":"ant"}"#.utf8)

        XCTAssertEqual(APIKeyDictionary.decode(data), [.anthropic: "ant"])
    }

    func testDecodeInvalidDataReturnsEmpty() {
        XCTAssertEqual(APIKeyDictionary.decode(Data("not json".utf8)), [:])
    }
}

final class AIProviderTests: XCTestCase {
    func testRemovedCodexProviderFallsBackToOllama() {
        let key = "ContextTranslateTests.SelectedProvider"
        UserDefaults.standard.set("codexCLI", forKey: key)
        defer { UserDefaults.standard.removeObject(forKey: key) }

        XCTAssertEqual(AIProvider.savedValue(forKey: key, fallback: .ollama), .ollama)
    }

    func testKeyProviders() {
        XCTAssertEqual(AIProvider.keyProviders, [.openRouter, .openAI, .anthropic])
    }
}

final class APIKeyFormatTests: XCTestCase {
    func testAnthropicKeyFormat() {
        XCTAssertNil(DiscoveryStore.apiKeyFormatWarning("sk-ant-api03-abc", for: .anthropic))
        XCTAssertNotNil(DiscoveryStore.apiKeyFormatWarning("sk-ant-oat01-abc", for: .anthropic))
        XCTAssertNotNil(DiscoveryStore.apiKeyFormatWarning("abc", for: .anthropic))
    }

    func testOpenAIKeyFormat() {
        XCTAssertNil(DiscoveryStore.apiKeyFormatWarning("sk-proj-abc", for: .openAI))
        XCTAssertNotNil(DiscoveryStore.apiKeyFormatWarning("abc", for: .openAI))
    }
}
