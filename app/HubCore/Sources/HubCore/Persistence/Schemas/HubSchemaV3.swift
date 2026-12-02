import Foundation
import SwiftData

/// Schema V3 (COURANT) : V2 + projets, consentements par projet et `ConversationEntity.projectID`.
/// Les classes de premier niveau (`ConversationEntity`, `ProjectEntity`, ...) sont le modele vivant ;
/// V1 et V2 sont des copies figees imbriquees (`Schemas/HubSchemaV1.swift`, `HubSchemaV2.swift`).
public enum HubSchemaV3: VersionedSchema {
    public static var versionIdentifier: Schema.Version { Schema.Version(3, 0, 0) }
    public static var models: [any PersistentModel.Type] {
        [
            ConversationEntity.self, MessageEntity.self, ModelEntryEntity.self, ProviderListCacheEntity.self,
            ProjectEntity.self, ProjectConsentEntity.self
        ]
    }
}

/// Chaine de migration V1 -> V2 -> V3 (legeres : ajouts d'entites et d'une propriete optionnelle).
/// Avant toute migration sur disque, `StoreOpener` sauvegarde le magasin et le restaure en cas d'echec (F-22).
public enum HubMigrationPlan: SchemaMigrationPlan {
    public static var schemas: [any VersionedSchema.Type] { [HubSchemaV1.self, HubSchemaV2.self, HubSchemaV3.self] }
    public static var stages: [MigrationStage] {
        [
            .lightweight(fromVersion: HubSchemaV1.self, toVersion: HubSchemaV2.self),
            .lightweight(fromVersion: HubSchemaV2.self, toVersion: HubSchemaV3.self)
        ]
    }
}
