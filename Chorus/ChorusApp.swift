import SwiftUI

@main
struct ChorusApp: App {
    var body: some Scene {
        WindowGroup {
            ConversationListView()
        }
        .modelContainer(for: [Conversation.self, ChatMessage.self, ProviderAccount.self])
    }
}
