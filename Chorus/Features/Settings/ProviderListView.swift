import SwiftData
import SwiftUI

struct ProviderListView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \ProviderAccount.createdAt)
    private var providers: [ProviderAccount]

    @State private var isAddingProvider = false

    var body: some View {
        Group {
            if providers.isEmpty {
                ContentUnavailableView {
                    Label("还没有服务商", systemImage: "server.rack")
                } description: {
                    Text("添加 OpenAI、Anthropic 或兼容服务，填写自己的 API 地址和 Key。")
                } actions: {
                    Button("添加服务商") {
                        isAddingProvider = true
                    }
                    .buttonStyle(.borderedProminent)
                }
            } else {
                List {
                    ForEach(providers, id: \.id) { provider in
                        NavigationLink {
                            ProviderEditorView(provider: provider)
                        } label: {
                            ProviderRow(provider: provider)
                        }
                    }
                    .onDelete(perform: deleteProviders)
                }
                .listStyle(.insetGrouped)
            }
        }
        .navigationTitle("模型服务商")
        .toolbar {
            if !providers.isEmpty {
                ToolbarItem(placement: .primaryAction) {
                    EditButton()
                }
            }

            ToolbarItem(placement: .primaryAction) {
                Button {
                    isAddingProvider = true
                } label: {
                    Label("添加服务商", systemImage: "plus")
                }
            }
        }
        .sheet(isPresented: $isAddingProvider) {
            NavigationStack {
                ProviderEditorView(provider: nil)
            }
        }
    }

    private func deleteProviders(at offsets: IndexSet) {
        for index in offsets {
            let provider = providers[index]
            try? KeychainStore.delete(for: provider.id)
            modelContext.delete(provider)
        }
        try? modelContext.save()
    }
}

private struct ProviderRow: View {
    let provider: ProviderAccount
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            Image(systemName: provider.kind.symbolName)
                .font(.title3)
                .foregroundStyle(.tint)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Text(provider.name)
                        .font(.headline)
                    if provider.isDefault {
                        Text("默认")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                Text(provider.subtitle)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                Text(provider.baseURL)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
                    .truncationMode(.middle)
            }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }
}
