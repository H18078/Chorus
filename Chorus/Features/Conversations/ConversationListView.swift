import SwiftData
import SwiftUI

struct ConversationListView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Conversation.updatedAt, order: .reverse)
    private var conversations: [Conversation]
    @Query(sort: \ProviderAccount.createdAt)
    private var providers: [ProviderAccount]

    @State private var navigationPath = NavigationPath()
    @State private var isShowingSettings = false

    var body: some View {
        NavigationStack(path: $navigationPath) {
            Group {
                if conversations.isEmpty {
                    emptyState
                } else {
                    conversationList
                }
            }
            .navigationTitle("对话")
            .navigationDestination(for: Conversation.self) { conversation in
                ChatView(conversation: conversation, modelContext: modelContext)
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        isShowingSettings = true
                    } label: {
                        Label("设置", systemImage: "gearshape")
                    }
                }

                if !conversations.isEmpty {
                    ToolbarItem(placement: .topBarTrailing) {
                        EditButton()
                    }
                }

                ToolbarItem(placement: .topBarTrailing) {
                    Button(action: createConversation) {
                        Label("新对话", systemImage: "square.and.pencil")
                    }
                }
            }
            .sheet(isPresented: $isShowingSettings) {
                SettingsView()
            }
        }
    }

    private var conversationList: some View {
        List {
            ForEach(conversations, id: \.id) { conversation in
                NavigationLink(value: conversation) {
                    ConversationRow(conversation: conversation)
                }
            }
            .onDelete(perform: deleteConversations)
        }
        .listStyle(.insetGrouped)
    }

    private var emptyState: some View {
        ContentUnavailableView {
            Label("还没有对话", systemImage: "bubble.left.and.bubble.right")
        } description: {
            Text("开始一段新对话。消息与 API Key 都只保存在这台设备上。")
        } actions: {
            Button(action: createConversation) {
                Label("新建对话", systemImage: "square.and.pencil")
            }
            .buttonStyle(.borderedProminent)
        }
    }

    private var defaultProvider: ProviderAccount? {
        providers.first(where: \.isDefault) ?? providers.first
    }

    private func createConversation() {
        let conversation = Conversation(providerID: defaultProvider?.id)
        modelContext.insert(conversation)
        try? modelContext.save()
        navigationPath.append(conversation)
    }

    private func deleteConversations(at offsets: IndexSet) {
        let targets = offsets.map { conversations[$0] }
        for conversation in targets {
            modelContext.delete(conversation)
        }
        try? modelContext.save()
    }
}
