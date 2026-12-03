import SwiftUI
import AppKit
import Observation
import HubCore

/// Etat de presentation du Chat. Aucune regle metier : tout passe par `HubCoreServices` (instantanes `Sendable`).
/// Exception documentee (ARCHITECTURE.md) : ce type porte l'etat transitoire d'affichage (generation en cours,
/// selection, recherche) que SwiftUI ne peut pas lire depuis la base.
@MainActor
@Observable
final class ChatModel {
    /// Reponse en cours de generation pour une conversation.
    struct Live: Equatable {
        var assistantID: UUID?
        var text: String = ""
    }

    struct Failure: Equatable {
        var kind: ChatFailureKind
        var date: Date = .now
    }

    private let services: HubCoreServices
    private let defaults: UserDefaults
    private static let selectionKey = "hub.selectedConversation"

    // Liste (cache local)
    private(set) var conversations: [ConversationSummary] = []
    private(set) var hasLoadedList = false
    private(set) var showsSkeleton = false
    private(set) var searchResults: [SearchResult]?
    var searchText = "" { didSet { if searchText != oldValue { searchChanged() } } }

    // Selection
    private(set) var selectedID: UUID?
    private(set) var current: ConversationSnapshot?

    // Comptes et modeles
    private(set) var configuredProviders: Set<ProviderID> = []
    private(set) var providerNames: [ProviderID: String] = [:]
    private(set) var catalog: [ProviderModels] = []
    private(set) var hasLoadedAccounts = false

    // Generation
    private(set) var live: [UUID: Live] = [:]
    private(set) var failures: [UUID: Failure] = [:]
    private var tasks: [UUID: Task<Void, Never>] = [:]
    private var retryAfterModelChange = false

    // Saisie
    private(set) var drafts: [UUID: String] = [:]
    /// Delai de regroupement des ecritures du brouillon (UserDefaults) : une ecriture par pause de frappe, pas une par touche.
    var draftPersistDelay: Duration = .milliseconds(600)
    private var draftTasks: [UUID: Task<Void, Never>] = [:]

    // Interface
    var pendingDeletion: ConversationSummary?
    var showModelPicker = false
    private(set) var composerFocusTick = 0
    private(set) var searchFocusTick = 0
    var alertMessage: String?
    private(set) var hasDismissedStoreWarning = false
    func dismissStoreWarning() { hasDismissedStoreWarning = true }
    /// Demonstration : retarde le chargement de la liste pour atteindre l'etat « squelettes ».
    var artificialListDelay: Duration = .zero

    private var searchTask: Task<Void, Never>?
    /// Appele apres chaque relecture de la liste : le modele des projets relit les rattachements (etiquettes de projet).
    var onListRefreshed: (@MainActor () async -> Void)?
    /// Appele a chaque changement de conversation selectionnee (efface le message ponctuel « projet retire »).
    var onSelectionChanged: (@MainActor (UUID?) -> Void)?

    init(services: HubCoreServices, defaults: UserDefaults = .standard) {
        self.services = services
        self.defaults = defaults
        // Un brouillon en attente est ecrit avant la fermeture de l'app.
        NotificationCenter.default.addObserver(forName: NSApplication.willTerminateNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.flushDrafts() }
        }
    }

    // MARK: Demarrage

    /// Appele une fois au lancement : reprise apres arret brutal, comptes, liste (cache local), selection restauree.
    func start() async {
        _ = try? await services.chat.recoverInterruptedMessages()
        await refreshAccounts()
        catalog = await services.models.cachedCatalog() // cache local d'abord : le selecteur et les noms sont prets sans reseau
        await refreshList()
        let saved = defaults.string(forKey: Self.selectionKey).flatMap(UUID.init(uuidString:))
        // Conversation restauree si elle existe encore, sinon la plus recente, sinon etat vide (SPEC 3.2).
        let target = conversations.first(where: { $0.id == saved })?.id ?? conversations.first?.id
        await select(target)
        Task { await refreshCatalog() }
    }

    // MARK: Comptes et modeles

    var canStartConversation: Bool { !configuredProviders.isEmpty }
    var hasNoAccount: Bool { hasLoadedAccounts && configuredProviders.isEmpty }

    /// - Parameter provider: fournisseur dont la cle vient d'etre enregistree ou supprimee.
    func accountsChanged(provider: ProviderID? = nil) async {
        await services.models.invalidate()
        await refreshAccounts()
        if let provider, configuredProviders.contains(provider) { releaseKeyFailures(of: provider) }
        await refreshCatalog()
    }

    /// Une cle de `provider` vient d'etre enregistree (apres un test reussi) : les echecs qui demandaient de l'ajouter ou de la
    /// remplacer proposent desormais « Reessayer ». L'echec n'est pas efface : la reponse manque toujours, et sans lui le bandeau
    /// dirait « Connexion interrompue ».
    private func releaseKeyFailures(of provider: ProviderID) {
        for (id, failure) in failures where failure.kind.concernsKey {
            guard conversations.first(where: { $0.id == id })?.providerID == provider else { continue }
            failures[id] = Failure(kind: .keyUpdated, date: failure.date)
        }
    }

    private func refreshAccounts() async {
        var configured: Set<ProviderID> = []
        var names: [ProviderID: String] = [:]
        for descriptor in await services.providers.descriptors() {
            names[descriptor.id] = descriptor.displayName
            if (try? await services.credentials.summary(for: descriptor.id)) != nil { configured.insert(descriptor.id) }
        }
        configuredProviders = configured
        providerNames = names
        hasLoadedAccounts = true
    }

    private func refreshCatalog() async {
        catalog = await services.models.catalog()
    }

    /// Un modele a ete ajoute, modifie, masque ou supprime dans Reglages : relecture locale (sans reseau).
    func modelsChanged() async {
        catalog = await services.models.cachedCatalog()
    }

    /// Fournisseurs sans cle (pied du selecteur : « Ajouter une cle d'API… »).
    var hasProviderWithoutKey: Bool { hasLoadedAccounts && configuredProviders.count < providerNames.count }

    /// Modele (visible ou masque) d'une conversation, tel que connu localement.
    func managedModel(for conversation: ConversationSummary) -> ManagedModel? {
        catalog.first { $0.id == conversation.providerID }?.entry(for: conversation.modelID)
    }

    func providerName(_ id: ProviderID) -> String { providerNames[id] ?? id.rawValue }

    func modelName(providerID: ProviderID, modelID: String) -> String {
        catalog.first { $0.id == providerID }?.entry(for: modelID)?.displayName ?? modelID
    }

    func modelName(for conversation: ConversationSummary) -> String {
        modelName(providerID: conversation.providerID, modelID: conversation.modelID)
    }

    // MARK: Liste

    func refreshList() async {
        let slowLoad = Task {
            try? await Task.sleep(for: .milliseconds(200)) // squelettes seulement au-dela de 200 ms (SPEC 5)
            if !Task.isCancelled { showsSkeleton = true }
        }
        if artificialListDelay > .zero { try? await Task.sleep(for: artificialListDelay) }
        do { conversations = try await services.chat.conversations() } catch { alertMessage = error.localizedDescription }
        slowLoad.cancel()
        showsSkeleton = false
        hasLoadedList = true
        if !trimmedQuery.isEmpty { await runSearch() }
        await onListRefreshed?()
    }

    /// Ouvre une conversation (depuis un projet) : recherche videe, liste relue, conversation selectionnee, focus dans la saisie.
    func open(_ id: UUID) async {
        searchText = ""
        await refreshList()
        await select(id)
        composerFocusTick += 1
    }

    private var trimmedQuery: String { searchText.trimmingCharacters(in: .whitespacesAndNewlines) }
    var isSearching: Bool { !trimmedQuery.isEmpty }

    private func searchChanged() {
        searchTask?.cancel()
        guard !trimmedQuery.isEmpty else { searchResults = nil; return }
        searchTask = Task {
            try? await Task.sleep(for: .milliseconds(150))
            guard !Task.isCancelled else { return }
            await runSearch()
            if let count = searchResults?.count, !Task.isCancelled {
                announce(String(localized: "\(count) conversations trouvées"))
            }
        }
    }

    private func runSearch() async {
        let query = trimmedQuery
        let results = (try? await services.chat.search(query)) ?? []
        if query == trimmedQuery { searchResults = results }
    }

    func focusSearch() { searchFocusTick += 1 }

    // MARK: Selection

    func select(_ id: UUID?) async {
        flushDrafts()
        selectedID = id
        onSelectionChanged?(id)
        if let id { defaults.set(id.uuidString, forKey: Self.selectionKey) } else { defaults.removeObject(forKey: Self.selectionKey) }
        guard let id else { current = nil; return }
        let snapshot = try? await services.chat.snapshot(of: id)
        guard selectedID == id else { return } // une selection plus recente a pris le relais
        current = snapshot
        if drafts[id] == nil { drafts[id] = services.drafts.draft(for: id) }
        if snapshot == nil { selectedID = nil }
    }

    func selectAdjacent(_ offset: Int) {
        let list = searchResults?.map(\.conversation) ?? conversations
        guard !list.isEmpty else { return }
        let index = list.firstIndex { $0.id == selectedID } ?? (offset > 0 ? -1 : list.count)
        let target = list[max(0, min(list.count - 1, index + offset))]
        Task { await select(target.id) }
    }

    private func reloadCurrent(_ id: UUID) async {
        guard selectedID == id else { return }
        current = try? await services.chat.snapshot(of: id)
    }

    // MARK: Creation / suppression

    func newConversation() {
        Task {
            do {
                let created = try await services.startNewConversation()
                searchText = ""
                await refreshList()
                await select(created.id)
                composerFocusTick += 1
            } catch ChatError.noModelAvailable {
                // Bouton et commande sont desactives sans cle ; rien a faire.
            } catch {
                alertMessage = error.localizedDescription
            }
        }
    }

    func requestDeletion(of id: UUID? = nil) {
        guard let id = id ?? selectedID else { return }
        pendingDeletion = conversations.first { $0.id == id } ?? current?.summary
    }

    func confirmDeletion() {
        guard let target = pendingDeletion else { return }
        Task { await delete(target.id) }
    }

    private func delete(_ id: UUID) async {
        do {
            try await services.chat.deleteConversation(id) // annule aussi la generation en cours
        } catch {
            alertMessage = error.localizedDescription
            return
        }
        drafts[id] = nil
        draftTasks[id]?.cancel()
        draftTasks[id] = nil
        services.drafts.setDraft("", for: id)
        live[id] = nil
        failures[id] = nil
        await refreshList()
        if selectedID == id { await select(conversations.first?.id) }
        announce(String(localized: "Conversation supprimée"))
    }

    // MARK: Modele

    func setModel(_ model: ModelInfo) {
        guard let id = selectedID, live[id] == nil else { return }
        showModelPicker = false
        let shouldRetry = retryAfterModelChange
        retryAfterModelChange = false
        Task {
            do {
                try await services.chat.setModel(id, providerID: model.providerID, modelID: model.id)
                failures[id] = nil
                await reloadCurrent(id)
                await refreshList()
                if shouldRetry { retry() }
            } catch { alertMessage = error.localizedDescription }
        }
    }

    /// Ouvre le selecteur depuis un bandeau d'erreur : le choix relance la requete (SPEC ecran 06).
    func changeModelFromBanner() {
        retryAfterModelChange = true
        showModelPicker = true
    }

    // MARK: Saisie

    func draft(for id: UUID) -> String { drafts[id] ?? "" }

    /// Le texte est a jour en memoire a chaque frappe ; l'ecriture disque est differee (debounce). Un brouillon vide est efface tout de suite.
    /// Risque : un secret colle dans le brouillon est stocke en clair dans UserDefaults (voir ARCHITECTURE.md).
    func setDraft(_ text: String, for id: UUID) {
        drafts[id] = text
        draftTasks[id]?.cancel()
        if text.isEmpty {
            draftTasks[id] = nil
            services.drafts.setDraft(text, for: id)
            return
        }
        draftTasks[id] = Task { [weak self, delay = draftPersistDelay] in
            try? await Task.sleep(for: delay)
            guard !Task.isCancelled else { return }
            self?.persistDraft(id)
        }
    }

    /// Ecrit immediatement les brouillons en attente (changement de conversation, fermeture de l'app).
    func flushDrafts() {
        for id in Array(draftTasks.keys) {
            draftTasks[id]?.cancel()
            persistDraft(id)
        }
    }

    private func persistDraft(_ id: UUID) {
        draftTasks[id] = nil
        guard let text = drafts[id] else { return } // conversation supprimee entre-temps
        services.drafts.setDraft(text, for: id)
    }

    // MARK: Generation

    /// Indicateur de la pastille d'une conversation (liste reduite) : generation en cours, sinon echec recent.
    func badgeState(for id: UUID) -> ConversationBadgeState {
        if live[id] != nil { return .generating }
        if failures[id] != nil { return .failed }
        return .normal
    }

    func isGenerating(_ id: UUID?) -> Bool { id.map { live[$0] != nil } ?? false }

    func send() {
        guard let id = selectedID, live[id] == nil else { return }
        let text = draft(for: id).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        setDraft("", for: id)
        begin(id, text: text)
    }

    func retry() {
        guard let id = selectedID, live[id] == nil else { return }
        begin(id, text: nil)
    }

    func stop() {
        guard let id = selectedID, live[id] != nil else { return }
        Task { await services.chat.cancel(conversationID: id) }
        announce(String(localized: "Génération arrêtée"))
    }

    private func begin(_ id: UUID, text: String?) {
        failures[id] = nil
        live[id] = Live()
        if let summary = current?.summary {
            announce(String(localized: "\(modelName(for: summary)) répond"))
        }
        let chat = services.chat
        tasks[id] = Task { [weak self] in
            let stream = if let text { await chat.send(text, in: id) } else { await chat.retry(in: id) }
            var outcome = Outcome.completed
            do {
                for try await event in stream {
                    guard let self else { return }
                    if case .cancelled = event { outcome = .cancelled }
                    await self.handle(event, in: id)
                }
            } catch {
                outcome = .failed
                self?.failures[id] = Failure(kind: ChatFailureKind(error: error))
                if case .modelNotFound = ChatFailureKind(error: error) { await self?.modelsChanged() } // etiquette « Rejeté… »
            }
            await self?.finish(id, outcome: outcome)
        }
    }

    private enum Outcome { case completed, cancelled, failed }

    private func handle(_ event: ChatEvent, in id: UUID) async {
        switch event {
        case .userMessageSaved:
            await reloadCurrent(id)
        case .assistantMessageStarted(let message):
            live[id]?.assistantID = message.id
            await reloadCurrent(id)
        case .delta(let piece):
            live[id]?.text += piece
        case .completed, .cancelled:
            break
        }
    }

    private func finish(_ id: UUID, outcome: Outcome) async {
        live[id] = nil
        tasks[id] = nil
        let wasRejected = current?.id == id ? current.flatMap { managedModel(for: $0.summary)?.isRejected } == true : false
        await reloadCurrent(id)
        if outcome == .completed, wasRejected { await modelsChanged() } // le rejet est efface cote HubCore apres un envoi reussi
        await refreshList()
        if outcome == .completed, selectedID == id {
            announce(String(localized: "Réponse terminée"))
        }
        if selectedID == id { composerFocusTick += 1 }
    }

    // MARK: Presentation des erreurs

    /// Echec a afficher pour la conversation (generation recente, cle absente, ou reprise apres arret brutal).
    func failure(for conversation: ConversationSnapshot) -> Failure? {
        let id = conversation.id
        guard live[id] == nil else { return nil }
        if hasLoadedAccounts, !configuredProviders.contains(conversation.summary.providerID) {
            return Failure(kind: .keyMissing)
        }
        if let failure = failures[id] { return failure }
        if let last = conversation.messages.last, last.role == .assistant, last.status == .failed {
            // Apres relancement : le fournisseur avait refuse ce modele au dernier envoi (reglage local « rejete »).
            if managedModel(for: conversation.summary)?.isRejected == true { return Failure(kind: .modelNotFound(detail: "")) }
            return Failure(kind: .network) // « Connexion interrompue » apres relancement (SPEC 3.2)
        }
        return nil
    }

    /// Vrai si la derniere reponse est arretee ou en echec (Reessayer propose).
    func canRetryLast(in conversation: ConversationSnapshot) -> Bool {
        guard live[conversation.id] == nil, let last = conversation.messages.last else { return false }
        return (last.role == .assistant && (last.status == .cancelled || last.status == .failed)) || last.role == .user
    }
}
