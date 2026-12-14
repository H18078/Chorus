import SwiftUI

struct ModelPickerView: View {
    let models: [RemoteModel]
    let selectedID: String
    let onSelect: (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var searchText = ""

    private var filteredModels: [RemoteModel] {
        guard !searchText.isEmpty else { return models }
        return models.filter { model in
            model.id.localizedCaseInsensitiveContains(searchText)
                || model.displayName.localizedCaseInsensitiveContains(searchText)
        }
    }

    var body: some View {
        NavigationStack {
            List {
                ForEach(filteredModels) { model in
                    Button {
                        onSelect(model.id)
                        dismiss()
                    } label: {
                        HStack(spacing: 12) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(model.displayName)
                                    .foregroundStyle(.primary)
                                if model.displayName != model.id {
                                    Text(model.id)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }

                            Spacer(minLength: 0)

                            if model.id == selectedID {
                                Image(systemName: "checkmark")
                                    .foregroundStyle(.tint)
                                    .accessibilityHidden(true)
                            }
                        }
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(model.id == selectedID ? .isSelected : [])
                }
            }
            .overlay {
                if filteredModels.isEmpty {
                    ContentUnavailableView(
                        "没有可用模型",
                        systemImage: "questionmark.circle",
                        description: Text("请检查服务地址和 API Key，或返回后手动填写模型名称。")
                    )
                }
            }
            .navigationTitle("选择模型")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $searchText, prompt: "搜索模型")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}
