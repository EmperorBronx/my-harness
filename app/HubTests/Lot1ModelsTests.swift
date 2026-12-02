import Foundation
import Testing
import HubCore
@testable import Hub

@MainActor
private func makeDefaults() -> UserDefaults {
    let name = "com.bricecourault.luinaharness.tests.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: name) ?? .standard
    defaults.removePersistentDomain(forName: name)
    return defaults
}

@MainActor
private func makeServices() throws -> HubCoreServices {
    try HubCoreServices.demo(slowReplies: false, draftsSuite: "com.bricecourault.luinaharness.tests.drafts.\(UUID().uuidString)")
}

/// Attend qu'une condition d'etat soit vraie (sans horloge fixe : sondage borne).
@MainActor
private func waitUntil(_ timeout: Duration = .seconds(5), _ condition: () -> Bool) async -> Bool {
    let deadline = ContinuousClock.now + timeout
    while ContinuousClock.now < deadline {
        if condition() { return true }
        try? await Task.sleep(for: .milliseconds(10))
    }
    return condition()
}

@MainActor
@Suite("Navigation et restauration (US-01)")
struct NavigationTests {
    @Test("Section : valeur inconnue ou retiree -> Chat")
    func restoreSection() {
        #expect(AppSection(restoring: nil) == .chat)
        #expect(AppSection(restoring: "n'existe-plus") == .chat)
        #expect(AppSection(restoring: "notes") == .notes)
    }

    // Lot 4a-4 (addendum projets §1.3) : Projets n'est plus « Bientot » ; seuls Mails et Notes le restent.
    @Test("Les 4 sections ont un raccourci ⌘1 a ⌘4, dans l'ordre ; seuls Mails et Notes sont « bientot »")
    func shortcuts() {
        #expect(AppSection.allCases.map(\.shortcut.character) == ["1", "2", "3", "4"])
        #expect(AppSection.allCases.filter { !$0.isAvailable } == [.mail, .notes])
    }

    @Test("Section, inspecteur et barre laterale sont persistes et restaures")
    func persistence() throws {
        let defaults = makeDefaults()
        let first = AppState(services: try makeServices(), defaults: defaults)
        #expect(first.section == .chat && !first.showInspector && first.sidebarVisibility == .all)
        first.navigate(to: .notes)
        first.showInspector = true
        first.sidebarVisibility = .detailOnly

        let second = AppState(services: try makeServices(), defaults: defaults)
        #expect(second.section == .notes)
        #expect(second.showInspector)
        #expect(second.sidebarVisibility == .detailOnly)
    }
}

@MainActor
@Suite("Chat : liste, selection, envoi (US-03, US-04)")
struct ChatModelTests {
    private func readyModel(keys: Bool = true) async throws -> (ChatModel, HubCoreServices, UserDefaults) {
        let services = try makeServices()
        if keys { await services.seedDemoKeys() }
        let defaults = makeDefaults()
        let model = ChatModel(services: services, defaults: defaults)
        await model.start()
        return (model, services, defaults)
    }

    @Test("Sans cle : pas de conversation possible (etat non configure)")
    func noKey() async throws {
        let (model, _, _) = try await readyModel(keys: false)
        #expect(model.hasNoAccount)
        #expect(!model.canStartConversation)
        #expect(model.conversations.isEmpty && model.current == nil)
    }

    @Test("Demarrage : la liste est lue du cache local ; la conversation la plus recente est ouverte")
    func startReadsCache() async throws {
        let services = try makeServices()
        await services.seedDemoKeys()
        await services.seedDemoConversations()
        let model = ChatModel(services: services, defaults: makeDefaults())
        await model.start()
        #expect(model.conversations.count == 3)
        #expect(model.selectedID == model.conversations.first?.id)
        #expect(model.current?.id == model.selectedID)
    }

    @Test("Restauration : la conversation memorisee est reouverte ; si elle n'existe plus -> la plus recente")
    func restoreSelection() async throws {
        let services = try makeServices()
        await services.seedDemoKeys()
        await services.seedDemoConversations()
        let defaults = makeDefaults()
        let first = ChatModel(services: services, defaults: defaults)
        await first.start()
        let last = try #require(first.conversations.last)
        await first.select(last.id)

        let second = ChatModel(services: services, defaults: defaults)
        await second.start()
        #expect(second.selectedID == last.id)

        defaults.set(UUID().uuidString, forKey: "hub.selectedConversation")
        let third = ChatModel(services: services, defaults: defaults)
        await third.start()
        #expect(third.selectedID == third.conversations.first?.id)
    }

    @Test("Reprise apres arret brutal appelee au demarrage : la reponse « en cours » devient un echec affichable")
    func recoveryAtLaunch() async throws {
        let services = try makeServices()
        await services.seedDemoKeys()
        let store = ConversationStore(modelContainer: services.modelContainer)
        let c = try await store.createConversation(providerID: "anthropic", modelID: "demo-claude-sonnet", title: "Interrompue")
        try await store.appendMessage(to: c.id, role: .user, text: "Salut")
        try await store.appendMessage(to: c.id, role: .assistant, text: "début", status: .streaming)
        let model = ChatModel(services: services, defaults: makeDefaults())
        await model.start()
        let current = try #require(model.current)
        #expect(current.messages.last?.status == .failed)
        #expect(model.failure(for: current)?.kind == .network) // « Connexion interrompue »
    }

    @Test("Envoi : streaming, message persiste, titre automatique, puis etat final")
    func sendFlow() async throws {
        let (model, services, _) = try await readyModel()
        model.newConversation()
        #expect(await waitUntil { model.current != nil })
        let id = try #require(model.selectedID)
        model.setDraft("Parle-moi de Swift et de la concurrence stricte", for: id)
        model.send()
        #expect(model.isGenerating(id))
        #expect(model.draft(for: id).isEmpty)
        #expect(await waitUntil { !model.isGenerating(id) && model.current?.messages.last?.status == .complete })
        let snapshot = try #require(try await services.chat.snapshot(of: id))
        #expect(snapshot.messages.map(\.role) == [.user, .assistant])
        #expect(snapshot.summary.title == "Parle-moi de Swift et de la concurrence stricte")
        #expect(model.failure(for: snapshot) == nil)
    }

    @Test("Erreur reseau : texte partiel conserve, bandeau reseau, Reessayer sans dupliquer")
    func networkError() async throws {
        let (model, _, _) = try await readyModel()
        model.newConversation()
        #expect(await waitUntil { model.current != nil })
        let id = try #require(model.selectedID)
        model.setDraft("test /reseau", for: id)
        model.send()
        #expect(await waitUntil { !model.isGenerating(id) && model.failures[id] != nil })
        let current = try #require(model.current)
        #expect(model.failure(for: current)?.kind == .network)
        #expect(current.messages.last?.text.isEmpty == false)
        model.retry()
        #expect(await waitUntil { !model.isGenerating(id) && model.failures[id] != nil })
        #expect(model.current?.messages.filter { $0.role == .user }.count == 1)
    }

    @Test("Quota, cle refusee : kinds distincts ; Changer de modele relance")
    func quotaAndKey() async throws {
        let (model, services, _) = try await readyModel()
        model.newConversation()
        #expect(await waitUntil { model.current != nil })
        let id = try #require(model.selectedID)
        model.setDraft("x /quota", for: id)
        model.send()
        #expect(await waitUntil { model.failures[id]?.kind == .quota })
        #expect(model.failures[id]?.kind.isWarning == true)
        model.setDraft("x /cle", for: id)
        model.send()
        #expect(await waitUntil { model.failures[id]?.kind == .keyRejected })
        #expect(model.failures[id]?.kind.canRetry == false)

        let catalog = await services.models.catalog()
        let other = try #require(catalog.flatMap(\.models).first { $0.id != model.current?.summary.modelID })
        model.setModel(other)
        #expect(await waitUntil { model.current?.summary.modelID == other.id })
    }

    @Test("Arret : texte partiel conserve avec le statut « arretee »")
    func stop() async throws {
        let services = try HubCoreServices.demo(slowReplies: true, draftsSuite: "com.bricecourault.luinaharness.tests.drafts.\(UUID().uuidString)")
        await services.seedDemoKeys()
        let model = ChatModel(services: services, defaults: makeDefaults())
        await model.start()
        model.newConversation()
        #expect(await waitUntil { model.current != nil })
        let id = try #require(model.selectedID)
        model.setDraft("x /long", for: id)
        model.send()
        #expect(await waitUntil { !(model.live[id]?.text.isEmpty ?? true) })
        model.stop()
        #expect(await waitUntil { !model.isGenerating(id) && model.current?.messages.last?.status == .cancelled })
        #expect(model.current?.messages.last?.text.isEmpty == false)
        #expect(model.failure(for: try #require(model.current)) == nil)
        #expect(model.canRetryLast(in: try #require(model.current)))
    }

    @Test("Nouvelle conversation repetee = une seule ; modele par defaut = dernier utilise")
    func newConversationAndDefaultModel() async throws {
        let (model, services, _) = try await readyModel()
        model.newConversation()
        model.newConversation()
        #expect(await waitUntil { model.current != nil })
        try? await Task.sleep(for: .milliseconds(200))
        #expect(model.conversations.count == 1)

        // Dernier modele utilise : Gemini Flash apres un echange.
        let id = try #require(model.selectedID)
        let flash = try #require(await services.models.catalog().flatMap(\.models).first { $0.id == "demo-gemini-flash" })
        model.setModel(flash)
        #expect(await waitUntil { model.current?.summary.modelID == flash.id })
        model.setDraft("bonjour", for: id)
        model.send()
        #expect(await waitUntil { !model.isGenerating(id) && model.current?.messages.last?.status == .complete })
        model.newConversation()
        #expect(await waitUntil { model.conversations.count == 2 && model.current?.messages.isEmpty == true })
        #expect(model.current?.summary.modelID == "demo-gemini-flash")
    }

    @Test("Recherche : resultats, aucun resultat, vidage")
    func search() async throws {
        let services = try makeServices()
        await services.seedDemoKeys()
        await services.seedDemoConversations()
        let model = ChatModel(services: services, defaults: makeDefaults())
        await model.start()
        model.searchText = "migration"
        #expect(await waitUntil { model.searchResults?.count == 1 })
        model.searchText = "zzzz"
        #expect(await waitUntil { model.searchResults?.isEmpty == true })
        model.searchText = ""
        #expect(model.searchResults == nil && !model.isSearching)
    }

    @Test("Suppression avec confirmation : rien ne change avant confirmation ; la suivante est selectionnee")
    func deletion() async throws {
        let services = try makeServices()
        await services.seedDemoKeys()
        await services.seedDemoConversations()
        let model = ChatModel(services: services, defaults: makeDefaults())
        await model.start()
        let target = try #require(model.selectedID)
        model.requestDeletion()
        #expect(model.pendingDeletion?.id == target)
        #expect(model.conversations.count == 3)
        model.confirmDeletion()
        #expect(await waitUntil { model.conversations.count == 2 })
        #expect(model.selectedID != target && model.selectedID == model.conversations.first?.id)
    }

    @Test("Brouillons : conserves par conversation")
    func drafts() async throws {
        let services = try makeServices()
        await services.seedDemoKeys()
        await services.seedDemoConversations()
        let model = ChatModel(services: services, defaults: makeDefaults())
        await model.start()
        let a = try #require(model.conversations.first?.id)
        let b = try #require(model.conversations.last?.id)
        model.setDraft("brouillon A", for: a)
        await model.select(b)
        #expect(model.draft(for: b).isEmpty)
        await model.select(a)
        #expect(model.draft(for: a) == "brouillon A")
        #expect(services.drafts.draft(for: a) == "brouillon A")
    }

    @Test("Cle supprimee : la conversation affiche « cle manquante » (Reessayer indisponible)")
    func keyRemoved() async throws {
        let (model, services, _) = try await readyModel()
        model.newConversation()
        #expect(await waitUntil { model.current != nil })
        let id = try #require(model.selectedID)
        model.setDraft("salut", for: id)
        model.send()
        #expect(await waitUntil { !model.isGenerating(id) && model.current?.messages.last?.status == .complete })
        let providerID = try #require(model.current?.summary.providerID)
        try await services.credentials.delete(for: providerID)
        await model.accountsChanged()
        let kind = model.failure(for: try #require(model.current))?.kind
        #expect(kind == .keyMissing)
        #expect(kind?.canRetry == false)
    }
}

@MainActor
@Suite("Reglages > Comptes IA (US-02)")
struct AccountsModelTests {
    private func model() async throws -> (AccountsModel, HubCoreServices) {
        let services = try makeServices()
        let model = AccountsModel(services: services)
        await model.load()
        return (model, services)
    }

    private func card(_ model: AccountsModel, _ id: ProviderID) -> AccountsModel.Card? { model.cards.first { $0.id == id } }

    @Test("Un bloc par fournisseur, non configures au depart")
    func initial() async throws {
        let (model, _) = try await model()
        #expect(model.cards.map(\.id.rawValue) == ["anthropic", "gemini", "openai"])
        #expect(model.cards.allSatisfy { $0.status == .notConfigured && $0.last4 == nil })
    }

    @Test("Test echoue a l'ajout : cle refusee, rien d'enregistre ; puis cle valide : 4 derniers caracteres")
    func addFlow() async throws {
        let (model, services) = try await model()
        model.beginEditing("anthropic")
        model.saveAndTest("anthropic", rawKey: "sk-ant-demo-invalide-0000")
        #expect(card(model, "anthropic")?.status == .testing)
        #expect(await waitUntil { card(model, "anthropic")?.editFailure == .rejected })
        #expect(card(model, "anthropic")?.last4 == nil)
        #expect(try await services.credentials.summary(for: "anthropic") == nil)

        model.saveAndTest("anthropic", rawKey: "sk-ant-demo-secret-a9Qx")
        #expect(await waitUntil { card(model, "anthropic")?.status == .valid(limited: false) })
        #expect(card(model, "anthropic")?.last4 == "a9Qx")
        #expect(card(model, "anthropic")?.isEditing == false)
        #expect(!"\(model.cards)".contains("secret"))
    }

    @Test("Hors ligne -> non verifiee ; delai ; limite -> valide avec avertissement")
    func inconclusiveAndLimited() async throws {
        let (model, _) = try await model()
        model.beginEditing("gemini")
        model.saveAndTest("gemini", rawKey: "AIza-demo-reseau-1111")
        #expect(await waitUntil { card(model, "gemini")?.editFailure == .unreachable })
        model.saveAndTest("gemini", rawKey: "AIza-demo-limite-2222")
        #expect(await waitUntil { card(model, "gemini")?.status == .valid(limited: true) })
    }

    @Test("Remplacement refuse : l'ancienne cle est conservee ; test d'une cle stockee ; suppression")
    func replaceTestDelete() async throws {
        let (model, services) = try await model()
        model.saveAndTest("anthropic", rawKey: "sk-ant-demo-old-1111")
        #expect(await waitUntil { card(model, "anthropic")?.last4 == "1111" })

        model.beginEditing("anthropic")
        model.saveAndTest("anthropic", rawKey: "sk-ant-demo-invalide-2222")
        #expect(await waitUntil { card(model, "anthropic")?.editFailure == .rejected })
        #expect(card(model, "anthropic")?.last4 == "1111")
        #expect(card(model, "anthropic")?.status == .valid(limited: false)) // statut restaure
        model.cancelEditing("anthropic")

        model.test("anthropic")
        #expect(card(model, "anthropic")?.status == .testing)
        #expect(await waitUntil { card(model, "anthropic")?.status == .valid(limited: false) })

        model.delete("anthropic")
        #expect(await waitUntil { card(model, "anthropic")?.status == .notConfigured })
        #expect(try await services.credentials.summary(for: "anthropic") == nil)
    }

    @Test("Annuler un test en cours restaure l'etat precedent")
    func cancelTest() async throws {
        let (model, _) = try await model()
        model.beginEditing("gemini")
        model.saveAndTest("gemini", rawKey: "AIza-demo-lent-3333") // le mock attend 30 s
        #expect(card(model, "gemini")?.status == .testing)
        model.cancelTest("gemini")
        #expect(await waitUntil { card(model, "gemini")?.status == .notConfigured })
        #expect(card(model, "gemini")?.editFailure == nil)
    }

    @Test("Un changement de cle previent le Chat")
    func notifiesChat() async throws {
        let services = try makeServices()
        let app = AppState(services: services, defaults: makeDefaults())
        await app.chat.start()
        #expect(app.chat.hasNoAccount)
        await app.accounts.load()
        app.accounts.saveAndTest("gemini", rawKey: "AIza-demo-ok-4444")
        #expect(await waitUntil { app.chat.canStartConversation })
        #expect(await waitUntil { app.chat.catalog.map(\.id.rawValue) == ["gemini"] })
    }
}

@Suite("Dates relatives")
struct RelativeDayTests {
    @Test("Aujourd'hui = heure ; hier = « Hier » ; avant = jour et mois")
    func labels() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        #expect(RelativeDay.short(now, now: now, calendar: calendar) == now.formatted(date: .omitted, time: .shortened))
        #expect(RelativeDay.short(now.addingTimeInterval(-86_400), now: now, calendar: calendar) == String(localized: "Hier"))
        #expect(RelativeDay.short(now.addingTimeInterval(-5 * 86_400), now: now, calendar: calendar) != String(localized: "Hier"))
    }
}
