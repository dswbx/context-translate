import Foundation

protocol AIProviderClient {
    func complete(prompt: String, model: String) async throws -> String
    func listModels() async throws -> [ProviderModel]
}

struct ProviderModel: Identifiable, Hashable {
    let id: String
    let displayName: String

    init(id: String, displayName: String? = nil) {
        self.id = id
        self.displayName = displayName ?? id
    }
}

enum AIProvider: String, CaseIterable, Identifiable {
    case ollama
    case openRouter
    case openAI
    case anthropic
    case appleIntelligence

    var id: String { rawValue }

    var name: String {
        switch self {
        case .ollama: return "Ollama"
        case .openRouter: return "OpenRouter"
        case .openAI: return "OpenAI"
        case .anthropic: return "Claude"
        case .appleIntelligence: return "Apple Intelligence"
        }
    }

    /// Providers that need an API key stored in Keychain.
    static let keyProviders: [AIProvider] = allCases.filter(\.requiresAPIKey)

    var requiresAPIKey: Bool {
        switch self {
        case .openRouter, .openAI, .anthropic: return true
        case .ollama, .appleIntelligence: return false
        }
    }

    /// True when the model list comes from the API and is shown as a picker.
    var usesModelPicker: Bool {
        switch self {
        case .openAI, .anthropic: return true
        case .ollama, .openRouter, .appleIntelligence: return false
        }
    }

    /// Company that receives the selected text, for privacy notes.
    var vendorName: String {
        switch self {
        case .anthropic: return "Anthropic"
        default: return name
        }
    }

    var privacyNote: String {
        switch self {
        case .ollama:
            return "Ollama keeps model calls local on this Mac."
        case .openRouter:
            return "Selected text is sent to OpenRouter and the upstream model provider you choose, using your API key."
        case .openAI, .anthropic:
            return "Selected text is sent to \(vendorName) using your API key."
        case .appleIntelligence:
            return "Apple Intelligence uses Apple on-device features when this Mac is eligible and ready."
        }
    }

    var notReadyTitle: String {
        switch self {
        case .appleIntelligence: return "Apple Intelligence is not ready"
        default: return "No model configured"
        }
    }

    var apiKeyLabel: String {
        "\(name) API key"
    }

    /// Model used until the user picks another one. OpenAI has no default: the user picks from the list.
    var defaultModel: String {
        switch self {
        case .openRouter: return "openrouter/auto"
        case .anthropic: return AnthropicClient.defaultModel
        case .ollama, .openAI, .appleIntelligence: return ""
        }
    }

    var modelDefaultsKey: String? {
        switch self {
        case .ollama: return "ContextDiscovery.SelectedOllamaModel"
        case .openRouter: return "ContextDiscovery.SelectedOpenRouterModel"
        case .openAI: return "ContextDiscovery.SelectedOpenAIModel"
        case .anthropic: return "ContextDiscovery.SelectedAnthropicModel"
        case .appleIntelligence: return nil
        }
    }

    var hasAPIKeyDefaultsKey: String? {
        switch self {
        case .openRouter: return "ContextDiscovery.OpenRouter.HasAPIKey"
        case .openAI: return "ContextDiscovery.OpenAI.HasAPIKey"
        case .anthropic: return "ContextDiscovery.Anthropic.HasAPIKey"
        case .ollama, .appleIntelligence: return nil
        }
    }

    /// Returns nil for Apple Intelligence, which runs through FoundationModels and Translation instead.
    func makeClient(apiKey: String?) throws -> AIProviderClient? {
        if requiresAPIKey {
            guard let apiKey, !apiKey.isEmpty else {
                throw ProviderError.missingAPIKey(provider: name)
            }
        }
        switch self {
        case .ollama:
            return OllamaClient()
        case .openRouter:
            return OpenAICompatibleClient.openRouter(apiKey: apiKey ?? "")
        case .openAI:
            return OpenAICompatibleClient.openAI(apiKey: apiKey ?? "")
        case .anthropic:
            return AnthropicClient(apiKey: apiKey ?? "")
        case .appleIntelligence:
            return nil
        }
    }

    /// Unknown saved values (for example the removed `codexCLI`) fall back to `fallback`.
    static func savedValue(forKey key: String, fallback: AIProvider) -> AIProvider {
        guard let rawValue = UserDefaults.standard.string(forKey: key),
              let provider = AIProvider(rawValue: rawValue) else {
            return fallback
        }

        return provider
    }
}
