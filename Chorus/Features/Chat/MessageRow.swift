import SwiftUI

struct MessageRow: View {
    let message: ChatMessage
    let onRetry: (() -> Void)?

    var body: some View {
        VStack(alignment: message.role == .user ? .trailing : .leading, spacing: 8) {
            content

            if message.status == .failed {
                failureView
            } else if message.status == .stopped {
                stoppedView
            }

            if message.role == .assistant, let model = message.modelName, !model.isEmpty {
                Text(model)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: message.role == .user ? .trailing : .leading)
        .padding(.vertical, 4)
    }

    @ViewBuilder
    private var content: some View {
        if message.role == .user {
            Text(message.content)
                .font(.body)
                .textSelection(.enabled)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(.quaternary, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                .frame(maxWidth: 336, alignment: .trailing)
        } else if message.content.isEmpty {
            if message.status == .streaming {
                HStack(spacing: 8) {
                    ProgressView()
                        .controlSize(.small)
                        .accessibilityLabel("正在生成回复")
                    Text("正在思考…")
                        .foregroundStyle(.secondary)
                }
            } else if message.status != .failed {
                Text("暂无回复")
                    .foregroundStyle(.secondary)
            }
        } else {
            VStack(alignment: .leading, spacing: 4) {
                MarkdownText(content: message.content)

                if message.status == .streaming {
                    ProgressView()
                        .controlSize(.small)
                        .accessibilityLabel("正在生成回复")
                }
            }
        }
    }

    private var failureView: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("回复失败", systemImage: "exclamationmark.triangle")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.red)

            if let description = message.errorDescription, !description.isEmpty {
                Text(description)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if let onRetry {
                retryButton(title: "重试", action: onRetry)
            }
        }
    }

    private var stoppedView: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("已停止生成", systemImage: "stop.circle")
                .font(.caption)
                .foregroundStyle(.secondary)

            if let onRetry {
                retryButton(title: "重新生成", action: onRetry)
            }
        }
    }

    private func retryButton(title: LocalizedStringKey, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: "arrow.clockwise")
        }
        .buttonStyle(.bordered)
        .frame(minWidth: 44, minHeight: 44)
    }
}
