import Foundation

/// Client for a local Ollama server.
struct OllamaClient: AIProviderClient {
    var baseURL = URL(string: "http://localhost:11434")!
    var http: HTTPJSONClient = .local(serviceName: "Ollama")

    func complete(prompt: String, model: String) async throws -> String {
        let body = GenerateRequest(model: model, prompt: prompt, stream: false)
        let request = HTTPJSONClient.jsonRequest(
            url: baseURL.appendingPathComponent("api/generate"),
            method: "POST",
            body: try JSONEncoder().encode(body)
        )
        let response = try HTTPJSONClient.decode(GenerateResponse.self, from: await http.send(request))
        return response.response.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Sorted by name.
    func listModels() async throws -> [ProviderModel] {
        let request = HTTPJSONClient.jsonRequest(url: baseURL.appendingPathComponent("api/tags"), method: "GET")
        let tags = try HTTPJSONClient.decode(TagsResponse.self, from: await http.send(request))
        return tags.models.map { ProviderModel(id: $0.name) }.sorted { $0.id < $1.id }
    }

    private struct GenerateRequest: Encodable {
        let model: String
        let prompt: String
        let stream: Bool
    }

    private struct GenerateResponse: Decodable {
        let response: String
    }

    private struct TagsResponse: Decodable {
        let models: [Model]

        struct Model: Decodable {
            let name: String
        }
    }
}
