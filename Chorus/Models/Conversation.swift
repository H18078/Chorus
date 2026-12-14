import Foundation
import SwiftData

@Model
final class Conversation {
    @Attribute(.unique) var id: UUID
    var title: String
    var createdAt: Date
    var updatedAt: Date
    /// `nil` follows the current default provider.
    var providerID: UUID?
    /// `nil` uses the provider's configured model.
    var modelOverride: String?

    @Relationship(deleteRule: .cascade, inverse: \ChatMessage.conversation)
    var messages: [ChatMessage]

    init(
        title: String = "新对话",
        providerID: UUID? = nil,
        modelOverride: String? = nil
    ) {
        self.id = UUID()
        self.title = title
        self.createdAt = .now
        self.updatedAt = .now
        self.providerID = providerID
        self.modelOverride = modelOverride
        self.messages = []
    }

    var sortedMessages: [ChatMessage] {
        messages.sorted {
            if $0.sequence != $1.sequence {
                return $0.sequence < $1.sequence
            }
            return $0.createdAt < $1.createdAt
        }
    }

    var lastMessage: ChatMessage? {
        sortedMessages.last
    }

    var nextSequence: Int {
        (messages.map(\.sequence).max() ?? -1) + 1
    }
}
