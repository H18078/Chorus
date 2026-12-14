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
    @State private var editMode: EditMode = .inactive
    @State private var selectedIDs: Set<UUID> = []
    @State private var pendingDeletionIDs: Set<UUID> = []
    @State private var conversationToEdit: Conversation?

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
                if !editMode.isEditing {
                    ToolbarItem(placement: .topBarLeading) {
                        Button {
                            isShowingSettings = true
                        } label: {
                            Label("设置", systemImage: "gearshape")
                        }
                    }
                }

                if editMode.isEditing {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("完成") {
                            finishSelection()
                        }
                    }
                } else if !conversations.isEmpty {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("选择") {
                            beginSelection()
                        }
                    }
                }

                if !editMode.isEditing {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button(action: createConversation) {
                            Label("新对话", systemImage: "square.and.pencil")
                        }
                    }
                }

                if editMode.isEditing {
                    ToolbarItemGroup(placement: .bottomBar) {
                        Button(allSelected ? "取消全选" : "全选") {
                            toggleSelectAll()
                        }

                        Spacer()

                        Button(role: .destructive) {
                            requestDeletion(of: selectedIDs)
                        } label: {
                            Label("删除", systemImage: "trash")
                        }
                        .disabled(selectedIDs.isEmpty)
                        .accessibilityLabel("删除所选对话")
                        .accessibilityValue(selectionSummary)
                    }
                }
            }
            .sheet(item: $conversationToEdit) { conversation in
                ConversationEditorView(conversation: conversation)
            }
            .onChange(of: conversations.count) { _, _ in
                normalizeSelection()
            }
        }
        .sheet(isPresented: $isShowingSettings) {
            SettingsView()
        }
        .confirmationDialog(
            deleteConfirmationTitle,
            isPresented: deleteConfirmationBinding,
            titleVisibility: .visible
        ) {
            Button("删除", role: .destructive) {
                deletePendingConversations()
            }

            Button("取消", role: .cancel) {
                pendingDeletionIDs.removeAll()
            }
        } message: {
            Text(deleteConfirmationMessage)
        }
    }

    private var conversationList: some View {
        List(selection: $selectedIDs) {
            ForEach(conversations, id: \.id) { conversation in
                if editMode.isEditing {
                    ConversationRow(conversation: conversation)
                        .tag(conversation.id)
                } else {
                    browseRow(for: conversation)
                }
            }
        }
        .listStyle(.insetGrouped)
        .environment(\.editMode, $editMode)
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

    @ViewBuilder
    private func browseRow(for conversation: Conversation) -> some View {
        NavigationLink(value: conversation) {
            ConversationRow(conversation: conversation)
        }
        .contextMenu {
            Button {
                editConversation(conversation)
            } label: {
                Label("编辑会话", systemImage: "pencil")
            }

            Button {
                beginSelection(selecting: [conversation.id])
            } label: {
                Label("选择", systemImage: "checkmark.circle")
            }

            Divider()

            Button(role: .destructive) {
                requestDeletion(of: [conversation.id])
            } label: {
                Label("删除", systemImage: "trash")
            }
        }
        .swipeActions(edge: .leading, allowsFullSwipe: false) {
            Button {
                editConversation(conversation)
            } label: {
                Label("编辑", systemImage: "pencil")
            }
        }
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            Button(role: .destructive) {
                requestDeletion(of: [conversation.id])
            } label: {
                Label("删除", systemImage: "trash")
            }
        }
    }

    private var defaultProvider: ProviderAccount? {
        providers.first(where: \.isDefault) ?? providers.first
    }

    private var allSelected: Bool {
        !conversations.isEmpty && selectedIDs.count == conversations.count
    }

    private var selectionSummary: String {
        selectedIDs.isEmpty ? "未选择对话" : "已选择 \(selectedIDs.count) 个对话"
    }

    private var deleteConfirmationBinding: Binding<Bool> {
        Binding(
            get: { !pendingDeletionIDs.isEmpty },
            set: { isPresented in
                if !isPresented {
                    pendingDeletionIDs.removeAll()
                }
            }
        )
    }

    private var deleteConfirmationTitle: String {
        pendingDeletionIDs.count == 1
            ? "删除对话？"
            : "删除 \(pendingDeletionIDs.count) 个对话？"
    }

    private var deleteConfirmationMessage: String {
        pendingDeletionIDs.count == 1
            ? "这个对话及其中的消息会被删除，此操作不可撤销。"
            : "所选对话及其中的消息会被删除，此操作不可撤销。"
    }

    private func createConversation() {
        let conversation = Conversation(providerID: defaultProvider?.id)
        modelContext.insert(conversation)
        try? modelContext.save()
        navigationPath.append(conversation)
    }

    private func beginSelection(selecting ids: Set<UUID> = []) {
        guard !conversations.isEmpty else { return }
        selectedIDs = ids
        editMode = .active
    }

    private func finishSelection() {
        editMode = .inactive
        selectedIDs.removeAll()
    }

    private func toggleSelectAll() {
        if allSelected {
            selectedIDs.removeAll()
        } else {
            selectedIDs = Set(conversations.map(\.id))
        }
    }

    private func editConversation(_ conversation: Conversation) {
        conversationToEdit = conversation
    }

    private func requestDeletion(of ids: Set<UUID>) {
        guard !ids.isEmpty else { return }
        pendingDeletionIDs = ids
    }

    private func deletePendingConversations() {
        let targets = conversations.filter { pendingDeletionIDs.contains($0.id) }
        pendingDeletionIDs.removeAll()

        guard !targets.isEmpty else { return }

        for conversation in targets {
            modelContext.delete(conversation)
        }
        try? modelContext.save()
        finishSelection()
    }

    private func normalizeSelection() {
        selectedIDs.formIntersection(Set(conversations.map(\.id)))

        if conversations.isEmpty {
            finishSelection()
        }
    }
}
