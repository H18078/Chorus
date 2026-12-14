import SwiftData
import SwiftUI

struct ChatView: View {
    let conversation: Conversation

    @State private var viewModel: ChatViewModel
    @State private var draft = ""
    @State private var isShowingChatSettings = false
    @State private var isShowingProviderSettings = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    private static let bottomAnchor = "chat-bottom"

    init(conversation: Conversation, modelContext: ModelContext) {
        self.conversation = conversation
        _viewModel = State(initialValue: ChatViewModel(conversation: conversation, modelContext: modelContext))
    }

    var body: some View {
        Group {
            if viewModel.messages.isEmpty {
                emptyState
            } else {
                messageList
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            ComposerView(
                text: $draft,
                isStreaming: viewModel.isStreaming,
                onSend: send,
                onStop: { viewModel.stop() }
            )
        }
        .navigationTitle(conversation.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    isShowingChatSettings = true
                } label: {
                    Label("对话设置", systemImage: "slider.horizontal.3")
                }
            }
        }
        .sheet(isPresented: $isShowingChatSettings) {
            ChatSettingsView(conversation: conversation)
        }
        .sheet(isPresented: $isShowingProviderSettings) {
            SettingsView()
        }
        .alert(
            "操作未完成",
            isPresented: Binding(
                get: { viewModel.errorMessage != nil },
                set: { isPresented in
                    if !isPresented { viewModel.clearError() }
                }
            )
        ) {
            Button("好", role: .cancel) {}
        } message: {
            Text(viewModel.errorMessage ?? "未知错误")
        }
        .task {
            viewModel.recoverInterruptedStreamsIfNeeded()
        }
        .onDisappear {
            viewModel.stop()
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .background {
                viewModel.stop()
            }
        }
    }

    private var messageList: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 16) {
                    ForEach(viewModel.messages, id: \.id) { message in
                        MessageRow(message: message, onRetry: retryAction(for: message))
                            .id(message.id)
                    }

                    Color.clear
                        .frame(height: 1)
                        .id(Self.bottomAnchor)
                }
                .padding(.horizontal, 16)
                .padding(.top, 16)
                .padding(.bottom, 8)
            }
            .defaultScrollAnchor(.bottom)
            .scrollDismissesKeyboard(.interactively)
            .onAppear {
                scrollToBottom(proxy, animated: false)
            }
            .onChange(of: viewModel.messages.count) { _, _ in
                scrollToBottom(proxy, animated: !reduceMotion)
            }
            .onChange(of: viewModel.messages.last?.content) { _, _ in
                scrollToBottom(proxy, animated: false)
            }
        }
    }

    private var emptyState: some View {
        ContentUnavailableView {
            Label("开始新对话", systemImage: "bubble.left.and.text.bubble.right")
        } description: {
            if let provider = viewModel.providerName {
                Text("当前服务商：\(provider)。消息会保存在本机。")
            } else {
                Text("先添加一个模型服务商，再开始聊天。")
            }
        } actions: {
            if viewModel.providerName == nil {
                Button("配置服务商") {
                    isShowingProviderSettings = true
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func retryAction(for message: ChatMessage) -> (() -> Void)? {
        guard
            message.id == viewModel.messages.last?.id,
            viewModel.canRetry
        else {
            return nil
        }
        return { viewModel.retryLastResponse() }
    }

    private func send() {
        let text = draft
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        if viewModel.send(text) {
            draft = ""
        }
    }

    private func scrollToBottom(_ proxy: ScrollViewProxy, animated: Bool) {
        if animated, !reduceMotion {
            withAnimation(.easeOut(duration: 0.2)) {
                proxy.scrollTo(Self.bottomAnchor, anchor: .bottom)
            }
        } else {
            proxy.scrollTo(Self.bottomAnchor, anchor: .bottom)
        }
    }
}
