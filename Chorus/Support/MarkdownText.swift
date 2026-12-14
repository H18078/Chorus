import SwiftUI

/// Uses the system's own Markdown renderer and typography; no custom type styles.
struct MarkdownText: View {
    let content: String

    var body: some View {
        Text(LocalizedStringKey(content))
            .font(.body)
            .foregroundStyle(.primary)
            .textSelection(.enabled)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}
