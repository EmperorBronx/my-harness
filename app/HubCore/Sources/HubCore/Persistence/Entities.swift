import Foundation
import SwiftData

public enum MessageStatus: String, Sendable, Codable, Hashable {
    /// Message termine.
    case complete
    /// Generation en cours (ou interrompue par un arret de l'app : voir `recoverInterruptedMessages`).
    case streaming
    /// Generation annulee ; le texte recu avant l'annulation est conserve.
    case cancelled
    /// Generation en erreur ; le texte partiel est conserve.
    case failed
}

/// Conversation persistee (modele COURANT = schema V3 ; les versions anterieures sont figees dans `Schemas/`). Public pour permettre `@Query` cote vues (lecture du cache local d'abord).
@Model
public final class ConversationEntity {
    @Attribute(.unique) public var id: UUID
    public var title: String
    public var providerID: String
    public var modelID: String
    public var createdAt: Date
    public var updatedAt: Date
    /// Projet auquel la conversation est rattachee (V3) ; `nil` = sans projet. Cle etrangere scalaire : voir `ProjectStore`.
    public var projectID: UUID?
    #Index<ConversationEntity>([\.projectID])
    @Relationship(deleteRule: .cascade, inverse: \MessageEntity.conversation)
    public var messages: [MessageEntity] = []

    public init(id: UUID = UUID(), title: String, providerID: String, modelID: String, createdAt: Date = .now) {
        self.id = id
        self.title = title
        self.providerID = providerID
        self.modelID = modelID
        self.createdAt = createdAt
        self.updatedAt = createdAt
    }
}

@Model
public final class MessageEntity {
    @Attribute(.unique) public var id: UUID
    public var roleRaw: String
    public var text: String
    public var statusRaw: String
    public var sequence: Int
    public var createdAt: Date
    public var conversation: ConversationEntity?

    public var role: ChatRole { ChatRole(rawValue: roleRaw) ?? .user }
    public var status: MessageStatus { MessageStatus(rawValue: statusRaw) ?? .complete }

    public init(id: UUID = UUID(), role: ChatRole, text: String, status: MessageStatus, sequence: Int, createdAt: Date = .now) {
        self.id = id
        self.roleRaw = role.rawValue
        self.text = text
        self.statusRaw = status.rawValue
        self.sequence = sequence
        self.createdAt = createdAt
    }
}

// MARK: - Instantanes Sendable (frontieres d'acteurs / vues)

public struct MessageSnapshot: Sendable, Hashable, Identifiable {
    public let id: UUID
    public let role: ChatRole
    public let text: String
    public let status: MessageStatus
    public let sequence: Int
    public let createdAt: Date
}

public struct ConversationSummary: Sendable, Hashable, Identifiable {
    public let id: UUID
    public let title: String
    public let providerID: ProviderID
    public let modelID: String
    public let createdAt: Date
    public let updatedAt: Date
    public let messageCount: Int
    /// Debut du dernier message non vide (apercu de la liste, 160 caracteres au plus, espaces compactes).
    public let preview: String
}

public struct ConversationSnapshot: Sendable, Hashable, Identifiable {
    public let summary: ConversationSummary
    public let messages: [MessageSnapshot]
    public var id: UUID { summary.id }
}

public struct SearchResult: Sendable, Hashable, Identifiable {
    public let conversation: ConversationSummary
    /// Extrait du premier message correspondant (nil si seul le titre correspond).
    public let snippet: String?
    public var id: UUID { conversation.id }
}

extension MessageEntity {
    var snapshot: MessageSnapshot {
        MessageSnapshot(id: id, role: role, text: text, status: status, sequence: sequence, createdAt: createdAt)
    }
}

extension ConversationEntity {
    var summary: ConversationSummary {
        ConversationSummary(
            id: id, title: title, providerID: ProviderID(providerID), modelID: modelID,
            createdAt: createdAt, updatedAt: updatedAt, messageCount: messages.count,
            preview: Self.preview(of: messages)
        )
    }
}

extension ConversationEntity {
    static func preview(of messages: [MessageEntity]) -> String {
        guard let last = messages.sorted(by: { $0.sequence > $1.sequence }).first(where: { !$0.text.isEmpty }) else { return "" }
        let collapsed = last.text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        return String(collapsed.prefix(160))
    }
}
