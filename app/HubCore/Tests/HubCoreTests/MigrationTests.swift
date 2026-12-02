import Foundation
import Testing
import SwiftData
@testable import HubCore
import HubShared

/// Dossier temporaire supprime par `cleanup()` (les tests de migration travaillent sur de VRAIS fichiers).
private struct TempStore {
    let directory: URL
    let url: URL

    init() throws {
        directory = FileManager.default.temporaryDirectory.appending(path: "hub-migration-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        url = directory.appending(path: "Hub.store")
    }

    func cleanup() { try? FileManager.default.removeItem(at: directory) }

    /// Copie une base creee par le code d'AVANT ce lot (fixture binaire generee avec les classes vivantes de l'epoque).
    func installFixture(_ name: String) throws {
        let source = try #require(Bundle.module.url(forResource: name, withExtension: "store", subdirectory: "Fixtures"))
        try FileManager.default.copyItem(at: source, to: url)
    }

    func bytes() -> [String: Data] {
        var result: [String: Data] = [:]
        for member in StoreBackup.members(of: url, fileManager: .default) { result[member.lastPathComponent] = try? Data(contentsOf: member) }
        return result
    }

    var backupDirectories: [URL] {
        (try? FileManager.default.contentsOfDirectory(at: StoreBackup.backupsRoot(for: url), includingPropertiesForKeys: nil)) ?? []
    }
}

private struct ConversationDump: Equatable {
    let id: UUID, title: String, providerID: String, modelID: String, createdAt: Date, texts: [String], projectID: UUID?
}

@MainActor
private func dump(_ container: ModelContainer) throws -> [ConversationDump] {
    try container.mainContext.fetch(FetchDescriptor<ConversationEntity>(sortBy: [SortDescriptor(\.title)])).map { conversation in
        ConversationDump(
            id: conversation.id, title: conversation.title, providerID: conversation.providerID, modelID: conversation.modelID,
            createdAt: conversation.createdAt, texts: conversation.messages.sorted { $0.sequence < $1.sequence }.map(\.text),
            projectID: conversation.projectID
        )
    }
}

private let expectedFixtureConversations: [ConversationDump] = (1...2).map { i in
    ConversationDump(
        id: UUID(uuidString: "00000000-0000-0000-0000-00000000000\(i)")!, title: "Conv \(i)", providerID: "anthropic", modelID: "m\(i)",
        createdAt: Date(timeIntervalSince1970: 1_700_000_000 + Double(i)), texts: (0..<3).map { "msg \(i)-\($0) é" }, projectID: nil
    )
}

private func sampleRepo(_ owner: String = "acme", _ name: String = "widgets") throws -> RepositoryReference {
    try RepositoryReference.parse("https://github.com/\(owner)/\(name)")
}

@Suite("Migration du magasin (V1 -> V2 -> V3) sur base disque")
struct MigrationTests {
    @Test("V1 reelle (ecrite par l'ancien code) -> V3 : conversations et messages conserves, projectID nil, projets utilisables")
    @MainActor
    func realV1ToV3() async throws {
        let temp = try TempStore()
        defer { temp.cleanup() }
        try temp.installFixture("V1")
        let container = try HubCoreServices.makeContainer(storeURL: temp.url)
        #expect(try dump(container) == expectedFixtureConversations)
        #expect(try container.mainContext.fetchCount(FetchDescriptor<ProjectEntity>()) == 0)

        let store = ProjectStore(modelContainer: container)
        let project = try await store.create(NewProject(name: "P", repository: sampleRepo(), folderPath: "/tmp/p", folderLabel: "~/p", folderIdentity: nil, createdByHub: true))
        try await store.attach(conversation: expectedFixtureConversations[0].id, to: project.id)
        #expect(try await store.conversationIDs(in: project.id) == [expectedFixtureConversations[0].id])
    }

    @Test("V2 reelle (ecrite par l'ancien code) -> V3 : reglages de modeles et cache conserves")
    @MainActor
    func realV2ToV3() async throws {
        let temp = try TempStore()
        defer { temp.cleanup() }
        try temp.installFixture("V2")
        let container = try HubCoreServices.makeContainer(storeURL: temp.url)
        #expect(try dump(container) == expectedFixtureConversations)
        let entries = try container.mainContext.fetch(FetchDescriptor<ModelEntryEntity>())
        #expect(entries.map(\.key) == ["openai|custom-1"] && entries.first?.displayName == "Perso" && entries.first?.isManual == true)
        let caches = try container.mainContext.fetch(FetchDescriptor<ProviderListCacheEntity>())
        #expect(caches.map(\.providerID) == ["openai"] && caches.first?.payload == Data("[]".utf8))
    }

    @Test("V2 fabriquee par les classes FIGEES -> V3 : la migration V2 -> V3 est reellement executee")
    @MainActor
    func frozenV2ToV3() async throws {
        let temp = try TempStore()
        defer { temp.cleanup() }
        do {
            let schema = Schema(versionedSchema: HubSchemaV2.self)
            let container = try ModelContainer(for: schema, configurations: [ModelConfiguration(schema: schema, url: temp.url, cloudKitDatabase: .none)])
            let context = ModelContext(container)
            let conversation = HubSchemaV2.ConversationEntity(id: expectedFixtureConversations[0].id, title: "Conv 1", providerID: "anthropic", modelID: "m1", createdAt: Date(timeIntervalSince1970: 1_700_000_001))
            context.insert(conversation)
            for (index, text) in ["msg 1-0 é", "msg 1-1 é", "msg 1-2 é"].enumerated() {
                let message = HubSchemaV2.MessageEntity(roleRaw: "user", text: text, statusRaw: "complete", sequence: index)
                message.conversation = conversation
                context.insert(message)
            }
            context.insert(HubSchemaV2.ModelEntryEntity(key: "openai|x", providerID: "openai", modelID: "X", displayName: nil, isManual: true))
            try context.save()
        }
        #expect(StoreOpener.needsMigrationBackup(temp.url, fileManager: .default), "un magasin V2 doit etre detecte comme a migrer")
        let container = try HubCoreServices.makeContainer(storeURL: temp.url)
        let rows = try dump(container)
        #expect(rows.count == 1 && rows[0].texts == ["msg 1-0 é", "msg 1-1 é", "msg 1-2 é"] && rows[0].projectID == nil)
        #expect(try container.mainContext.fetchCount(FetchDescriptor<ModelEntryEntity>()) == 1)
        #expect(try container.mainContext.fetchCount(FetchDescriptor<ProjectConsentEntity>()) == 0)
        #expect(!StoreOpener.needsMigrationBackup(temp.url, fileManager: .default), "apres migration le magasin est prouve au schema courant")
    }

    @Test("V1 fabriquee par les classes FIGEES -> V3 (chaine complete V1 -> V2 -> V3)")
    @MainActor
    func frozenV1ToV3() async throws {
        let temp = try TempStore()
        defer { temp.cleanup() }
        do {
            let schema = Schema(versionedSchema: HubSchemaV1.self)
            let container = try ModelContainer(for: schema, configurations: [ModelConfiguration(schema: schema, url: temp.url, cloudKitDatabase: .none)])
            let context = ModelContext(container)
            let conversation = HubSchemaV1.ConversationEntity(title: "Ancienne", providerID: "gemini", modelID: "g")
            context.insert(conversation)
            let message = HubSchemaV1.MessageEntity(roleRaw: "assistant", text: "Bonjour", statusRaw: "complete", sequence: 0)
            message.conversation = conversation
            context.insert(message)
            try context.save()
        }
        let container = try HubCoreServices.makeContainer(storeURL: temp.url)
        let rows = try dump(container)
        #expect(rows.map(\.title) == ["Ancienne"] && rows.first?.texts == ["Bonjour"] && rows.first?.projectID == nil)
    }

    @Test("Sauvegarde avant migration : copie creee, rien de nouveau a la reouverture, conservation limitee")
    func backupCreatedOnce() async throws {
        let temp = try TempStore()
        defer { temp.cleanup() }
        try temp.installFixture("V2")
        let original = temp.bytes()
        _ = try HubCoreServices.makeContainer(storeURL: temp.url)
        #expect(temp.backupDirectories.count == 1)
        let saved = try Data(contentsOf: temp.backupDirectories[0].appending(path: "Hub.store"))
        #expect(saved == original["Hub.store"])
        _ = try HubCoreServices.makeContainer(storeURL: temp.url)
        #expect(temp.backupDirectories.count == 1, "magasin deja au schema courant : pas de nouvelle sauvegarde")

        for _ in 0..<5 { _ = try StoreBackup.create(for: temp.url, fileManager: .default) }
        StoreBackup.prune(for: temp.url, keeping: StoreOpener.retainedBackups, fileManager: .default)
        #expect(temp.backupDirectories.count == StoreOpener.retainedBackups)
    }

    @Test("Migration qui echoue (ecriture partielle simulee) : magasin restaure a l'identique, erreur typee, donnees relisibles ensuite")
    @MainActor
    func failedMigrationRestores() async throws {
        let temp = try TempStore()
        defer { temp.cleanup() }
        try temp.installFixture("V2")
        let before = temp.bytes()
        do {
            _ = try StoreOpener.open(storeURL: temp.url) { url in
                try Data("corrompu a mi-migration".utf8).write(to: url) // dommage partiel
                throw CocoaError(.fileWriteUnknown)
            }
            Issue.record("l'echec devait etre signale")
        } catch {
            #expect(error == .migrationFailed(restored: true))
        }
        #expect(temp.bytes() == before)
        let container = try HubCoreServices.makeContainer(storeURL: temp.url)
        #expect(try dump(container) == expectedFixtureConversations)
    }

    @Test("Migration qui echoue ET restauration impossible : migrationFailed(restored: false), sauvegarde non supprimee par le code")
    func failedRestore() throws {
        let temp = try TempStore()
        defer { temp.cleanup() }
        try temp.installFixture("V2")
        do {
            _ = try StoreOpener.open(storeURL: temp.url) { url in
                // Le dossier de sauvegarde disparait avant la restauration.
                try FileManager.default.removeItem(at: StoreBackup.backupsRoot(for: url))
                throw CocoaError(.fileWriteUnknown)
            }
            Issue.record("l'echec devait etre signale")
        } catch {
            #expect(error == .migrationFailed(restored: false))
        }
        #expect(FileManager.default.fileExists(atPath: temp.url.path), "le magasin d'origine n'est jamais supprime sans copie verifiee")
    }

    @Test("Sauvegarde impossible : aucune migration tentee, magasin intact, erreur typee")
    func backupFailureBlocksMigration() throws {
        let temp = try TempStore()
        defer { temp.cleanup() }
        try temp.installFixture("V2")
        let before = temp.bytes()
        // Un FICHIER occupe l'emplacement du dossier de sauvegardes : la creation de la copie echoue.
        try Data("x".utf8).write(to: StoreBackup.backupsRoot(for: temp.url))
        var opened = false
        do {
            _ = try StoreOpener.open(storeURL: temp.url) { _ in
                opened = true
                throw CocoaError(.fileWriteUnknown)
            }
            Issue.record("l'echec devait etre signale")
        } catch {
            #expect(error == .backupFailed)
        }
        #expect(!opened && temp.bytes() == before)
    }

    @Test("Magasin illisible : echec explicite, JAMAIS de base vide recreee, fichier inchange")
    func corruptStoreIsNeverReplaced() throws {
        let temp = try TempStore()
        defer { temp.cleanup() }
        let garbage = Data((0..<4096).map { UInt8(truncatingIfNeeded: $0 &* 31) })
        try garbage.write(to: temp.url)
        do {
            _ = try HubCoreServices.makeContainer(storeURL: temp.url)
            Issue.record("un magasin illisible ne doit pas s'ouvrir")
        } catch {
            #expect(error == .migrationFailed(restored: true))
        }
        #expect(try Data(contentsOf: temp.url) == garbage)
    }

    @Test("Nouveau magasin : cree directement, repere ecrit, aucune sauvegarde")
    func freshStore() throws {
        let temp = try TempStore()
        defer { temp.cleanup() }
        _ = try HubCoreServices.makeContainer(storeURL: temp.url)
        #expect(FileManager.default.fileExists(atPath: temp.url.path))
        #expect(temp.backupDirectories.isEmpty)
        #expect(!StoreOpener.needsMigrationBackup(temp.url, fileManager: .default))
    }

    @Test("Le schema courant est V3 et le plan enchaine V1, V2, V3")
    func planShape() {
        #expect(HubMigrationPlan.schemas.map { $0.versionIdentifier } == [Schema.Version(1, 0, 0), Schema.Version(2, 0, 0), Schema.Version(3, 0, 0)])
        #expect(HubMigrationPlan.stages.count == 2)
        #expect(HubSchemaV3.models.count == 6 && HubSchemaV2.models.count == 4 && HubSchemaV1.models.count == 2)
    }
}

@Suite("Purge des sauvegardes d'avant migration")
struct BackupPurgeTests {
    @Test("Toutes les sauvegardes sont supprimees, le magasin lui-meme est intact ; sans sauvegarde : succes ; idempotent")
    func purgesEveryBackup() throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: "purge-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = directory.appending(path: "Hub.store")
        try Data("magasin".utf8).write(to: store)
        #expect(HubCoreServices.purgeStoreBackups(storeURL: store), "rien a purger : succes")
        for name in ["2026-01-01T00-00-00Z-aaaa", "2026-02-01T00-00-00Z-bbbb"] {
            let backup = StoreBackup.backupsRoot(for: store).appending(path: name, directoryHint: .isDirectory)
            try FileManager.default.createDirectory(at: backup, withIntermediateDirectories: true)
            try Data("conversations en clair".utf8).write(to: backup.appending(path: "Hub.store"))
        }
        #expect(HubCoreServices.purgeStoreBackups(storeURL: store))
        #expect(!FileManager.default.fileExists(atPath: StoreBackup.backupsRoot(for: store).path))
        #expect(try Data(contentsOf: store) == Data("magasin".utf8))
        #expect(HubCoreServices.purgeStoreBackups(storeURL: store))
    }
}
