# Chorus

[![Build IPA](https://github.com/H18078/Chorus/actions/workflows/build-ipa.yml/badge.svg)](https://github.com/H18078/Chorus/actions/workflows/build-ipa.yml)

一个使用 SwiftUI 与 [AnyLanguageModel](https://github.com/huggingface/AnyLanguageModel) 构建的原生 AI 聊天应用。

当前版本聚焦四件事：

- **流式响应**：AI 回复逐字出现，可随时停止，失败可重试。
- **对话持久化**：基于 SwiftData 保存多段对话、消息、服务商配置；重启后恢复，并会清理中断的流式状态。
- **BYOK + 自定义端点**：填入 OpenAI、Anthropic 或兼容厂商的 API 地址与 Key；支持自动拉取模型列表。
- **会话管理**：长按对话可编辑标题、进入选择模式或删除；选择模式下支持全选与批量删除。

界面全部使用系统原生 SwiftUI 组件、语义颜色、动态字体与 Liquid Glass（iOS 26+）；最低支持 iOS 18。

---

## 环境要求

| 项目 | 要求 |
|---|---|
| Xcode | **26.4 或更高**（AnyLanguageModel 1.5.0 使用 Swift tools 6.3） |
| iOS | 18.0+ |
| Swift | 5 语言模式（工程设置） |
| 依赖 | AnyLanguageModel 1.5.0，由 Xcode 自动解析 |

> 本工程的代码与 `project.pbxproj` 是在 Linux 环境中生成的。已通过 GitHub Actions 的 Xcode 26.6 编译（未签名 IPA）；**尚未在模拟器或真机上运行过**。首次打开工程时请按 Xcode 提示完成签名与依赖解析。

## 运行

1. 打开 `Chorus.xcodeproj`。
2. 在 target **Chorus → Signing & Capabilities** 中选择你的 Team，并把 Bundle Identifier 从占位的 `com.example.Chorus` 改成自己的。
3. 选择 iOS 18 以上的模拟器或真机，运行。
4. 首次启动没有服务商，点击右上角齿轮或空状态里的「配置服务商」。

Xcode 会自动解析 `https://github.com/huggingface/AnyLanguageModel`。如果解析失败，检查网络或 File → Packages → Reset Package Caches。

---

## 用 GitHub Actions 构建 IPA

仓库已公开，并配置 [Build IPA](https://github.com/H18078/Chorus/actions/workflows/build-ipa.yml)：

- 最新通过构建（含会话管理）：[run 49302295010](https://github.com/H18078/Chorus/actions/runs/49302295010)，commit `b87c12a`，耗时 15 分 22 秒，产物 2,450,241 字节；此前：[run 49212341082](https://github.com/H18078/Chorus/actions/runs/49212341082)，commit `1591993`；首次构建：[run 49205658586](https://github.com/H18078/Chorus/actions/runs/49205658586)；
- 推送到 `main` 且改动涉及 `Chorus/**`、`Chorus.xcodeproj/**` 或工作流本身时自动构建。若 macOS arm64 runner 长时间排队仍未获取到机器，可重跑或手动 **Run workflow**（本次会话管理构建即因 runner 容量问题改为手动触发后成功）；
- 也可以在 Actions 页面手动 **Run workflow**，选择 `Release` 或 `Debug`；
- runner 为 `macos-26` + Xcode 26.6，先关闭 AnyLanguageModel 宏指纹校验，再以 `CODE_SIGNING_ALLOWED=NO` 构建 `iphoneos`；
- 产物是 **未签名** 的 `Chorus-unsigned.ipa`，在对应 run 的 **Artifacts** 中下载，保留 14 天。

> 未签名 IPA 不能直接安装到普通 iPhone。可用 Sideloadly、AltStore 或自己的 Apple Developer 证书重签名后安装；如果要让 Actions 直接产出可安装/可上传 TestFlight 的 IPA，需要配置证书与 provisioning profile 的 Secrets，当前仓库没有这些私密材料。

---

## 配置服务商（BYOK）

路径：**齿轮 → 模型服务商 → 右上角 +**。

按顺序填写：

1. **厂商**：OpenAI / Anthropic。
2. **显示名称**：例如“公司网关”。
3. **基础地址**：厂商 API 的 base URL，只填到版本前缀，不要带 `/chat/completions`、`/messages` 这类具体资源路径。
4. **API Key**：仅保存在本机 Keychain。
5. **模型**：可直接手填，也可点「获取模型列表」从端点拉取。
6. **默认服务商**：打开后，新建对话会默认使用它。

### 端点规则

**OpenAI 及兼容厂商**

- 官方地址可填 `https://api.openai.com` 或 `https://api.openai.com/v1`；应用会自动补全官方地址的 `/v1`。
- 兼容厂商请填包含版本前缀的完整 base URL，例如 `https://your-gateway.example.com/v1`。
- 聊天请求会走 `<base>/chat/completions` 或 `<base>/responses`（由「接口风格」决定）。
- 模型列表走 `<base>/models`。
- 官方 OpenAI 必须填写 Key；自定义地址允许留空（例如本地代理）。

**Anthropic 及兼容厂商**

- 填根地址，例如 `https://api.anthropic.com`；应用会请求 `<base>/v1/messages`。
- 模型列表走 `<base>/v1/models`。
- 兼容地址如果只填到 `/v1`，应用会先去重再拼接，避免出现 `/v1/v1`。
- 官方 Anthropic 必须填写 Key；自定义地址允许留空。

### 自动获取模型

在服务商编辑页填写地址与 Key 后，点「获取模型列表」：

- OpenAI：`GET /models`
- Anthropic：`GET /v1/models`，会自动跟随分页

结果在搜索面板中展示，点选即写入模型字段。服务商支持临时不可达时，仍可手动输入模型名。

### 在对话中切换

- 对话内点导航栏的「对话设置」（滑杆图标）可：
  - 选择该对话使用的服务商（默认跟随全局默认服务商）；
  - 覆盖模型名（留空则使用服务商配置的模型）。
- 服务商与模型在**发送时决定**，流式过程中不会被中途切换影响。

---

## 功能说明

### 流式响应

- 使用 `LanguageModelSession.streamResponse(to:)` 获取增量快照，直接更新最后一条助手消息。
- 生成过程中显示进度指示与「停止」按钮；停止后保留已经生成的内容。
- 生成失败时在消息下方展示错误，并提供「重试」；重试只针对最后一条失败的助手消息。
- 流式更新期间每 24 个快照保存一次，降低频繁写库的开销。

### 持久化

SwiftData 模型：

- `Conversation`：标题、创建/更新时间、服务商与模型覆盖。
- `ChatMessage`：角色、内容、顺序、状态、实际模型名、错误信息。
- `ProviderAccount`：名称、厂商、地址、模型、OpenAI 接口风格、是否默认。

行为：

- 新建对话后自动选中默认服务商。
- 删除对话会级联删除消息。
- 若应用在流式生成中被系统终止，下次启动会把遗留的 `streaming` 消息标记为已停止，避免界面一直转圈。
- 删除服务商时会同时删除对应的 Keychain 条目。

### 会话管理

- 长按对话可「编辑会话」「选择」或「删除」；也可使用工具栏「选择」进入选择模式。
- 左右滑动还提供「编辑 / 删除」快捷操作；所有删除都会先弹出确认，确认后级联删除消息。
- 选择模式下点击行或用「全选 / 取消全选」批量选择，底部工具栏的「删除」一次移除所选对话。
- 「编辑会话」目前只修改标题；服务商和模型仍在对话内的「对话设置」中修改。

### 安全与隐私

- API Key 存入 Keychain，使用 `kSecAttrAccessibleWhenUnlockedThisDeviceOnly`，不写入 SwiftData、不写入日志、不进入工程文件。
- 网络请求只发往你配置的端点；应用没有分析 SDK、广告或远端账号系统。
- `Info.plist` 已开启本地网络访问说明，方便连接局域网内的 OpenAI/Anthropic 兼容服务。
- 应用不保存请求日志；消息内容仅保存在本机 SwiftData 容器中。

---

## 界面与 HIG

- 导航：`NavigationStack` + 值路由；对话列表是根视图，聊天页为 push 详情；服务商编辑是 sheet。
- 所有可点区域至少 44pt；图标按钮都有无障碍标签；间距按 8pt 网格排布。
- 字体使用系统语义样式（`.body`、`.headline`、`.caption`），跟随动态字体；颜色使用 `.primary`、`.secondary`、`.quaternary` 等语义色，自动适配深色模式。
- 消息气泡用系统 quaternary 背景与系统圆角；没有自定义主题、品牌色或手写视觉组件。
- Liquid Glass：
  - iOS 26+ 的底部输入区使用原生 `.glassEffect`，发送按钮使用 `.buttonStyle(.glassProminent)`；
  - iOS 18 使用系统材料作为降级，行为一致；
  - Glass 仅用于控件/工具栏层，不覆盖消息内容。
- 使用系统 `Form`、`List`、`ContentUnavailableView`、`alert`；模型选择页使用 `.searchable`。
- 对话列表使用系统 `.contextMenu`、`.swipeActions`、`List(selection:)` 与 `EditMode`：长按菜单只是次要入口，工具栏「选择」、左右滑动和选择模式提供等价操作路径；删除使用 `.confirmationDialog` 二次确认；不覆盖返回手势。
- 动态字体到辅助功能字号时，对话标题/时间改为纵向排布，关键文本不截断；只保留发送、重试等必要图标尺寸，不使用固定尺寸的装饰性 SF Symbol。
- 流式滚动的动画会检查 `accessibilityReduceMotion`；应用进入后台时停止生成，避免留下无法恢复的流式状态。

---

## 目录结构

```text
Chorus/
├── ChorusApp.swift
├── Info.plist
├── Assets.xcassets/
├── Models/
│   ├── ProviderKind.swift          # OpenAI / Anthropic、默认地址、接口风格
│   ├── ProviderAccount.swift       # SwiftData 服务商配置
│   ├── Conversation.swift          # 对话与消息顺序
│   └── ChatMessage.swift           # 消息、角色、流式状态
├── Services/
│   ├── KeychainStore.swift         # Keychain 读写
│   ├── ProviderValidator.swift     # 表单校验与地址归一化
│   ├── LanguageModelFactory.swift  # AnyLanguageModel 模型构造
│   └── ModelCatalogService.swift   # OpenAI/Anthropic 模型发现
├── Features/
│   ├── Conversations/              # 列表、行、会话标题编辑、选择与删除
│   ├── Chat/                       # 聊天页、流式 ViewModel、输入区、消息行、设置
│   └── Settings/                   # 服务商列表/编辑、模型选择、关于
└── Support/
    ├── MarkdownText.swift          # 系统 Markdown 渲染
    └── GlassSurface.swift          # iOS 26 Glass / iOS 18 材料降级
```

工程文件：`Chorus.xcodeproj`（含共享 scheme 与 SPM 依赖）。

---

## 已知限制

- 当前只实现 OpenAI 与 Anthropic 两类传输；其他厂商请使用二者兼容的网关。
- 不支持系统提示词编辑、工具调用、图片输入、token 计数 UI。
- 没有 CloudKit 同步；数据仅在本机。
- 应用图标目前使用单张 1024×1024 生成图；上架前建议补齐深色/着色外观并做设计评审。
- 未包含单元测试与 UI 测试。
- 不能在 Linux 上完成 Xcode 构建；最终编译与运行需在 macOS 26.4+ / Xcode 26.4+ 完成。

## 常见问题

**401 / 403**

检查 Key 是否属于当前厂商，以及是否误把自定义网关的 Key 填给了官方地址。官方 OpenAI/Anthropic 地址必须填 Key。

**404**

多数是 base URL 多写或少写了版本前缀。OpenAI 兼容端点应包含 `/v1`；Anthropic 只填根地址，应用会自己拼 `/v1/messages`。

**模型列表为空**

端点可能不实现 `/models`。直接在模型字段手填模型 ID 即可；聊天不依赖模型列表。

**连接局域网 HTTP 服务失败**

- 必须使用 `http://` 的局域网地址时，工程已允许本地网络；首次访问请允许“本地网络”权限。
- 公网地址必须是 HTTPS；不要用 `NSAllowsArbitraryLoads` 绕过 ATS。

**流式回复一直不结束**

点停止按钮；若应用被系统终止，下次启动会自动把遗留消息标记为已停止。

---

## 依赖与致谢

- [AnyLanguageModel](https://github.com/huggingface/AnyLanguageModel) — Hugging Face，模型无关的 Swift 语言模型接口。
- SwiftUI、SwiftData、Security、Foundation — Apple。

AnyLanguageModel 的 license 以其仓库为准；分发本应用前请确认依赖许可证与所用模型服务商的条款。
