import Foundation
import SwiftData

public enum StoreError: Error, Sendable, Hashable {
    case conversationNotFound
    case messageNotFound
    case saveFailed
}

extension StoreError: LocalizedError {
    public var errorDescription: String? {
        switch self {
        case .conversationNotFound: String(localized: "Conversation introuvable.", bundle: .module)
        case .messageNotFound: String(localized: "Message introuvable.", bundle: .module)
        case .saveFailed: String(localized: "Enregistrement local impossible.", bundle: .module)
        }
    }
}

/// Acces SwiftData serialise (acteur de modele). Toutes les sorties sont des instantanes `Sendable`.
/// Ecriture manuelle de l'expansion de `@ModelActor` pour garder les membres publics maitrises.
public actor ConversationStore: ModelActor {
    public nonisolated let modelContainer: ModelContainer
    public nonisolated let modelExecutor: any ModelExecutor

    public init(modelContainer: ModelContainer) {
        let context = ModelContext(modelContainer)
        context.autosaveEnabled = false
        self.modelContainer = modelContainer
        self.modelExecutor = DefaultSerialModelExecutor(modelContext: context)
    }

    // MARK: Conversations

    public func createConversation(providerID: ProviderID, modelID: String, title: String) throws(StoreError) -> ConversationSummary {
        let entity = ConversationEntity(title: title, providerID: providerID.rawValue, modelID: modelID)
        modelContext.insert(entity)
        try save()
        return entity.summary
    }

    /// Reutilise la conversation vide la plus recente (en lui appliquant le modele), sinon en cree une.
    /// Une seule section sans suspension : deux appels simultanes ne peuvent pas creer deux conversations.
    public func startConversation(providerID: ProviderID, modelID: String, title: String) throws(StoreError) -> ConversationSummary {
        let descriptor = FetchDescriptor<ConversationEntity>(sortBy: [SortDescriptor(\.updatedAt, order: .reverse)])
        if let empty = try fetch(descriptor).first(where: { $0.messages.isEmpty }) {
            if empty.providerID != providerID.rawValue || empty.modelID != modelID {
                empty.providerID = providerID.rawValue
                empty.modelID = modelID
                try save()
            }
            return empty.summary
        }
        return try createConversation(providerID: providerID, modelID: modelID, title: title)
    }

    public func conversations() throws(StoreError) -> [ConversationSummary] {
        let descriptor = FetchDescriptor<ConversationEntity>(sortBy: [SortDescriptor(\.updatedAt, order: .reverse)])
        return try fetch(descriptor).map(\.summary)
    }

    public func snapshot(of id: UUID) throws(StoreError) -> ConversationSnapshot? {
        guard let entity = try conversationEntity(id) else { return nil }
        let messages = entity.messages.sorted { $0.sequence < $1.sequence }.map(\.snapshot)
        return ConversationSnapshot(summary: entity.summary, messages: messages)
    }

    public func rename(_ id: UUID, to title: String) throws(StoreError) {
        guard let entity = try conversationEntity(id) else { throw .conversationNotFound }
        entity.title = title
        try save()
    }

    /// Change de fournisseur/modele pour les prochains messages (l'historique est conserve).
    public func setModel(_ id: UUID, providerID: ProviderID, modelID: String) throws(StoreError) {
        guard let entity = try conversationEntity(id) else { throw .conversationNotFound }
        entity.providerID = providerID.rawValue
        entity.modelID = modelID
        try save()
    }

    public func deleteConversation(_ id: UUID) throws(StoreError) {
        guard let entity = try conversationEntity(id) else { throw .conversationNotFound }
        modelContext.delete(entity) // messages supprimes en cascade
        try save()
    }

    public func deleteAll() throws(StoreError) {
        for entity in try fetch(FetchDescriptor<ConversationEntity>()) { modelContext.delete(entity) }
        try save()
    }

    // MARK: Messages

    @discardableResult
    public func appendMessage(
        to conversationID: UUID, role: ChatRole, text: String, status: MessageStatus = .complete
    ) throws(StoreError) -> MessageSnapshot {
        guard let conversation = try conversationEntity(conversationID) else { throw .conversationNotFound }
        let next = (conversation.messages.map(\.sequence).max() ?? -1) + 1
        let message = MessageEntity(role: role, text: text, status: status, sequence: next)
        message.conversation = conversation
        modelContext.insert(message)
        conversation.updatedAt = .now
        try save()
        return message.snapshot
    }

    @discardableResult
    public func updateMessage(_ id: UUID, text: String, status: MessageStatus) throws(StoreError) -> MessageSnapshot {
        guard let message = try messageEntity(id) else { throw .messageNotFound }
        message.text = text
        message.statusRaw = status.rawValue
        message.conversation?.updatedAt = .now
        try save()
        return message.snapshot
    }

    public func deleteMessage(_ id: UUID) throws(StoreError) {
        guard let message = try messageEntity(id) else { throw .messageNotFound }
        modelContext.delete(message)
        try save()
    }

    /// A appeler au demarrage : les messages restes `streaming` (arret brutal) deviennent `failed`.
    @discardableResult
    public func recoverInterruptedMessages() throws(StoreError) -> Int {
        let raw = MessageStatus.streaming.rawValue
        let stuck = try fetch(FetchDescriptor<MessageEntity>(predicate: #Predicate { $0.statusRaw == raw }))
        for message in stuck { message.statusRaw = MessageStatus.failed.rawValue }
        if !stuck.isEmpty { try save() }
        return stuck.count
    }

    // MARK: Recherche

    /// Recherche texte (insensible a la casse et aux diacritiques) dans les titres et les messages.
    public func search(_ query: String) throws(StoreError) -> [SearchResult] {
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !term.isEmpty else { return [] }
        let descriptor = FetchDescriptor<ConversationEntity>(
            predicate: #Predicate { conversation in
                conversation.title.localizedStandardContains(term)
                    || conversation.messages.contains { $0.text.localizedStandardContains(term) }
            },
            sortBy: [SortDescriptor(\.updatedAt, order: .reverse)]
        )
        return try fetch(descriptor).map { conversation in
            let match = conversation.messages
                .sorted { $0.sequence < $1.sequence }
                .first { $0.text.localizedStandardContains(term) }
            return SearchResult(conversation: conversation.summary, snippet: match.map { Self.snippet($0.text, around: term) })
        }
    }

    private static func snippet(_ text: String, around term: String) -> String {
        guard let range = text.range(of: term, options: [.caseInsensitive, .diacriticInsensitive]) else {
            return String(text.prefix(120))
        }
        let start = text.index(range.lowerBound, offsetBy: -40, limitedBy: text.startIndex) ?? text.startIndex
        let end = text.index(range.upperBound, offsetBy: 80, limitedBy: text.endIndex) ?? text.endIndex
        return String(text[start..<end])
    }

    // MARK: Interne

    private func conversationEntity(_ id: UUID) throws(StoreError) -> ConversationEntity? {
        var descriptor = FetchDescriptor<ConversationEntity>(predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        return try fetch(descriptor).first
    }

    private func messageEntity(_ id: UUID) throws(StoreError) -> MessageEntity? {
        var descriptor = FetchDescriptor<MessageEntity>(predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        return try fetch(descriptor).first
    }

    private func fetch<T: PersistentModel>(_ descriptor: FetchDescriptor<T>) throws(StoreError) -> [T] {
        do { return try modelContext.fetch(descriptor) } catch { throw .saveFailed }
    }

    private func save() throws(StoreError) {
        do { try modelContext.save() } catch {
            modelContext.rollback()
            throw .saveFailed
        }
    }
}
