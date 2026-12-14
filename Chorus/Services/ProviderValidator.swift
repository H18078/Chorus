import Foundation

struct ProviderDraft {
    var name: String
    var kind: ProviderKind
    var baseURL: String
    var model: String
    var openAIVariant: OpenAIAPIVariant
    var apiKey: String
    var isDefault: Bool
    var hasStoredKey: Bool

    init(provider: ProviderAccount, hasStoredKey: Bool) {
        self.name = provider.name
        self.kind = provider.kind
        self.baseURL = provider.baseURL
        self.model = provider.model
        self.openAIVariant = provider.openAIVariant
        self.apiKey = ""
        self.isDefault = provider.isDefault
        self.hasStoredKey = hasStoredKey
    }

    init(kind: ProviderKind) {
        self.name = kind.displayName
        self.kind = kind
        self.baseURL = kind.defaultBaseURL
        self.model = kind.defaultModel
        self.openAIVariant = .chatCompletions
        self.apiKey = ""
        self.isDefault = false
        self.hasStoredKey = false
    }
}

struct ValidatedProvider {
    let name: String
    let kind: ProviderKind
    let baseURL: String
    let model: String
    let openAIVariant: OpenAIAPIVariant
    let apiKey: String
    let isDefault: Bool
}

enum ProviderValidationError: LocalizedError {
    case invalid(String)

    var errorDescription: String? {
        switch self {
        case .invalid(let message):
            message
        }
    }
}

enum ProviderValidator {
    static func validate(_ draft: ProviderDraft) throws -> ValidatedProvider {
        let name = draft.name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else {
            throw ProviderValidationError.invalid("请填写服务商名称。")
        }

        let model = draft.model.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !model.isEmpty else {
            throw ProviderValidationError.invalid("请填写模型名称。")
        }

        let rawURL = draft.baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard
            let components = URLComponents(string: rawURL),
            components.query == nil,
            components.fragment == nil,
            let normalized = LanguageModelFactory.normalizedURL(rawURL)
        else {
            throw ProviderValidationError.invalid("基础地址需要是完整的 http 或 https URL，且不能包含查询参数。")
        }

        let url = normalizePath(for: draft.kind, url: normalized)
        let key = draft.apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        if draft.kind.isOfficialHost(url), key.isEmpty, !draft.hasStoredKey {
            throw ProviderValidationError.invalid("使用 \(draft.kind.displayName) 官方地址时必须填写 API Key。")
        }

        return ValidatedProvider(
            name: name,
            kind: draft.kind,
            baseURL: url.absoluteString,
            model: model,
            openAIVariant: draft.openAIVariant,
            apiKey: key,
            isDefault: draft.isDefault
        )
    }

    /// Anthropic's SDK appends `v1/messages`, so a pasted `/v1` suffix would be duplicated.
    private static func normalizePath(for kind: ProviderKind, url: URL) -> URL {
        guard kind == .anthropic, var components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
            return url
        }

        var path = components.percentEncodedPath
        if path.hasSuffix("/v1") {
            path.removeLast(3)
        }
        if path == "/" {
            path = ""
        }
        components.percentEncodedPath = path
        return components.url ?? url
    }

    static func keyHelp(kind: ProviderKind, baseURL: String) -> String {
        guard let url = LanguageModelFactory.normalizedURL(baseURL) else {
            return "API Key 只保存在本机钥匙串中。"
        }
        if kind.isOfficialHost(url) {
            return "官方地址需要 API Key。Key 只保存在本机钥匙串中，不会写入数据库。"
        }
        return "兼容服务通常也需要 Key；如果局域网服务不需要鉴权，可以留空，或填写任意占位符。"
    }
}
