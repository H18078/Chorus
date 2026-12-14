import SwiftUI

struct ConversationRow: View {
    let conversation: Conversation
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 4) {
                    title
                    timestamp
                }
            } else {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    title
                    Spacer(minLength: 8)
                    timestamp
                }
            }

            Text(preview)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 2)
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }

    private var title: some View {
        Text(conversation.title)
            .font(.headline)
            .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
    }

    private var timestamp: some View {
        Text(conversation.updatedAt, style: .relative)
            .font(.caption)
            .foregroundStyle(.secondary)
    }

    private var preview: String {
        guard let message = conversation.lastMessage else {
            return "还没有消息"
        }

        switch message.status {
        case .failed:
            return "发送失败"
        case .streaming:
            return message.content.isEmpty ? "正在回复…" : message.content
        case .complete, .stopped:
            if message.content.isEmpty {
                return message.role == .assistant ? "暂无回复" : "空消息"
            }
            return message.content
        }
    }
}
