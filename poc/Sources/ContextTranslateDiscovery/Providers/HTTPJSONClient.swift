import Foundation

/// Sends JSON requests over a dedicated URLSession with explicit timeouts and maps failures to `ProviderError`.
struct HTTPJSONClient {
    let session: URLSession
    /// Name used in network error messages, for example "Ollama".
    let serviceName: String

    /// Local Ollama can be slow when a model loads cold.
    static let localSession = makeSession(timeout: 120)
    static let cloudSession = makeSession(timeout: 60)

    static func local(serviceName: String) -> HTTPJSONClient {
        HTTPJSONClient(session: localSession, serviceName: serviceName)
    }

    static func cloud(serviceName: String) -> HTTPJSONClient {
        HTTPJSONClient(session: cloudSession, serviceName: serviceName)
    }

    static func makeSession(timeout: TimeInterval) -> URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = timeout
        configuration.timeoutIntervalForResource = timeout
        configuration.waitsForConnectivity = false
        return URLSession(configuration: configuration)
    }

    static func jsonRequest(url: URL, method: String, headers: [String: String] = [:], body: Data? = nil) -> URLRequest {
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if body != nil {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        for (name, value) in headers {
            request.setValue(value, forHTTPHeaderField: name)
        }
        request.httpBody = body
        return request
    }

    /// Sends the request and returns the body of a 2xx response.
    func send(_ request: URLRequest) async throws -> Data {
        try Task.checkCancellation()
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch let error as URLError {
            throw mapURLError(error)
        }
        try Task.checkCancellation()
        return try Self.validate(data: data, response: response)
    }

    private func mapURLError(_ error: URLError) -> Error {
        switch error.code {
        case .cancelled:
            return CancellationError()
        case .timedOut:
            return ProviderError.timedOut(service: serviceName)
        default:
            return ProviderError.unreachable(service: serviceName)
        }
    }

    static func validate(data: Data, response: URLResponse) throws -> Data {
        guard let httpResponse = response as? HTTPURLResponse else {
            throw ProviderError.invalidResponse
        }
        if let error = error(forStatus: httpResponse.statusCode, body: data) {
            throw error
        }
        return data
    }

    /// Returns nil for 2xx status codes.
    static func error(forStatus status: Int, body: Data) -> ProviderError? {
        switch status {
        case 200..<300:
            return nil
        case 401, 403:
            return .unauthorized(message: errorMessage(from: body))
        case 402:
            return .insufficientCredits
        case 429:
            return .rateLimited
        default:
            return .http(status: status, message: errorMessage(from: body))
        }
    }

    /// Reads `error.message` (OpenAI, OpenRouter, Anthropic) or a string `error` (Ollama) from a JSON error body.
    static func errorMessage(from body: Data) -> String? {
        guard let object = try? JSONSerialization.jsonObject(with: body) as? [String: Any] else {
            return nil
        }
        let raw: String?
        if let error = object["error"] as? [String: Any] {
            raw = error["message"] as? String
        } else {
            raw = object["error"] as? String
        }
        guard let message = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !message.isEmpty else {
            return nil
        }
        return String(message.prefix(300))
    }

    static func decode<T: Decodable>(_ type: T.Type, from data: Data) throws -> T {
        do {
            return try JSONDecoder().decode(type, from: data)
        } catch {
            throw ProviderError.invalidResponse
        }
    }
}
