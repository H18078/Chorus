import SwiftUI

struct ComposerView: View {
    @Binding var text: String
    let isStreaming: Bool
    let onSend: () -> Void
    let onStop: () -> Void

    var body: some View {
        HStack(alignment: .bottom, spacing: 8) {
            TextField("发消息…", text: $text, axis: .vertical)
                .lineLimit(1...6)
                .textFieldStyle(.plain)
                .submitLabel(.send)
                .onSubmit {
                    guard !isStreaming else { return }
                    onSend()
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .frame(minHeight: 44)
                .chorusGlassSurface(cornerRadius: 22, interactive: true)
                .accessibilityLabel("消息输入框")

            actionButton
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
    }

    private var trimmedText: String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    @ViewBuilder
    private var actionButton: some View {
        if #available(iOS 26.0, *) {
            button
                .buttonStyle(.glassProminent)
        } else {
            button
                .buttonStyle(.borderedProminent)
        }
    }

    private var button: some View {
        Button {
            if isStreaming {
                onStop()
            } else {
                onSend()
            }
        } label: {
            Image(systemName: isStreaming ? "stop.fill" : "arrow.up")
                .font(.body.weight(.semibold))
                .frame(width: 44, height: 44)
        }
        .buttonBorderShape(.circle)
        .disabled(!isStreaming && trimmedText.isEmpty)
        .accessibilityLabel(isStreaming ? "停止生成" : "发送消息")
    }
}
