import Foundation
import SwiftData

@Model
final class ProviderAccount {
    @Attribute(.unique) var id: UUID
    var name: String
    var kindRaw: String
    var baseURL: String
    var model: String
    var openAIVariantRaw: String
    var isDefault: Bool
    var createdAt: Date

    init(
        id: UUID = UUID(),
        name: String,
        kind: ProviderKind,
        baseURL: String,
        model: String,
        openAIVariant: OpenAIAPIVariant = .chatCompletions,
        isDefault: Bool = false
    ) {
        self.id = id
        self.name = name
        self.kindRaw = kind.rawValue
        self.baseURL = baseURL
        self.model = model
        self.openAIVariantRaw = openAIVariant.rawValue
        self.isDefault = isDefault
        self.createdAt = .now
    }

    var kind: ProviderKind {
        get { ProviderKind(rawValue: kindRaw) ?? .openAI }
        set { kindRaw = newValue.rawValue }
    }

    var openAIVariant: OpenAIAPIVariant {
        get { OpenAIAPIVariant(rawValue: openAIVariantRaw) ?? .chatCompletions }
        set { openAIVariantRaw = newValue.rawValue }
    }

    var subtitle: String {
        "\(kind.displayName) · \(model)"
    }
}
