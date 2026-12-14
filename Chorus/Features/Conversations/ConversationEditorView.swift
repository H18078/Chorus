import SwiftData
import SwiftUI

struct ConversationEditorView: View {
    let conversation: Conversation

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @State private var title: String

    init(conversation: Conversation) {
        self.conversation = conversation
        _title = State(initialValue: conversation.title)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("会话标题", text: $title)
                        .textInputAutocapitalization(.sentences)
                        .submitLabel(.done)
                        .onSubmit { save() }
                } footer: {
                    Text("标题会显示在对话列表和聊天页顶部。")
                }
            }
            .navigationTitle("编辑会话")
            .navigationBarTitleDisplayMode(.inline)
            .scrollDismissesKeyboard(.interactively)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") {
                        dismiss()
                    }
                }

                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        save()
                    }
                    .disabled(trimmedTitle.isEmpty)
                }
            }
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
        }
    }

    private var trimmedTitle: String {
        title.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func save() {
        let newTitle = trimmedTitle
        guard !newTitle.isEmpty else { return }

        conversation.title = newTitle
        try? modelContext.save()
        dismiss()
    }
}
