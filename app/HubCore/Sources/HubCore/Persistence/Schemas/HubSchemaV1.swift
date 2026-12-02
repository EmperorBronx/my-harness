import Foundation
import SwiftData

/// Schema V1 FIGE : copie imbriquee des entites telles qu'elles etaient livrees (conversations et messages seulement).
///
/// Ne JAMAIS modifier ce fichier, ni faire pointer ces types vers les classes vivantes (`ConversationEntity`, ...) :
/// la migration V1 -> V2 -> V3 n'est correcte que si chaque version decrit exactement la forme qu'avait la base a l'epoque.
/// Les classes sont internes : seuls les tests de migration (`@testable`) les instancient pour fabriquer une base ancienne.
public enum HubSchemaV1: VersionedSchema {
    public static var versionIdentifier: Schema.Version { Schema.Version(1, 0, 0) }
    public static var models: [any PersistentModel.Type] { [ConversationEntity.self, MessageEntity.self] }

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
}
