import Foundation

public enum ChatError: Error, Sendable, Hashable {
    case emptyMessage
    case generationInProgress
    case unknownProvider(String)
    /// Aucun fournisseur n'a de cle : impossible de choisir un modele.
    case noModelAvailable
    /// Rien a relancer (aucun message utilisateur en attente de reponse).
    case nothingToRetry
}

extension ChatError: LocalizedError {
    public var errorDescription: String? {
        switch self {
        case .emptyMessage: String(localized: "Le message est vide.", bundle: .module)
        case .generationInProgress: String(localized: "Une réponse est déjà en cours pour cette conversation.", bundle: .module)
        case .unknownProvider: String(localized: "Fournisseur inconnu.", bundle: .module)
        case .noModelAvailable: String(localized: "Ajoutez d’abord une clé d’API.", bundle: .module)
        case .nothingToRetry: String(localized: "Rien à relancer dans cette conversation.", bundle: .module)
        }
    }
}

/// Evenements emis pendant l'envoi d'un message.
public enum ChatEvent: Sendable, Hashable {
    case userMessageSaved(MessageSnapshot)
    case assistantMessageStarted(MessageSnapshot)
    case delta(String)
    case completed(MessageSnapshot)
    /// Annule : le texte partiel eventuel est conserve (message `cancelled`), nil si rien n'avait ete recu.
    case cancelled(MessageSnapshot?)
}

/// Orchestration d'une conversation : persistance, choix du fournisseur (via le registre), flux, annulation.
/// Aucune connaissance d'un fournisseur concret : changer de fournisseur = changer `providerID` de la conversation.
public actor ChatService {
    private let registry: ProviderRegistry
    private let store: ConversationStore
    private let logger: HubLogger
    private let modelStore: ModelConfigStore?
    private var running: [UUID: Task<Void, Never>] = [:]

    /// `modelStore` : sert a memoriser « rejete par le fournisseur au dernier envoi » (nil : non suivi).
    public init(registry: ProviderRegistry, store: ConversationStore, modelStore: ModelConfigStore? = nil, logSink: any HubLogSink = NullLogSink()) {
        self.registry = registry
        self.store = store
        self.modelStore = modelStore
        self.logger = HubLogger(sink: logSink, category: "chat")
    }

    // MARK: Conversations (delegation vers le magasin)

    public func createConversation(providerID: ProviderID, modelID: String, title: String? = nil) async throws(StoreError) -> ConversationSummary {
        let resolved = title?.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty
            ?? String(localized: "Nouvelle conversation", bundle: .module)
        return try await store.createConversation(providerID: providerID, modelID: modelID, title: resolved)
    }

    /// Reutilise la conversation vide la plus recente (une nouvelle conversation vide ne s'empile pas : ⌘N repete = une seule action),
    /// en lui appliquant le modele demande ; sinon en cree une.
    public func startConversation(providerID: ProviderID, modelID: String) async throws(StoreError) -> ConversationSummary {
        try await store.startConversation(providerID: providerID, modelID: modelID, title: String(localized: "Nouvelle conversation", bundle: .module))
    }

    /// Fournisseur et modele de la conversation la plus recemment active (modele par defaut d'une nouvelle conversation).
    public func lastUsedModel() async throws(StoreError) -> (providerID: ProviderID, modelID: String)? {
        try await store.conversations().first(where: { $0.messageCount > 0 }).map { ($0.providerID, $0.modelID) }
    }

    /// A appeler au demarrage : les reponses restees « en cours » apres un arret brutal deviennent `failed`.
    @discardableResult
    public func recoverInterruptedMessages() async throws(StoreError) -> Int { try await store.recoverInterruptedMessages() }

    public func conversations() async throws(StoreError) -> [ConversationSummary] { try await store.conversations() }
    public func snapshot(of id: UUID) async throws(StoreError) -> ConversationSnapshot? { try await store.snapshot(of: id) }
    public func search(_ query: String) async throws(StoreError) -> [SearchResult] { try await store.search(query) }
    public func setModel(_ id: UUID, providerID: ProviderID, modelID: String) async throws(StoreError) {
        try await store.setModel(id, providerID: providerID, modelID: modelID)
    }

    public func deleteConversation(_ id: UUID) async throws(StoreError) {
        await cancel(conversationID: id)
        try await store.deleteConversation(id)
    }

    public func deleteAll() async throws(StoreError) {
        for id in Array(running.keys) { await cancel(conversationID: id) }
        try await store.deleteAll()
    }

    // MARK: Envoi

    /// Enregistre le message, interroge le fournisseur de la conversation et diffuse la reponse.
    /// Terminer l'iteration du flux annule la generation (le texte partiel est conserve).
    public func send(_ text: String, in conversationID: UUID, systemPrompt: String? = nil) -> AsyncThrowingStream<ChatEvent, any Error> {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return start(trimmed.isEmpty ? nil : trimmed, in: conversationID, systemPrompt: systemPrompt, emptyIsError: true)
    }

    /// Relance la derniere reponse (echec, arret ou regeneration) SANS dupliquer le message utilisateur :
    /// la derniere reponse de l'assistant est remplacee.
    public func retry(in conversationID: UUID, systemPrompt: String? = nil) -> AsyncThrowingStream<ChatEvent, any Error> {
        start(nil, in: conversationID, systemPrompt: systemPrompt, emptyIsError: false)
    }

    private func start(_ text: String?, in conversationID: UUID, systemPrompt: String?, emptyIsError: Bool) -> AsyncThrowingStream<ChatEvent, any Error> {
        let (stream, continuation) = AsyncThrowingStream<ChatEvent, any Error>.makeStream()
        let trimmed = text
        if trimmed == nil, emptyIsError {
            continuation.finish(throwing: ChatError.emptyMessage)
            return stream
        }
        guard running[conversationID] == nil else {
            continuation.finish(throwing: ChatError.generationInProgress)
            return stream
        }
        let task = Task { [self] in
            await generate(trimmed, conversationID: conversationID, systemPrompt: systemPrompt, continuation: continuation)
            running[conversationID] = nil
        }
        running[conversationID] = task
        continuation.onTermination = { _ in task.cancel() }
        return stream
    }

    /// Annule la generation en cours et attend que le texte partiel soit enregistre.
    public func cancel(conversationID: UUID) async {
        guard let task = running[conversationID] else { return }
        task.cancel()
        await task.value
    }

    public func isGenerating(_ conversationID: UUID) -> Bool { running[conversationID] != nil }

    private func generate(
        _ text: String?,
        conversationID: UUID,
        systemPrompt: String?,
        continuation: AsyncThrowingStream<ChatEvent, any Error>.Continuation
    ) async {
        var assistantID: UUID?
        var received = ""
        do {
            guard var conversation = try await store.snapshot(of: conversationID) else { throw StoreError.conversationNotFound }
            guard let provider = await registry.provider(for: conversation.summary.providerID) else {
                throw ChatError.unknownProvider(conversation.summary.providerID.rawValue)
            }

            var history = conversation.messages
            if let text {
                let userMessage = try await store.appendMessage(to: conversationID, role: .user, text: text)
                continuation.yield(.userMessageSaved(userMessage))
                if conversation.messages.isEmpty, conversation.summary.title == String(localized: "Nouvelle conversation", bundle: .module) {
                    try await store.rename(conversationID, to: Self.title(from: text))
                }
                history.append(userMessage)
            } else {
                // Relance : on retire la derniere reponse de l'assistant ; le dernier message doit etre celui de l'utilisateur.
                if let last = history.last, last.role == .assistant {
                    try await store.deleteMessage(last.id)
                    history.removeLast()
                }
                guard history.last?.role == .user else { throw ChatError.nothingToRetry }
                conversation = ConversationSnapshot(summary: conversation.summary, messages: history)
            }
            let placeholder = try await store.appendMessage(to: conversationID, role: .assistant, text: "", status: .streaming)
            assistantID = placeholder.id
            continuation.yield(.assistantMessageStarted(placeholder))

            let chatHistory = history
                .filter { ($0.status == .complete || $0.status == .cancelled) && !$0.text.isEmpty }
                .map { ChatMessage(role: $0.role, text: $0.text) }
            let request = ChatRequest(model: conversation.summary.modelID, messages: chatHistory, systemPrompt: systemPrompt)
            logger.log(.info, "send provider=\(provider.id) model=\(request.model) history=\(chatHistory.count)")

            for try await event in provider.streamChat(request) {
                try Task.checkCancellation()
                switch event {
                case .delta(let piece):
                    received += piece
                    continuation.yield(.delta(piece))
                case .finished:
                    break
                }
            }
            try Task.checkCancellation()
            let saved = try await store.updateMessage(placeholder.id, text: received, status: .complete)
            try? await modelStore?.clearRejected(providerID: conversation.summary.providerID, modelID: conversation.summary.modelID)
            continuation.yield(.completed(saved))
            continuation.finish()
        } catch {
            let aiError = (error as? AIError) ?? (error is CancellationError ? .cancelled : nil)
            if Task.isCancelled || aiError == .cancelled {
                var snapshot: MessageSnapshot?
                if let assistantID {
                    if received.isEmpty {
                        try? await store.deleteMessage(assistantID)
                    } else {
                        snapshot = try? await store.updateMessage(assistantID, text: received, status: .cancelled)
                    }
                }
                continuation.yield(.cancelled(snapshot))
                continuation.finish()
            } else {
                if let assistantID {
                    _ = try? await store.updateMessage(assistantID, text: received, status: .failed)
                }
                if case .modelNotFound = aiError, let summary = try? await store.snapshot(of: conversationID)?.summary {
                    try? await modelStore?.markRejected(providerID: summary.providerID, modelID: summary.modelID)
                }
                logger.log(.error, "send failed: \((error as? AIError)?.technicalDetail ?? String(describing: type(of: error)))")
                continuation.finish(throwing: error)
            }
        }
    }

    /// Titre automatique : premiers mots de la premiere ligne du premier message (8 mots, 60 caracteres au plus).
    static func title(from text: String) -> String {
        let firstLine = text.split(whereSeparator: \.isNewline).first(where: { !$0.allSatisfy(\.isWhitespace) }) ?? Substring(text)
        let words = firstLine.split(whereSeparator: \.isWhitespace)
        var title = words.prefix(8).joined(separator: " ")
        var truncated = words.count > 8
        if title.count > 60 {
            title = String(title.prefix(60)).trimmingCharacters(in: .whitespaces)
            truncated = true
        }
        return truncated ? title + "…" : title
    }
}

private extension String {
    var nilIfEmpty: String? { isEmpty ? nil : self }
}
