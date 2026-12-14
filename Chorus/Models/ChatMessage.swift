import Foundation
import SwiftData

enum MessageRole: String, Codable, Sendable {
    case user
    case assistant
}

enum MessageStatus: String, Codable, Sendable {
    case complete
    case streaming
    case stopped
    case failed
}

@Model
final class ChatMessage {
    @Attribute(.unique) var id: UUID
    var roleRaw: String
    var content: String
    var createdAt: Date
    /// Monotonic position inside the owning conversation.
    var sequence: Int
    var statusRaw: String
    var errorDescription: String?
    /// The model that produced (or is producing) an assistant message.
    var modelName: String?
    var conversation: Conversation?

    init(
        role: MessageRole,
        content: String = "",
        sequence: Int,
        status: MessageStatus = .complete,
        modelName: String? = nil,
        errorDescription: String? = nil
    ) {
        self.id = UUID()
        self.roleRaw = role.rawValue
        self.content = content
        self.createdAt = .now
        self.sequence = sequence
        self.statusRaw = status.rawValue
        self.errorDescription = errorDescription
        self.modelName = modelName
        self.conversation = nil
    }

    var role: MessageRole {
        get { MessageRole(rawValue: roleRaw) ?? .assistant }
        set { roleRaw = newValue.rawValue }
    }

    var status: MessageStatus {
        get { MessageStatus(rawValue: statusRaw) ?? .complete }
        set { statusRaw = newValue.rawValue }
    }

    var isFailed: Bool { status == .failed }
    var isStreaming: Bool { status == .streaming }
}
