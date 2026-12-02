import Foundation
import SwiftData

/// Schema V2 FIGE : V1 + reglages locaux des modeles et cache des listes fournisseur.
/// Copie imbriquee : ne JAMAIS modifier ni referencer les classes vivantes (voir `HubSchemaV1`).
public enum HubSchemaV2: VersionedSchema {
    public static var versionIdentifier: Schema.Version { Schema.Version(2, 0, 0) }
    public static var models: [any PersistentModel.Type] {
        [ConversationEntity.self, MessageEntity.self, ModelEntryEntity.self, ProviderListCacheEntity.self]
    }

    @Model
    final class ConversationEntity {
        @Attribute(.unique) var id: UUID
        var title: String
        var providerID: String
        var modelID: String
        var createdAt: Date
        var updatedAt: Date
        @Relationship(deleteRule: .cascade, inverse: \MessageEntity.conversation)
        var messages: [MessageEntity] = []

        init(id: UUID = UUID(), title: String, providerID: String, modelID: String, createdAt: Date = .now) {
            self.id = id
            self.title = title
            self.providerID = providerID
            self.modelID = modelID
            self.createdAt = createdAt
            self.updatedAt = createdAt
        }
    }

    @Model
    final class MessageEntity {
        @Attribute(.unique) var id: UUID
        var roleRaw: String
        var text: String
        var statusRaw: String
        var sequence: Int
        var createdAt: Date
        var conversation: ConversationEntity?

        init(id: UUID = UUID(), roleRaw: String, text: String, statusRaw: String, sequence: Int, createdAt: Date = .now) {
            self.id = id
            self.roleRaw = roleRaw
            self.text = text
            self.statusRaw = statusRaw
            self.sequence = sequence
            self.createdAt = createdAt
        }
    }

    @Model
    final class ModelEntryEntity {
        @Attribute(.unique) var key: String
        var providerID: String
        var modelID: String
        var displayName: String?
        var isManual: Bool
        var isHidden: Bool
        var isRejected: Bool
        var addedAt: Date

        init(key: String, providerID: String, modelID: String, displayName: String?, isManual: Bool, isHidden: Bool = false, isRejected: Bool = false, addedAt: Date = .now) {
            self.key = key
            self.providerID = providerID
            self.modelID = modelID
            self.displayName = displayName
            self.isManual = isManual
            self.isHidden = isHidden
            self.isRejected = isRejected
            self.addedAt = addedAt
        }
    }

    @Model
    final class ProviderListCacheEntity {
        @Attribute(.unique) var providerID: String
        var fetchedAt: Date
        var payload: Data

        init(providerID: String, fetchedAt: Date, payload: Data) {
            self.providerID = providerID
            self.fetchedAt = fetchedAt
            self.payload = payload
        }
    }
}
