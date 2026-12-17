import Foundation

/// Typed provider failure. `message` is shown to the user and never contains an API key.
enum ProviderError: LocalizedError, Equatable {
    case missingAPIKey(provider: String)
    case missingModel(provider: String)
    case unauthorized(message: String?)
    case insufficientCredits
    case rateLimited
    case http(status: Int, message: String?)
    case emptyResponse
    case invalidResponse
    case refused
    case unreachable(service: String)
    case timedOut(service: String)

    var message: String {
        switch self {
        case .missingAPIKey(let provider):
            return "Add your \(provider) API key in Settings."
        case .missingModel(let provider):
            return "Choose a model for \(provider) in Settings."
        case .unauthorized(let message):
            if let message, !message.isEmpty {
                return "The API key was rejected: \(message)"
            }
            return "The API key was rejected. Check the key and its permissions."
        case .insufficientCredits:
            return "The account has no credits left. Add credits and try again."
        case .rateLimited:
            return "Rate limit reached. Wait a moment and try again."
        case .http(let status, let message):
            if let message, !message.isEmpty {
                return "Request failed (HTTP \(status)): \(message)"
            }
            return "Request failed (HTTP \(status))."
        case .emptyResponse:
            return "The model returned an empty response."
        case .invalidResponse:
            return "The provider returned a response that could not be read."
        case .refused:
            return "The model refused to answer this request."
        case .unreachable(let service):
            return "Could not reach \(service). Check that it is running and that this Mac is online."
        case .timedOut(let service):
            return "\(service) did not answer in time. Try again."
        }
    }

    var errorDescription: String? {
        message
    }
}
