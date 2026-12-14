import AnyLanguageModel
import Foundation
import Observation
import SwiftData

@MainActor
@Observable
final class ChatViewModel {
    let conversation: Conversation
    var errorMessage: String?

    @ObservationIgnored private let modelContext: ModelContext
    @ObservationIgnored private var streamTask: Task<Void, Never>?
    @ObservationIgnored private var activeTaskID: UUID?
    @ObservationIgnored private var hasRecoveredInterruptedStreams = false

    init(conversation: Conversation, modelContext: ModelContext) {
        self.conversation = conversation
        self.modelContext = modelContext
    }

    var messages: [ChatMessage] {
        conversation.sortedMessages
    }

    var isStreaming: Bool {
        conversation.messages.contains { $0.isStreaming }
    }

    var canRetry: Bool {
        guard !isStreaming else { return false }
        let sorted = conversation.sortedMessages
        guard
            let lastAssistantIndex = sorted.lastIndex(where: { $0.role == .assistant }),
            let lastUserIndex = sorted.lastIndex(where: { $0.role == .user }),
            lastAssistantIndex > lastUserIndex
        else {
            return false
        }
        let status = sorted[lastAssistantIndex].status
        return status == .failed || status == .stopped
    }

    var providerName: String? {
        resolvedProvider()?.name
    }

    var modelName: String? {
        guard let provider = resolvedProvider() else { return nil }
        return effectiveModelName(for: provider)
    }

    func recoverInterruptedStreamsIfNeeded() {
        guard !hasRecoveredInterruptedStreams else { return }
        hasRecoveredInterruptedStreams = true
        let interrupted = conversation.messages.filter { $0.isStreaming }
        guard !interrupted.isEmpty else { return }
        for message in interrupted {
            message.status = .stopped
        }
        try? modelContext.save()
    }

    @discardableResult
    func send(_ rawText: String) -> Bool {
        let text = rawText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !isStreaming else { return false }
        guard let provider = resolvedProvider() else {
            errorMessage = LanguageModelFactoryError.missingProvider.localizedDescription
            return false
        }

        let prepared: PreparedGeneration
        do {
            prepared = try prepareGeneration(provider: provider)
        } catch {
            errorMessage = error.localizedDescription
            return false
        }

        let isFirstUserMessage = !conversation.messages.contains { $0.role == .user }
        let userMessage = ChatMessage(
            role: .user,
            content: text,
            sequence: conversation.nextSequence
        )
        userMessage.conversation = conversation
        conversation.messages.append(userMessage)

        if isFirstUserMessage {
            conversation.title = Self.title(from: text)
        }

        let assistant = makeAssistantMessage(modelName: prepared.modelName)
        conversation.messages.append(assistant)
        conversation.providerID = provider.id
        conversation.updatedAt = .now
        persist()

        startStreaming(
            prompt: text,
            assistant: assistant,
            model: prepared.model,
            historyBefore: userMessage.sequence
        )
        return true
    }

    func retryLastResponse() {
        guard canRetry else { return }
        guard let provider = resolvedProvider() else {
            errorMessage = LanguageModelFactoryError.missingProvider.localizedDescription
            return
        }

        let sorted = conversation.sortedMessages
        guard
            let lastUser = sorted.last(where: { $0.role == .user }),
            let lastAssistant = sorted.last(where: { $0.role == .assistant })
        else {
            return
        }

        let prepared: PreparedGeneration
        do {
            prepared = try prepareGeneration(provider: provider)
        } catch {
            errorMessage = error.localizedDescription
            return
        }

        conversation.messages.removeAll { $0.id == lastAssistant.id }
        modelContext.delete(lastAssistant)

        let assistant = makeAssistantMessage(modelName: prepared.modelName)
        conversation.messages.append(assistant)
        conversation.providerID = provider.id
        conversation.updatedAt = .now
        persist()

        startStreaming(
            prompt: lastUser.content,
            assistant: assistant,
            model: prepared.model,
            historyBefore: lastUser.sequence
        )
    }

    func stop() {
        streamTask?.cancel()
    }

    func clearError() {
        errorMessage = nil
    }

    // MARK: - Generation

    private func prepareGeneration(provider: ProviderAccount) throws -> PreparedGeneration {
        let key = try KeychainStore.secret(for: provider.id)
        let override = conversation.modelOverride?.trimmingCharacters(in: .whitespacesAndNewlines)
        let modelName = override.flatMap { $0.isEmpty ? nil : $0 } ?? provider.model
        let model = try LanguageModelFactory.make(
            for: provider,
            model: modelName,
            apiKey: key
        )
        return PreparedGeneration(model: model, modelName: modelName)
    }

    private func startStreaming(
        prompt: String,
        assistant: ChatMessage,
        model: any LanguageModel,
        historyBefore sequence: Int
    ) {
        assistant.status = .streaming

        let taskID = UUID()
        activeTaskID = taskID
        streamTask = Task { [weak self] in
            guard let self else { return }

            do {
                let session = self.makeSession(model: model, historyBefore: sequence)
                let stream = session.streamResponse(to: prompt)
                var chunksSinceSave = 0
                for try await snapshot in stream {
                    if Task.isCancelled {
                        throw CancellationError()
                    }
                    assistant.content = snapshot.content
                    chunksSinceSave += 1
                    if chunksSinceSave >= 24 {
                        chunksSinceSave = 0
                        self.persist()
                    }
                }

                if Task.isCancelled {
                    throw CancellationError()
                }

                assistant.status = .complete
                assistant.errorDescription = nil
                self.conversation.updatedAt = .now
                self.persist()
            } catch {
                if Task.isCancelled || error is CancellationError {
                    assistant.status = .stopped
                } else {
                    assistant.status = .failed
                    assistant.errorDescription = error.localizedDescription
                }
                self.conversation.updatedAt = .now
                self.persist()
            }

            if self.activeTaskID == taskID {
                self.activeTaskID = nil
                self.streamTask = nil
            }
        }
    }

    private func makeSession(model: any LanguageModel, historyBefore sequence: Int) -> LanguageModelSession {
        let entries = transcriptEntries(historyBefore: sequence)
        return LanguageModelSession(model: model, transcript: Transcript(entries: entries))
    }

    /// The current prompt is passed to `streamResponse(to:)`, so it must not be
    /// repeated inside the transcript.
    private func transcriptEntries(historyBefore sequence: Int) -> [Transcript.Entry] {
        var entries: [Transcript.Entry] = []
        for message in conversation.sortedMessages {
            guard message.sequence < sequence else { break }
            let content = message.content
            guard !content.isEmpty else { continue }

            switch message.role {
            case .user:
                entries.append(.prompt(Transcript.Prompt(segments: [.text(Transcript.TextSegment(content: content))])))
            case .assistant:
                guard message.status != .failed else { continue }
                entries.append(.response(Transcript.Response(assetIDs: [], segments: [.text(Transcript.TextSegment(content: content))])))
            }
        }
        return entries
    }

    // MARK: - Data

    private func makeAssistantMessage(modelName: String) -> ChatMessage {
        let assistant = ChatMessage(
            role: .assistant,
            content: "",
            sequence: conversation.nextSequence,
            status: .streaming,
            modelName: modelName
        )
        assistant.conversation = conversation
        return assistant
    }

    private func resolvedProvider() -> ProviderAccount? {
        let descriptor = FetchDescriptor<ProviderAccount>(sortBy: [SortDescriptor(\.createdAt)])
        let providers = (try? modelContext.fetch(descriptor)) ?? []
        if let providerID = conversation.providerID,
           let selected = providers.first(where: { $0.id == providerID }) {
            return selected
        }
        return providers.first(where: \.isDefault) ?? providers.first
    }

    private func effectiveModelName(for provider: ProviderAccount) -> String {
        let override = conversation.modelOverride?.trimmingCharacters(in: .whitespacesAndNewlines)
        return override.flatMap { $0.isEmpty ? nil : $0 } ?? provider.model
    }

    private func persist() {
        do {
            try modelContext.save()
        } catch {
            errorMessage = "保存对话失败：\(error.localizedDescription)"
        }
    }

    private static func title(from text: String) -> String {
        let firstLine = text
            .split(whereSeparator: { $0.isNewline })
            .first
            .map(String.init) ?? text
        let trimmed = firstLine.trimmingCharacters(in: .whitespacesAndNewlines)
        return String((trimmed.isEmpty ? "新对话" : trimmed).prefix(40))
    }
}

private struct PreparedGeneration {
    let model: any LanguageModel
    let modelName: String
}
