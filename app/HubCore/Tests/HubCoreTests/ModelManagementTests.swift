import Foundation
import Testing
import SwiftData
@testable import HubCore

private let pa: ProviderID = "a"
private let pb: ProviderID = "b"

/// Assemblage de test : deux fournisseurs factices, base en memoire, cles en memoire.
private struct Rig {
    let services: HubCoreServices
    let a: MockProvider
    let b: MockProvider
    var models: ModelCatalogService { services.models }

    /// `badModels` : identifiants que le fournisseur refuse a l'envoi (modele introuvable).
    init(aModels: [String] = ["a-1", "a-2"], bModels: [String] = ["b-1"], container: ModelContainer? = nil, badModels: Set<String> = ["bad"]) throws {
        func provider(_ id: ProviderID, _ name: String, _ ids: [String]) -> MockProvider {
            MockProvider(
                descriptor: ProviderDescriptor(id: id, displayName: name),
                models: ids.map { ModelInfo(id: $0, displayName: $0.uppercased(), providerID: id) },
                responder: { request in badModels.contains(request.model) ? [.fail(.modelNotFound("unknown"))] : [.delta("ok")] }
            )
        }
        a = provider(pa, "A", aModels)
        b = provider(pb, "B", bModels)
        services = HubCoreServices(
            store: InMemoryCredentialStore(), transport: ScriptedTransport([]), replacingProviders: [a, b],
            modelContainer: try container ?? HubCoreServices.makeContainer(storeURL: nil, inMemory: true), logSink: NullLogSink()
        )
    }

    func giveKey(_ provider: ProviderID) async throws { try await services.credentials.save(rawKey: "key-\(provider.rawValue)-0000", for: provider) }
    func visibleIDs(_ provider: ProviderID, settings: Bool = false) async -> [String] {
        let all = settings ? await models.settingsCatalog() : await models.catalog()
        return all.first { $0.id == provider }?.models.map(\.id) ?? []
    }
    func managed(_ provider: ProviderID) async -> [ManagedModel] {
        await models.settingsCatalog().first { $0.id == provider }?.entries ?? []
    }
}

private func drain(_ stream: AsyncThrowingStream<ChatEvent, any Error>) async -> (any Error)? {
    do { for try await _ in stream {} } catch { return error }
    return nil
}

@Suite("Modeles manuels : validation")
struct ManualModelValidationTests {
    @Test("Identifiant vide, espaces seuls", arguments: ["", "   ", "\n\t "])
    func empty(_ raw: String) throws {
        #expect(throws: ModelConfigError.emptyID) { try ModelConfigRules.normalize(modelID: raw, displayName: nil) }
    }

    @Test("Espace interne, tabulation, retour a la ligne, caractere de controle : refuses", arguments: ["a b", "a\tb", "a\nb", "a\u{0007}b", "a\u{00A0}b"])
    func interiorWhitespace(_ raw: String) {
        #expect(throws: ModelConfigError.idContainsWhitespace) { try ModelConfigRules.normalize(modelID: raw, displayName: nil) }
    }

    @Test("Espaces de bordure ignores ; casse conservee ; tirets et ponctuation acceptes")
    func trimming() throws {
        let result = try ModelConfigRules.normalize(modelID: "  ft:gpt-4o:Acme::ABC123  ", displayName: "  Mon modele  ")
        #expect(result.id == "ft:gpt-4o:Acme::ABC123")
        #expect(result.name == "Mon modele")
        #expect(try ModelConfigRules.normalize(modelID: "m", displayName: "   ").name == nil)
        #expect(try ModelConfigRules.normalize(modelID: "m", displayName: nil).name == nil)
    }

    @Test("Limites : identifiant 200 (ok) / 201 (refuse) ; nom 60 (ok) / 61 (refuse)")
    func limits() throws {
        _ = try ModelConfigRules.normalize(modelID: String(repeating: "a", count: 200), displayName: String(repeating: "é", count: 60))
        #expect(throws: ModelConfigError.idTooLong) { try ModelConfigRules.normalize(modelID: String(repeating: "a", count: 201), displayName: nil) }
        #expect(throws: ModelConfigError.nameTooLong) { try ModelConfigRules.normalize(modelID: "a", displayName: String(repeating: "x", count: 61)) }
    }

    @Test("Emoji et ecriture de droite a gauche acceptes dans le nom")
    func unicodeName() throws {
        #expect(try ModelConfigRules.normalize(modelID: "m", displayName: "Rapide ⚡️ نموذج").name == "Rapide ⚡️ نموذج")
    }

    @Test("Messages d'erreur localises et non vides")
    func messages() {
        let all: [ModelConfigError] = [.emptyID, .idContainsWhitespace, .idTooLong, .nameTooLong, .duplicateInProviderList, .duplicateManual, .duplicateHidden, .notFound, .storageFailed]
        for error in all { #expect(!(error.errorDescription ?? "").isEmpty) }
    }
}

@Suite("Modeles manuels : CRUD, doublons, fusion")
struct ManualModelCRUDTests {
    @Test("Ajout : stocke localement, trie apres les modeles du fournisseur, visible dans le catalogue")
    func add() async throws {
        let rig = try Rig()
        try await rig.giveKey(pa)
        let added = try await rig.models.addManualModel(providerID: pa, modelID: "  my-ft  ", displayName: " Perso ")
        #expect(added.modelID == "my-ft" && added.displayName == "Perso" && added.isManual && !added.isHidden)
        #expect(await rig.visibleIDs(pa) == ["a-1", "a-2", "my-ft"])
        let picker = try #require(await rig.models.catalog().first?.models.last)
        #expect(picker.isManual && picker.displayName == "Perso")
        _ = try await rig.models.addManualModel(providerID: pa, modelID: "second", displayName: nil)
        #expect(await rig.visibleIDs(pa) == ["a-1", "a-2", "my-ft", "second"]) // date d'ajout
        #expect(try await rig.models.addManualModel(providerID: pa, modelID: "no-name", displayName: nil).displayName == "no-name")
    }

    @Test("Doublons : meme fournisseur + identifiant, sans casse, bordures ignorees")
    func duplicates() async throws {
        let rig = try Rig()
        try await rig.giveKey(pa)
        _ = await rig.models.catalog() // liste du fournisseur connue localement (Reglages la charge avant la feuille d'ajout)
        _ = try await rig.models.addManualModel(providerID: pa, modelID: "Mon-Modele", displayName: nil)
        for variant in ["Mon-Modele", "mon-modele", "MON-MODELE", "  mon-modele  "] {
            await #expect(throws: ModelConfigError.duplicateManual) { try await rig.models.addManualModel(providerID: pa, modelID: variant, displayName: nil) }
        }
        // Meme identifiant chez un autre fournisseur : autorise.
        _ = try await rig.models.addManualModel(providerID: pb, modelID: "Mon-Modele", displayName: nil)
        // Deja publie par le fournisseur (liste connue).
        await #expect(throws: ModelConfigError.duplicateInProviderList) { try await rig.models.addManualModel(providerID: pa, modelID: "A-1", displayName: nil) }
    }

    @Test("Doublon d'un modele masque : message dedie, aussi pour un modele du fournisseur masque")
    func hiddenDuplicate() async throws {
        let rig = try Rig()
        try await rig.giveKey(pa)
        _ = try await rig.models.addManualModel(providerID: pa, modelID: "mine", displayName: nil)
        try await rig.models.setHidden(providerID: pa, modelID: "mine", hidden: true)
        try await rig.models.setHidden(providerID: pa, modelID: "a-2", hidden: true)
        await #expect(throws: ModelConfigError.duplicateHidden) { try await rig.models.addManualModel(providerID: pa, modelID: "MINE", displayName: nil) }
        await #expect(throws: ModelConfigError.duplicateHidden) { try await rig.models.addManualModel(providerID: pa, modelID: "a-2", displayName: nil) }
    }

    @Test("Refus de saisie : rien n'est stocke")
    func invalidInputStoresNothing() async throws {
        let rig = try Rig()
        await #expect(throws: ModelConfigError.emptyID) { try await rig.models.addManualModel(providerID: pa, modelID: "  ", displayName: nil) }
        await #expect(throws: ModelConfigError.idContainsWhitespace) { try await rig.models.addManualModel(providerID: pa, modelID: "a b", displayName: nil) }
        await #expect(throws: ModelConfigError.idTooLong) { try await rig.models.addManualModel(providerID: pa, modelID: String(repeating: "z", count: 201), displayName: nil) }
        #expect(try await rig.services.modelSettings.entries().isEmpty)
    }

    @Test("Un identifiant inconnu n'est pas verifie a la saisie : aucun appel reseau")
    func noNetworkCheck() async throws {
        let rig = try Rig()
        try await rig.giveKey(pa)
        _ = await rig.models.catalog()
        let before = rig.a.receivedRequests.count
        _ = try await rig.models.addManualModel(providerID: pa, modelID: "does-not-exist-anywhere", displayName: nil)
        #expect(rig.a.receivedRequests.count == before)
    }

    @Test("Modification : nom, identifiant ; son propre identifiant (autre casse) n'est pas un doublon ; doublon d'un autre refuse")
    func update() async throws {
        let rig = try Rig()
        try await rig.giveKey(pa)
        _ = try await rig.models.addManualModel(providerID: pa, modelID: "one", displayName: "Un")
        _ = try await rig.models.addManualModel(providerID: pa, modelID: "two", displayName: nil)
        let renamed = try await rig.models.updateManualModel(providerID: pa, modelID: "one", newModelID: "one", displayName: "Premier")
        #expect(renamed.displayName == "Premier")
        let recased = try await rig.models.updateManualModel(providerID: pa, modelID: "one", newModelID: "ONE", displayName: nil)
        #expect(recased.modelID == "ONE" && recased.displayName == "ONE")
        let moved = try await rig.models.updateManualModel(providerID: pa, modelID: "ONE", newModelID: "uno", displayName: nil)
        #expect(moved.modelID == "uno")
        #expect(await rig.visibleIDs(pa) == ["a-1", "a-2", "uno", "two"])
        await #expect(throws: ModelConfigError.duplicateManual) { try await rig.models.updateManualModel(providerID: pa, modelID: "uno", newModelID: "TWO", displayName: nil) }
        await #expect(throws: ModelConfigError.duplicateInProviderList) { try await rig.models.updateManualModel(providerID: pa, modelID: "uno", newModelID: "a-1", displayName: nil) }
        await #expect(throws: ModelConfigError.notFound) { try await rig.models.updateManualModel(providerID: pa, modelID: "a-1", newModelID: "x", displayName: nil) } // modele du fournisseur
        await #expect(throws: ModelConfigError.emptyID) { try await rig.models.updateManualModel(providerID: pa, modelID: "uno", newModelID: " ", displayName: nil) }
    }

    @Test("Suppression : manuel seulement ; le modele disparait du catalogue")
    func delete() async throws {
        let rig = try Rig()
        try await rig.giveKey(pa)
        _ = try await rig.models.addManualModel(providerID: pa, modelID: "tmp", displayName: nil)
        try await rig.models.deleteManualModel(providerID: pa, modelID: "TMP")
        #expect(await rig.visibleIDs(pa) == ["a-1", "a-2"])
        await #expect(throws: ModelConfigError.notFound) { try await rig.models.deleteManualModel(providerID: pa, modelID: "tmp") }
        await #expect(throws: ModelConfigError.notFound) { try await rig.models.deleteManualModel(providerID: pa, modelID: "a-1") }
        _ = try await rig.models.addManualModel(providerID: pa, modelID: "tmp", displayName: nil) // reutilisable apres suppression
    }

    @Test("Masquage : modele du fournisseur et manuel ; reversible ; tout masquer vide le groupe sans toucher la cle")
    func hide() async throws {
        let rig = try Rig()
        try await rig.giveKey(pa)
        _ = try await rig.models.addManualModel(providerID: pa, modelID: "mine", displayName: nil)
        try await rig.models.setHidden(providerID: pa, modelID: "a-1", hidden: true)
        try await rig.models.setHidden(providerID: pa, modelID: "mine", hidden: true)
        #expect(await rig.visibleIDs(pa) == ["a-2"])
        let entries = await rig.managed(pa)
        #expect(entries.count == 3 && entries.filter(\.isHidden).map(\.modelID) == ["a-1", "mine"])
        try await rig.models.setHidden(providerID: pa, modelID: "a-1", hidden: false)
        #expect(await rig.visibleIDs(pa) == ["a-1", "a-2"])
        try await rig.models.setHidden(providerID: pa, modelID: "a-1", hidden: true)
        try await rig.models.setHidden(providerID: pa, modelID: "a-2", hidden: true)
        let group = try #require(await rig.models.catalog().first { $0.id == pa })
        #expect(group.models.isEmpty && group.hasKey && group.entries.count == 3)
        #expect(try await rig.services.credentials.summary(for: pa) != nil)
        // Reglage non manuel devenu sans objet : supprime de la base.
        try await rig.models.setHidden(providerID: pa, modelID: "a-1", hidden: false)
        try await rig.models.setHidden(providerID: pa, modelID: "a-2", hidden: false)
        #expect(try await rig.services.modelSettings.entries().map(\.modelID) == ["mine"])
    }

    @Test("Fusion : le fournisseur publie plus tard un modele deja ajoute -> une ligne, plus d'etiquette manuelle, nom et masquage conserves")
    func merge() async throws {
        let rig = try Rig(aModels: ["a-1"])
        try await rig.giveKey(pa)
        _ = await rig.models.catalog()
        _ = try await rig.models.addManualModel(providerID: pa, modelID: "Future-Model", displayName: "Mon nom")
        try await rig.models.setHidden(providerID: pa, modelID: "future-model", hidden: true)
        #expect(await rig.managed(pa).map(\.isManual) == [false, true])
        // Le fournisseur publie le meme identifiant (autre casse).
        let published = try Rig(aModels: ["a-1", "future-model"], container: rig.services.modelContainer)
        try await published.giveKey(pa)
        let rows = await published.managed(pa)
        #expect(rows.map(\.modelID) == ["a-1", "future-model"])
        let merged = try #require(rows.last)
        #expect(!merged.isManual)
        #expect(merged.displayName == "Mon nom" && merged.providerName == "FUTURE-MODEL")
        #expect(merged.isHidden)
        #expect(rows.filter { ModelConfigRules.key($0.modelID) == "future-model" }.count == 1)
    }

    @Test("Ordre : modeles du fournisseur dans l'ordre recu, puis manuels par date d'ajout")
    func ordering() async throws {
        let rig = try Rig(aModels: ["z-last", "a-first"])
        try await rig.giveKey(pa)
        _ = try await rig.models.addManualModel(providerID: pa, modelID: "m2", displayName: nil)
        try await Task.sleep(for: .milliseconds(20))
        _ = try await rig.models.addManualModel(providerID: pa, modelID: "m1", displayName: nil)
        #expect(await rig.visibleIDs(pa) == ["z-last", "a-first", "m2", "m1"])
    }

    @Test("Fournisseur sans cle : modele manuel conserve pour Reglages, absent du selecteur ; cle supprimee : liste recuperee videe")
    func withoutKey() async throws {
        let rig = try Rig()
        _ = try await rig.models.addManualModel(providerID: pb, modelID: "prepared", displayName: nil)
        #expect(await rig.models.catalog().isEmpty)
        let settings = try #require(await rig.models.settingsCatalog().first { $0.id == pb })
        #expect(!settings.hasKey && settings.models.map(\.id) == ["prepared"])
        try await rig.giveKey(pb)
        #expect(await rig.visibleIDs(pb) == ["b-1", "prepared"])
        try await rig.services.credentials.delete(for: pb)
        await rig.models.invalidate(pb)
        let after = try #require(await rig.models.settingsCatalog().first { $0.id == pb })
        #expect(!after.hasKey && after.models.map(\.id) == ["prepared"] && after.fetchedAt == nil)
        #expect(await rig.models.catalog().isEmpty)
        #expect(try await rig.services.modelSettings.loadList(providerID: pb) == nil)
    }

    @Test("Persistance sur disque : modeles manuels, masquage et noms survivent a la reouverture")
    func persistence() async throws {
        let url = FileManager.default.temporaryDirectory.appending(path: "hub-models-\(UUID().uuidString).store")
        defer { for suffix in ["", "-shm", "-wal"] { try? FileManager.default.removeItem(atPath: url.path + suffix) } }
        do {
            let rig = try Rig(container: try HubCoreServices.makeContainer(storeURL: url))
            try await rig.giveKey(pa)
            _ = try await rig.models.addManualModel(providerID: pa, modelID: "kept", displayName: "Gardé")
            try await rig.models.setHidden(providerID: pa, modelID: "a-1", hidden: true)
        }
        let reopened = try Rig(container: try HubCoreServices.makeContainer(storeURL: url))
        try await reopened.giveKey(pa)
        let rows = await reopened.managed(pa)
        #expect(rows.first { $0.modelID == "kept" }?.displayName == "Gardé")
        #expect(rows.first { $0.modelID == "a-1" }?.isHidden == true)
    }

    @Test("Migration V1 -> V3 : une base existante (conversations) s'ouvre et garde ses donnees")
    func migrationFromV1() async throws {
        let url = FileManager.default.temporaryDirectory.appending(path: "hub-v1-\(UUID().uuidString).store")
        defer { for suffix in ["", "-shm", "-wal"] { try? FileManager.default.removeItem(atPath: url.path + suffix) } }
        do {
            let schema = Schema(versionedSchema: HubSchemaV1.self)
            let v1 = try ModelContainer(for: schema, configurations: [ModelConfiguration(schema: schema, url: url)])
            let context = ModelContext(v1)
            let conversation = HubSchemaV1.ConversationEntity(title: "Ancienne", providerID: "a", modelID: "old-model") // classe FIGEE de V1
            context.insert(conversation)
            try context.save()
        }
        let container = try HubCoreServices.makeContainer(storeURL: url)
        let store = ConversationStore(modelContainer: container)
        let conversations = try await store.conversations()
        #expect(conversations.map(\.title) == ["Ancienne"] && conversations.first?.modelID == "old-model")
        let config = ModelConfigStore(modelContainer: container)
        _ = try await config.addManual(providerID: pa, modelID: "post-migration", displayName: nil, providerModelIDs: [])
        #expect(try await config.entries().count == 1)
    }
}

@Suite("Modeles : liste locale, conversations, rejet")
struct ModelListAndConversationTests {
    @Test("Liste recuperee : memorisee avec sa date ; echec -> derniere liste locale avec date, puis liste de secours si aucune")
    func cacheAndFallback() async throws {
        let rig = try Rig()
        try await rig.giveKey(pa)
        let fresh = try #require(await rig.models.refresh(pa))
        let date = try #require(fresh.fetchedAt)
        #expect(!fresh.isStale && fresh.refreshFailure == nil && fresh.models.map(\.id) == ["a-1", "a-2"])

        rig.a.setConnectionFailure(.network("URLError -1009"))
        let stale = try #require(await rig.models.refresh(pa))
        #expect(stale.isStale && !stale.isFallback && stale.fetchedAt == date && stale.refreshFailure == .network)
        #expect(stale.models.map(\.id) == ["a-1", "a-2"])
        #expect(try await rig.services.modelSettings.loadList(providerID: pa)?.fetchedAt == date)

        // Nouveau processus (memoire vide) hors ligne : la liste locale est reprise sans reseau (cache d'abord).
        let again = try Rig(container: rig.services.modelContainer)
        try await again.giveKey(pa)
        let cached = try #require(await again.models.cachedCatalog().first)
        #expect(cached.models.map(\.id) == ["a-1", "a-2"] && cached.fetchedAt != nil && again.a.receivedRequests.isEmpty)

        // Reprise reseau.
        rig.a.setConnectionFailure(nil)
        #expect(try #require(await rig.models.refresh(pa)).isStale == false)

        // Aucune liste locale ni reseau : liste de secours.
        let fresh2 = try Rig()
        try await fresh2.giveKey(pa)
        fresh2.a.setConnectionFailure(.network("x"))
        let fallback = try #require(await fresh2.models.refresh(pa))
        #expect(fallback.isFallback && !fallback.models.isEmpty && fallback.fetchedAt == nil)
    }

    @Test("Une actualisation ne supprime jamais un modele manuel")
    func refreshKeepsManual() async throws {
        let rig = try Rig()
        try await rig.giveKey(pa)
        _ = try await rig.models.addManualModel(providerID: pa, modelID: "mine", displayName: nil)
        _ = await rig.models.refresh(pa)
        rig.a.setConnectionFailure(.serverError(status: 503, message: "x"))
        let failed = try #require(await rig.models.refresh(pa))
        #expect(failed.models.map(\.id).contains("mine") && failed.models.contains { $0.id == "mine" && $0.isManual })
    }

    @Test("Une conversation garde son modele quand il est masque, modifie ou supprime ; l'envoi utilise l'ancien identifiant")
    func conversationKeepsModel() async throws {
        let rig = try Rig()
        try await rig.giveKey(pa)
        _ = try await rig.models.addManualModel(providerID: pa, modelID: "mine", displayName: nil)
        let conversation = try await rig.services.chat.createConversation(providerID: pa, modelID: "mine")

        try await rig.models.setHidden(providerID: pa, modelID: "mine", hidden: true)
        _ = try await rig.models.updateManualModel(providerID: pa, modelID: "mine", newModelID: "mine-v2", displayName: nil)
        try await rig.models.deleteManualModel(providerID: pa, modelID: "mine-v2")

        let snapshot = try #require(await rig.services.chat.snapshot(of: conversation.id))
        #expect(snapshot.summary.modelID == "mine" && snapshot.summary.providerID == pa)
        #expect(await drain(await rig.services.chat.send("Bonjour", in: conversation.id)) == nil)
        #expect(rig.a.receivedRequests.last?.model == "mine")
        #expect(try await rig.services.chat.snapshot(of: conversation.id)?.summary.modelID == "mine")
        // Absent du selecteur, comme attendu.
        #expect(!(await rig.visibleIDs(pa)).contains("mine"))
    }

    @Test("Modele inconnu : erreur typee, message conserve, rejete au dernier envoi ; efface apres un envoi reussi ou un changement d'identifiant")
    func rejected() async throws {
        let rig = try Rig()
        try await rig.giveKey(pa)
        _ = try await rig.models.addManualModel(providerID: pa, modelID: "bad", displayName: nil)
        let conversation = try await rig.services.chat.createConversation(providerID: pa, modelID: "bad")

        let error = await drain(await rig.services.chat.send("Mon message", in: conversation.id))
        #expect((error as? AIError) == .modelNotFound("unknown"))
        #expect(ChatFailureKind(error: try #require(error)) == .modelNotFound(detail: "unknown"))
        let kept = try #require(await rig.services.chat.snapshot(of: conversation.id))
        #expect(kept.messages.first?.text == "Mon message" && kept.messages.first?.role == .user) // message conserve
        #expect(kept.messages.last?.status == .failed)
        #expect(await rig.managed(pa).first { $0.modelID == "bad" }?.isRejected == true)

        // Un modele du fournisseur rejete : l'etat est porte par un reglage non manuel.
        let other = try await rig.services.chat.createConversation(providerID: pa, modelID: "a-1")
        try await rig.services.chat.setModel(other.id, providerID: pa, modelID: "bad")
        _ = await drain(await rig.services.chat.send("x", in: other.id))

        // Changement d'identifiant : le rejet ne suit pas.
        _ = try await rig.models.updateManualModel(providerID: pa, modelID: "bad", newModelID: "good", displayName: nil)
        #expect(await rig.managed(pa).first { $0.modelID == "good" }?.isRejected == false)

        // Envoi reussi : rejet efface.
        _ = try await rig.models.addManualModel(providerID: pa, modelID: "flaky", displayName: nil)
        try await rig.services.modelSettings.markRejected(providerID: pa, modelID: "flaky")
        let ok = try await rig.services.chat.createConversation(providerID: pa, modelID: "flaky")
        #expect(await drain(await rig.services.chat.send("salut", in: ok.id)) == nil)
        #expect(await rig.managed(pa).first { $0.modelID == "flaky" }?.isRejected == false)
    }

    @Test("Les erreurs de cle et de debit ne marquent pas le modele comme rejete")
    func otherErrorsDoNotReject() async throws {
        let mock = MockProvider(id: pa, displayName: "A", script: [.fail(.invalidAPIKey)], models: ["m"])
        let services = HubCoreServices(
            store: InMemoryCredentialStore(), transport: ScriptedTransport([]), replacingProviders: [mock],
            modelContainer: try HubCoreServices.makeContainer(storeURL: nil, inMemory: true), logSink: NullLogSink()
        )
        let conversation = try await services.chat.createConversation(providerID: pa, modelID: "m")
        #expect(await drain(await services.chat.send("x", in: conversation.id)) as? AIError == .invalidAPIKey)
        #expect(try await services.modelSettings.entries().isEmpty)
    }

    @Test("Modele par defaut : un modele masque n'est pas propose ; groupe entierement masque ignore")
    func defaultSkipsHidden() async throws {
        let rig = try Rig()
        try await rig.giveKey(pa)
        try await rig.giveKey(pb)
        try await rig.models.setHidden(providerID: pb, modelID: "b-1", hidden: true)
        try await rig.models.setHidden(providerID: pa, modelID: "a-1", hidden: true)
        let catalog = await rig.models.catalog()
        #expect(ModelCatalogService.defaultModel(in: catalog, lastUsed: (pa, "a-1"))?.id == "a-2")
        try await rig.models.setHidden(providerID: pa, modelID: "a-2", hidden: true)
        #expect(ModelCatalogService.defaultModel(in: await rig.models.catalog(), lastUsed: nil) == nil)
    }
}
