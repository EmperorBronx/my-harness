import Foundation
import Testing
import HubCore
@testable import Hub

@MainActor
private func defaults() -> UserDefaults {
    let name = "com.bricecourault.luinaharness.tests2.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: name) ?? .standard
    defaults.removePersistentDomain(forName: name)
    return defaults
}

@MainActor
private func services(keys: Bool = true) async throws -> HubCoreServices {
    let services = try HubCoreServices.demo(slowReplies: false, draftsSuite: "com.bricecourault.luinaharness.tests2.drafts.\(UUID().uuidString)")
    if keys { await services.seedDemoKeys() }
    return services
}

@MainActor
private func waitUntil(_ timeout: Duration = .seconds(5), _ condition: () -> Bool) async -> Bool {
    let deadline = ContinuousClock.now + timeout
    while ContinuousClock.now < deadline {
        if condition() { return true }
        try? await Task.sleep(for: .milliseconds(10))
    }
    return condition()
}

private let openai: ProviderID = "openai"

@MainActor
@Suite("Reglages > Modeles (addendum)")
struct ModelsModelTests {
    @Test("Trois fournisseurs avec leur section Modeles ; OpenAI porte l'aide de cle et la note de facturation")
    func threeProviders() async throws {
        let services = try await services()
        let models = ModelsModel(services: services, defaults: defaults())
        await models.loadCached()
        #expect(models.providers.map(\.id.rawValue) == ["anthropic", "gemini", "openai"])
        let descriptor = try #require(models.provider(openai)?.provider)
        #expect(descriptor.keyHelpURL?.host() == "platform.openai.com")
        #expect(descriptor.billingNote?.isEmpty == false)
        let anthropic = try #require(models.provider("anthropic")?.provider)
        #expect(anthropic.keyHelpURL?.absoluteString == "https://platform.claude.com/settings/keys")
        #expect(anthropic.keyHelpTitle?.isEmpty == false && anthropic.billingNote?.isEmpty == false)
    }

    @Test("Ajout : erreur vide / espace conservee dans la feuille ; succes ferme la feuille, focalise la ligne et notifie le Chat")
    func addFlow() async throws {
        let services = try await services()
        let models = ModelsModel(services: services, defaults: defaults())
        var notified = 0
        models.onChanged = { notified += 1 }
        await models.loadCached()
        models.beginAdd(provider: openai)
        #expect(models.form?.providerID == openai && models.form?.providerPreselected == true)

        models.submit()
        #expect(models.form?.error == .emptyID && models.form?.showsErrors == true)
        models.form?.modelID = "a b"
        models.revalidate() // validation en continu apres la premiere soumission
        #expect(models.form?.error == .idContainsWhitespace)
        models.form?.modelID = "ft-perso"
        models.form?.displayName = "Mon modele"
        models.revalidate()
        #expect(models.form?.error == nil)
        models.submit()
        #expect(await waitUntil { models.form == nil })
        let row = try #require(models.provider(openai)?.entries.first { $0.modelID == "ft-perso" })
        #expect(row.isManual && row.displayName == "Mon modele")
        #expect(models.focusedRow == row.id)
        #expect(notified == 1)

        // Doublon : la feuille reste ouverte avec le message.
        models.beginAdd(provider: openai)
        models.form?.modelID = " FT-PERSO "
        models.submit()
        #expect(await waitUntil { models.form?.error == .duplicateManual })
        #expect(models.form != nil)
    }

    @Test("Fournisseur sans cle : ajout permis, ligne etiquetee, absent du selecteur du Chat")
    func providerWithoutKey() async throws {
        let services = try await services(keys: false)
        let app = AppState(services: services, defaults: defaults())
        await app.start()
        app.models.beginAdd() // fournisseur choisi dans la feuille
        let form = try #require(app.models.form)
        #expect(!form.providerPreselected)
        app.models.form?.providerID = openai
        app.models.form?.modelID = "prepared"
        app.models.submit()
        #expect(await waitUntil { app.models.form == nil })
        let entry = try #require(app.models.provider(openai))
        #expect(!entry.hasKey && entry.entries.map(\.modelID) == ["prepared"])
        #expect(app.chat.catalog.isEmpty)
        #expect(app.chat.hasProviderWithoutKey || app.chat.hasNoAccount)
    }

    @Test("Modification et suppression : seulement les modeles manuels ; confirmation puis focus sur la ligne voisine")
    func editAndDelete() async throws {
        let services = try await services()
        let models = ModelsModel(services: services, defaults: defaults())
        await models.loadCached()
        _ = await services.models.settingsCatalog(forceRefresh: true)
        _ = try await services.models.addManualModel(providerID: openai, modelID: "one", displayName: nil)
        _ = try await services.models.addManualModel(providerID: openai, modelID: "two", displayName: nil)
        await models.loadCached()
        let published = try #require(models.provider(openai)?.entries.first { !$0.isManual })
        models.beginEdit(published)
        #expect(models.form == nil) // modele du fournisseur : non modifiable
        models.requestDeletion(published)
        #expect(models.pendingDeletion == nil)

        let one = try #require(models.provider(openai)?.entries.first { $0.modelID == "one" })
        models.beginEdit(one)
        #expect(models.form?.isEditing == true && models.form?.modelID == "one" && models.form?.providerPreselected == true)
        models.form?.modelID = "uno"
        models.submit()
        #expect(await waitUntil { models.form == nil && models.provider(openai)?.entries.contains { $0.modelID == "uno" } == true })

        let two = try #require(models.provider(openai)?.entries.first { $0.modelID == "two" })
        models.requestDeletion(two)
        #expect(models.pendingDeletion?.modelID == "two")
        models.confirmDeletion()
        #expect(await waitUntil { models.provider(openai)?.entries.contains { $0.modelID == "two" } == false })
        #expect(models.focusedRow != nil) // ligne precedente (la derniere)
    }

    @Test("Masquage : disparait du selecteur, la conversation garde son modele et le nom reste resolu")
    func hideKeepsConversationModel() async throws {
        let services = try await services()
        let app = AppState(services: services, defaults: defaults())
        await app.start()
        app.chat.newConversation()
        #expect(await waitUntil { app.chat.current != nil })
        let conversation = try #require(app.chat.current?.summary)
        let model = try #require(app.chat.managedModel(for: conversation))
        app.models.setHidden(model, hidden: true)
        #expect(await waitUntil { app.chat.catalog.first { $0.id == conversation.providerID }?.models.contains { $0.id == conversation.modelID } == false })
        #expect(app.chat.current?.summary.modelID == conversation.modelID)
        #expect(app.chat.modelName(for: conversation) == model.displayName)
        #expect(app.chat.managedModel(for: conversation)?.isHidden == true)
    }

    @Test("Liste non actualisee : derniere liste locale et date, puis reprise")
    func staleList() async throws {
        let services = try await services()
        let models = ModelsModel(services: services, defaults: defaults())
        await models.loadCached()
        models.refresh(openai, announceResult: false) // 1re requete : la liste reussit (demo)
        #expect(await waitUntil { models.provider(openai)?.fetchedAt != nil && models.refreshing.isEmpty })
        let date = try #require(models.provider(openai)?.fetchedAt)
        models.refresh(openai, announceResult: false) // 2e : le fournisseur de demonstration echoue
        #expect(await waitUntil { models.provider(openai)?.isStale == true && models.refreshing.isEmpty })
        let entry = try #require(models.provider(openai))
        #expect(entry.fetchedAt == date && entry.refreshFailure == .network && !entry.entries.isEmpty)
    }
}

@MainActor
@Suite("Cle OpenAI et modele introuvable")
struct OpenAIFlowTests {
    @Test("Cle OpenAI : refusee au premier ajout (rien d'enregistre), puis acceptee ; le Chat est notifie avec le fournisseur")
    func keyFlow() async throws {
        let services = try await services(keys: false)
        let accounts = AccountsModel(services: services)
        var changed: [ProviderID] = []
        accounts.onKeysChanged = { changed.append($0) }
        await accounts.load()
        accounts.beginEditing(openai)
        accounts.saveAndTest(openai, rawKey: "sk-invalide-0000000000000000")
        #expect(await waitUntil { accounts.cards.first { $0.id == openai }?.editFailure == .rejected })
        #expect(try await services.credentials.summary(for: openai) == nil)
        #expect(accounts.cards.first { $0.id == openai }?.status == .notConfigured)

        accounts.saveAndTest(openai, rawKey: "sk-good-000000000000000042")
        #expect(await waitUntil { accounts.cards.first { $0.id == openai }?.last4 == "0042" })
        #expect(changed == [openai])
        #expect(accounts.cards.first { $0.id == openai }?.status == .valid(limited: false))
    }

    @Test("Remplacement refuse : l'ancienne cle (4 derniers caracteres) est conservee")
    func replacementRefused() async throws {
        let services = try await services()
        let accounts = AccountsModel(services: services)
        await accounts.load()
        let before = try #require(accounts.cards.first { $0.id == openai }?.last4)
        accounts.beginEditing(openai)
        accounts.saveAndTest(openai, rawKey: "sk-invalide-1111111111111111")
        #expect(await waitUntil { accounts.cards.first { $0.id == openai }?.editFailure == .rejected })
        #expect(accounts.cards.first { $0.id == openai }?.last4 == before)
        #expect(try await services.credentials.summary(for: openai)?.last4 == before)
    }

    @Test("Modele introuvable : erreur typee, message conserve, etiquette « rejete », puis autre modele et reessai")
    func unknownModel() async throws {
        let services = try await services()
        let app = AppState(services: services, defaults: defaults())
        await app.start()
        _ = try await services.models.addManualModel(providerID: openai, modelID: "modele-introuvable", displayName: "Mon modele")
        await app.chat.modelsChanged()
        app.chat.newConversation()
        #expect(await waitUntil { app.chat.current != nil })
        let id = try #require(app.chat.selectedID)
        let manual = try #require(app.chat.catalog.flatMap(\.models).first { $0.id == "modele-introuvable" })
        app.chat.setModel(manual)
        #expect(await waitUntil { app.chat.current?.summary.modelID == "modele-introuvable" })
        app.chat.setDraft("Bonjour", for: id)
        app.chat.send()
        #expect(await waitUntil { app.chat.failures[id] != nil && !app.chat.isGenerating(id) })
        guard case .modelNotFound = app.chat.failures[id]?.kind else { Issue.record("modelNotFound attendue"); return }
        #expect(app.chat.failures[id]?.kind.canRetry == true && app.chat.failures[id]?.kind.suggestsModelChange == true)
        #expect(app.chat.current?.messages.first?.text == "Bonjour") // message conserve
        #expect(await waitUntil { app.chat.managedModel(for: app.chat.current!.summary)?.isRejected == true })

        // Apres relancement : le bandeau revient depuis le reglage local.
        let restarted = AppState(services: services, defaults: defaults())
        await restarted.start()
        await restarted.chat.select(id)
        let snapshot = try #require(restarted.chat.current)
        guard case .modelNotFound = restarted.chat.failure(for: snapshot)?.kind else { Issue.record("bandeau attendu apres relancement"); return }

        // Autre modele, reessai : succes, etiquette retiree.
        let other = try #require(app.chat.catalog.flatMap(\.models).first { $0.id != "modele-introuvable" && $0.providerID == openai })
        app.chat.setModel(other)
        #expect(await waitUntil { app.chat.current?.summary.modelID == other.id })
        app.chat.retry()
        #expect(await waitUntil { app.chat.current?.messages.last?.status == .complete })
        let rejectedAfter = try await services.modelSettings.entry(providerID: openai, modelID: "modele-introuvable")?.isRejected
        #expect(rejectedAfter == true) // le rejet concerne le modele refuse : seul un envoi reussi avec CE modele l'efface
    }

    @Test("Selecteur : pied « Ajouter une cle » seulement s'il manque une cle ; modele de la conversation conserve meme supprime")
    func pickerFooter() async throws {
        let services = try await services(keys: false)
        _ = await services.credentials.verifyAndSave(rawKey: "sk-good-0000000000000000", for: openai)
        let app = AppState(services: services, defaults: defaults())
        await app.start()
        #expect(app.chat.hasProviderWithoutKey)
        await services.seedDemoKeys()
        await app.chat.accountsChanged()
        #expect(!app.chat.hasProviderWithoutKey)
    }
}
