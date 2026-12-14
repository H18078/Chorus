import AnyLanguageModel
import Foundation

enum LanguageModelFactoryError: LocalizedError {
    case missingProvider
    case invalidBaseURL
    case missingModel
    case missingAPIKey

    var errorDescription: String? {
        switch self {
        case .missingProvider:
            "还没有可用的模型服务，请先在设置中添加服务商。"
        case .invalidBaseURL:
            "服务商的基础地址无效，请检查 URL。"
        case .missingModel:
            "服务商没有配置模型名称。"
        case .missingAPIKey:
            "官方服务需要 API Key。"
        }
    }
}

enum LanguageModelFactory {
    static func make(
        for provider: ProviderAccount,
        model modelOverride: String? = nil,
        apiKey: String?
    ) throws -> any LanguageModel {
        guard let parsedURL = normalizedURL(provider.baseURL) else {
            throw LanguageModelFactoryError.invalidBaseURL
        }
        let url = provider.kind.resolvedBaseURL(parsedURL)

        let requestedModel = modelOverride ?? provider.model
        let model = requestedModel.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !model.isEmpty else {
            throw LanguageModelFactoryError.missingModel
        }

        let key = apiKey?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if provider.kind.isOfficialHost(url), key.isEmpty {
            throw LanguageModelFactoryError.missingAPIKey
        }

        switch provider.kind {
        case .openAI:
            return OpenAILanguageModel(
                baseURL: url,
                apiKey: key,
                model: model,
                apiVariant: provider.openAIVariant == .responses ? .responses : .chatCompletions
            )
        case .anthropic:
            return AnthropicLanguageModel(
                baseURL: url,
                apiKey: key,
                model: model
            )
        }
    }

    static func normalizedURL(_ rawValue: String) -> URL? {
        let trimmed = rawValue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard
            let components = URLComponents(string: trimmed),
            let scheme = components.scheme?.lowercased(),
            scheme == "http" || scheme == "https",
            let host = components.host,
            !host.isEmpty
        else {
            return nil
        }

        var normalized = components
        normalized.scheme = scheme
        var path = normalized.percentEncodedPath
        while path.count > 1, path.hasSuffix("/") {
            path.removeLast()
        }
        if path == "/" {
            path = ""
        }
        normalized.percentEncodedPath = path
        return normalized.url
    }
}
