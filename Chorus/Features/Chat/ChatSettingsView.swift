import SwiftData
import SwiftUI

struct ChatSettingsView: View {
    let conversation: Conversation

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \ProviderAccount.createdAt)
    private var providers: [ProviderAccount]

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    if providers.isEmpty {
                        Label("还没有服务商", systemImage: "exclamationmark.circle")
                            .foregroundStyle(.secondary)

                        NavigationLink {
                            ProviderListView()
                        } label: {
                            Label("添加服务商", systemImage: "plus")
                        }
                    } else {
                        Picker("服务商", selection: providerBinding) {
                            Text("跟随默认").tag(UUID?.none)
                            ForEach(providers, id: \.id) { provider in
                                Text(provider.name).tag(Optional(provider.id))
                            }
                        }

                        if let defaultProvider {
                            Text("默认服务商：\(defaultProvider.name)")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }

                        TextField("模型名称", text: modelBinding)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .submitLabel(.done)
                            .onSubmit { try? modelContext.save() }
                    }
                } header: {
                    Text("模型服务")
                } footer: {
                    if providers.isEmpty {
                        Text("添加服务商后即可开始聊天。")
                    } else {
                        Text("模型留空时使用服务商配置的模型；切换服务商会清除这里的模型覆盖。")
                    }
                }

                if !providers.isEmpty {
                    Section {
                        NavigationLink {
                            ProviderListView()
                        } label: {
                            Label("管理服务商", systemImage: "server.rack")
                        }
                    }
                }
            }
            .navigationTitle("对话设置")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                }
            }
            .onDisappear {
                try? modelContext.save()
            }
        }
    }

    private var defaultProvider: ProviderAccount? {
        providers.first(where: \.isDefault) ?? providers.first
    }

    private var providerBinding: Binding<UUID?> {
        Binding(
            get: { conversation.providerID },
            set: { newValue in
                guard conversation.providerID != newValue else { return }
                conversation.providerID = newValue
                conversation.modelOverride = nil
                conversation.updatedAt = .now
                try? modelContext.save()
            }
        )
    }

    private var modelBinding: Binding<String> {
        Binding(
            get: { conversation.modelOverride ?? "" },
            set: { newValue in
                let trimmed = newValue.trimmingCharacters(in: .whitespacesAndNewlines)
                conversation.modelOverride = trimmed.isEmpty ? nil : trimmed
            }
        )
    }
}
