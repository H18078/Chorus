import Foundation

/// The inference vendors Chorus can talk to directly.
enum ProviderKind: String, CaseIterable, Identifiable, Codable, Hashable, Sendable {
    case openAI
    case anthropic

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .openAI:
            "OpenAI"
        case .anthropic:
            "Anthropic"
        }
    }

    var symbolName: String {
        switch self {
        case .openAI:
            "sparkles"
        case .anthropic:
            "text.bubble"
        }
    }

    /// A sensible starting point. Every field stays editable for proxies and compatible services.
    var defaultBaseURL: String {
        switch self {
        case .openAI:
            "https://api.openai.com/v1/"
        case .anthropic:
            "https://api.anthropic.com"
        }
    }

    var defaultModel: String {
        switch self {
        case .openAI:
            "gpt-4o-mini"
        case .anthropic:
            "claude-sonnet-4-5"
        }
    }

    var baseURLHelp: String {
        switch self {
        case .openAI:
            "兼容 OpenAI 的服务请填写完整基础地址，通常以 /v1 结尾。应用会请求 chat/completions 或 responses。"
        case .anthropic:
            "填写 Anthropic 服务的根地址，不要包含 /v1。应用会自动请求 v1/messages。"
        }
    }

    func isOfficialHost(_ url: URL) -> Bool {
        switch self {
        case .openAI:
            url.host?.lowercased() == "api.openai.com"
        case .anthropic:
            url.host?.lowercased() == "api.anthropic.com"
        }
    }

    /// Official OpenAI endpoints live under `/v1`; forgive a bare host for the convenience of custom entries.
    func resolvedBaseURL(_ url: URL) -> URL {
        guard self == .openAI, isOfficialHost(url), url.path.isEmpty else {
            return url
        }
        return url.appendingPathComponent("v1")
    }
}

/// The two request shapes supported by `OpenAILanguageModel`.
enum OpenAIAPIVariant: String, CaseIterable, Identifiable, Codable, Hashable, Sendable {
    case chatCompletions
    case responses

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .chatCompletions:
            "Chat Completions"
        case .responses:
            "Responses"
        }
    }
}
