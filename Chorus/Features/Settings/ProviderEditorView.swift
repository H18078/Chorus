import SwiftData
import SwiftUI

struct ProviderEditorView: View {
    let provider: ProviderAccount?

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \ProviderAccount.createdAt)
    private var providers: [ProviderAccount]

    @State private var name = ""
    @State private var kind: ProviderKind = .openAI
    @State private var baseURL = ""
    @State private var model = ""
    @State private var openAIVariant: OpenAIAPIVariant = .chatCompletions
    @State private var apiKey = ""
    @State private var isDefault = false
    @State private var hasStoredKey = false
    @State private var shouldDeleteStoredKey = false
    @State private var isLoaded = false
    @State private var isFetchingModels = false
    @State private var modelOptions: [RemoteModel] = []
    @State private var isShowingModelPicker = false
    @State private var errorMessage: String?

    private var isEditing: Bool { provider != nil }

    var body: some View {
        Form {
            Section("基本信息") {
                TextField("名称", text: $name)

                Picker("服务商类型", selection: $kind) {
                    ForEach(ProviderKind.allCases) { kind in
                        Text(kind.displayName).tag(kind)
                    }
                }
            }

            Section {
                TextField("基础地址", text: $baseURL)
                    .keyboardType(.URL)
                    .textContentType(.URL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()

                if kind == .openAI {
                    Picker("接口类型", selection: $openAIVariant) {
                        ForEach(OpenAIAPIVariant.allCases) { variant in
                            Text(variant.displayName).tag(variant)
                        }
                    }
                }
            } header: {
                Text("地址")
            } footer: {
                Text(kind.baseURLHelp)
            }

            Section {
                TextField("模型名称", text: $model)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()

                Button {
                    Task { await fetchModels() }
                } label: {
                    HStack(spacing: 8) {
                        if isFetchingModels {
                            ProgressView()
                                .controlSize(.small)
                        }
                        Text(isFetchingModels ? "正在获取模型…" : "获取可用模型")
                    }
                }
                .disabled(isFetchingModels)
            } header: {
                Text("模型")
            } footer: {
                Text("会使用当前地址和 API Key 请求厂商的模型列表；获取失败时也可以直接手动填写。")
            }

            Section {
                SecureField(hasStoredKey ? "已保存，留空保持不变" : "API Key", text: $apiKey)

                if hasStoredKey {
                    HStack {
                        Text("已保存到本机钥匙串")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Button("移除", role: .destructive) {
                            removeStoredKey()
                        }
                        .font(.footnote)
                        .frame(minWidth: 44, minHeight: 44)
                    }
                }
            } header: {
                Text("鉴权")
            } footer: {
                Text(ProviderValidator.keyHelp(kind: kind, baseURL: baseURL))
            }

            Section {
                Toggle("设为默认服务商", isOn: $isDefault)
            }
        }
        .navigationTitle(isEditing ? "编辑服务商" : "添加服务商")
        .navigationBarTitleDisplayMode(.inline)
        .scrollDismissesKeyboard(.interactively)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("取消") { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("保存") { save() }
            }
        }
        .sheet(isPresented: $isShowingModelPicker) {
            ModelPickerView(models: modelOptions, selectedID: model) { selectedID in
                model = selectedID
            }
        }
        .alert(
            "无法完成操作",
            isPresented: Binding(
                get: { errorMessage != nil },
                set: { isPresented in
                    if !isPresented { errorMessage = nil }
                }
            )
        ) {
            Button("好", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
        .onChange(of: kind) { oldKind, newKind in
            guard oldKind != newKind else { return }
            if name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || name == oldKind.displayName {
                name = newKind.displayName
            }
            if baseURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || baseURL == oldKind.defaultBaseURL {
                baseURL = newKind.defaultBaseURL
            }
            if model.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || model == oldKind.defaultModel {
                model = newKind.defaultModel
            }
        }
        .task {
            loadIfNeeded()
        }
    }

    private func loadIfNeeded() {
        guard !isLoaded else { return }
        isLoaded = true

        if let provider {
            name = provider.name
            kind = provider.kind
            baseURL = provider.baseURL
            model = provider.model
            openAIVariant = provider.openAIVariant
            isDefault = provider.isDefault
            hasStoredKey = KeychainStore.hasSecret(for: provider.id)
            shouldDeleteStoredKey = false
        } else {
            name = kind.displayName
            baseURL = kind.defaultBaseURL
            model = kind.defaultModel
            isDefault = providers.isEmpty
        }
    }

    private func fetchModels() async {
        guard !isFetchingModels else { return }
        isFetchingModels = true
        defer { isFetchingModels = false }

        var storedKey: String?
        if let provider {
            storedKey = try? KeychainStore.secret(for: provider.id)
        }
        let typedKey = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        let effectiveKey = typedKey.isEmpty ? storedKey : typedKey

        do {
            let models = try await ModelCatalogService.fetchModels(
                kind: kind,
                baseURL: baseURL,
                apiKey: effectiveKey
            )
            modelOptions = models
            isShowingModelPicker = true
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func removeStoredKey() {
        guard provider != nil else { return }
        shouldDeleteStoredKey = true
        hasStoredKey = false
        apiKey = ""
    }

    private func save() {
        var draft = ProviderDraft(kind: kind)
        draft.name = name
        draft.baseURL = baseURL
        draft.model = model
        draft.openAIVariant = openAIVariant
        draft.apiKey = apiKey
        draft.isDefault = isDefault
        draft.hasStoredKey = hasStoredKey

        do {
            let validated = try ProviderValidator.validate(draft)
            let targetID = provider?.id ?? UUID()

            if !validated.apiKey.isEmpty {
                try KeychainStore.save(validated.apiKey, for: targetID)
            } else if shouldDeleteStoredKey, let provider {
                try KeychainStore.delete(for: provider.id)
            }

            if validated.isDefault {
                for other in providers where other.id != targetID {
                    other.isDefault = false
                }
            }

            if let provider {
                provider.name = validated.name
                provider.kind = validated.kind
                provider.baseURL = validated.baseURL
                provider.model = validated.model
                provider.openAIVariant = validated.openAIVariant
                provider.isDefault = validated.isDefault
            } else {
                let account = ProviderAccount(
                    id: targetID,
                    name: validated.name,
                    kind: validated.kind,
                    baseURL: validated.baseURL,
                    model: validated.model,
                    openAIVariant: validated.openAIVariant,
                    isDefault: validated.isDefault
                )
                modelContext.insert(account)
            }

            try modelContext.save()
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
