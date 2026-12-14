import SwiftUI

struct ConversationRow: View {
    let conversation: Conversation

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline) {
                Text(conversation.title)
                    .font(.headline)
                    .lineLimit(1)

                Spacer(minLength: 8)

                Text(conversation.updatedAt, style: .relative)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Text(preview)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .lineLimit(2)
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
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
