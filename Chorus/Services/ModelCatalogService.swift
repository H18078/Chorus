import Foundation

struct RemoteModel: Identifiable, Hashable, Sendable {
    let id: String
    let displayName: String
}

enum ModelCatalogError: LocalizedError {
    case missingAPIKey
    case invalidURL
    case http(status: Int, message: String?)
    case empty
    case invalidResponse

    var errorDescription: String? {
        switch self {
        case .missingAPIKey:
            "请先填写 API Key，再获取模型列表。"
        case .invalidURL:
            "基础地址无效，无法请求模型列表。"
        case .http(let status, let message):
            if let message, !message.isEmpty {
                "获取模型失败（HTTP \(status)）：\(message)"
            } else {
                "获取模型失败（HTTP \(status)）。"
            }
        case .empty:
            "服务返回了空的模型列表，请检查基础地址或手动填写模型名称。"
        case .invalidResponse:
            "服务返回的模型列表格式无法识别，请手动填写模型名称。"
        }
    }
}

/// Model discovery is a plain HTTP call: AnyLanguageModel intentionally does not own a catalog.
enum ModelCatalogService {
    static func fetchModels(
        kind: ProviderKind,
        baseURL: String,
        apiKey: String?
    ) async throws -> [RemoteModel] {
        guard let parsedBase = LanguageModelFactory.normalizedURL(baseURL) else {
            throw ModelCatalogError.invalidURL
        }
        let base = kind.resolvedBaseURL(parsedBase)

        let key = apiKey?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if kind.isOfficialHost(base), key.isEmpty {
            throw ModelCatalogError.missingAPIKey
        }

        switch kind {
        case .openAI:
            return try await fetchOpenAIModels(baseURL: base, apiKey: key)
        case .anthropic:
            return try await fetchAnthropicModels(
                baseURL: anthropicCatalogBase(base),
                apiKey: key
            )
        }
    }

    /// Anthropic's API lives under `/v1`. Accept a base URL with or without that suffix.
    private static func anthropicCatalogBase(_ url: URL) -> URL {
        guard var components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
            return url
        }
        var path = components.percentEncodedPath
        while path.count > 1, path.hasSuffix("/") {
            path.removeLast()
        }
        if path.hasSuffix("/v1") {
            path.removeLast(3)
        }
        if path == "/" {
            path = ""
        }
        components.percentEncodedPath = path
        return components.url ?? url
    }

    private static func fetchOpenAIModels(baseURL: URL, apiKey: String) async throws -> [RemoteModel] {
        var request = URLRequest(url: baseURL.appendingPathComponent("models"))
        request.httpMethod = "GET"
        request.timeoutInterval = 20
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if !apiKey.isEmpty {
            request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        }

        let data = try await perform(request)
        guard let payload = try? JSONDecoder().decode(OpenAIModelsPayload.self, from: data) else {
            throw ModelCatalogError.invalidResponse
        }
        let models = payload.data.compactMap { item -> RemoteModel? in
            guard let id = item.id, !id.isEmpty else { return nil }
            let candidate = item.displayName ?? item.name
            let display = candidate.flatMap { $0.isEmpty ? nil : $0 } ?? id
            return RemoteModel(id: id, displayName: display)
        }
        return sortedUnique(models)
    }

    private static func fetchAnthropicModels(baseURL: URL, apiKey: String) async throws -> [RemoteModel] {
        var collected: [RemoteModel] = []
        var afterID: String?

        for _ in 0..<5 {
            var components = URLComponents(
                url: baseURL.appendingPathComponent("v1/models"),
                resolvingAgainstBaseURL: false
            )
            var queryItems = [URLQueryItem(name: "limit", value: "1000")]
            if let afterID {
                queryItems.append(URLQueryItem(name: "after_id", value: afterID))
            }
            components?.queryItems = queryItems
            guard let url = components?.url else {
                throw ModelCatalogError.invalidURL
            }

            var request = URLRequest(url: url)
            request.httpMethod = "GET"
            request.timeoutInterval = 20
            request.cachePolicy = .reloadIgnoringLocalCacheData
            request.setValue("application/json", forHTTPHeaderField: "Accept")
            request.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
            if !apiKey.isEmpty {
                request.setValue(apiKey, forHTTPHeaderField: "x-api-key")
            }

            let data = try await perform(request)
            guard let payload = try? JSONDecoder().decode(AnthropicModelsPayload.self, from: data) else {
                throw ModelCatalogError.invalidResponse
            }

            collected.append(contentsOf: payload.data.compactMap { item in
                guard let id = item.id, !id.isEmpty else { return nil }
                let display = item.displayName.flatMap { $0.isEmpty ? nil : $0 } ?? id
                return RemoteModel(id: id, displayName: display)
            })

            guard payload.hasMore == true, let lastID = payload.lastID, !lastID.isEmpty else {
                break
            }
            afterID = lastID
        }

        return sortedUnique(collected)
    }

    private static func perform(_ request: URLRequest) async throws -> Data {
        let (data, response) = try await URLSession.shared.data(for: request)

        guard let http = response as? HTTPURLResponse else {
            throw ModelCatalogError.invalidResponse
        }
        guard (200..<300).contains(http.statusCode) else {
            let envelope = try? JSONDecoder().decode(ErrorEnvelope.self, from: data)
            throw ModelCatalogError.http(
                status: http.statusCode,
                message: envelope?.error?.message ?? envelope?.message
            )
        }
        return data
    }

    private static func sortedUnique(_ models: [RemoteModel]) -> [RemoteModel] {
        var seen = Set<String>()
        let unique = models.filter { seen.insert($0.id).inserted }
        return unique.sorted {
            $0.displayName.localizedStandardCompare($1.displayName) == .orderedAscending
        }
    }
}

private struct OpenAIModelsPayload: Decodable {
    let data: [OpenAIModelItem]
}

private struct OpenAIModelItem: Decodable {
    let id: String?
    let name: String?
    let displayName: String?

    enum CodingKeys: String, CodingKey {
        case id
        case name
        case displayName = "display_name"
    }
}

private struct AnthropicModelsPayload: Decodable {
    let data: [AnthropicModelItem]
    let hasMore: Bool?
    let lastID: String?

    enum CodingKeys: String, CodingKey {
        case data
        case hasMore = "has_more"
        case lastID = "last_id"
    }
}

private struct AnthropicModelItem: Decodable {
    let id: String?
    let displayName: String?

    enum CodingKeys: String, CodingKey {
        case id
        case displayName = "display_name"
    }
}

private struct ErrorEnvelope: Decodable {
    struct APIError: Decodable {
        let message: String?
    }

    let error: APIError?
    let message: String?
}
