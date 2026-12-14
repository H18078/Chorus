import SwiftUI

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    NavigationLink {
                        ProviderListView()
                    } label: {
                        Label("模型服务商", systemImage: "server.rack")
                    }
                } header: {
                    Text("推理")
                } footer: {
                    Text("添加 OpenAI、Anthropic 或兼容服务，填写自己的 API 地址与 Key。")
                }

                Section("隐私") {
                    Text("对话和消息保存在本机 SwiftData 数据库中。API Key 只保存在本机钥匙串中，不会写入对话或日志。")
                    Text("请求会直接发送到你配置的服务商，不经过 Chorus 的中转。")
                }

                Section("关于") {
                    LabeledContent("应用", value: "Chorus")
                    LabeledContent("版本", value: appVersion)
                }
            }
            .navigationTitle("设置")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                }
            }
        }
        .presentationDragIndicator(.visible)
    }

    private var appVersion: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(version) (\(build))"
    }
}
