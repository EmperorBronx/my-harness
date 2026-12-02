import Foundation

/// Un modele tel que gere par l'utilisateur : fusion d'un modele publie par le fournisseur et/ou d'un reglage local.
public struct ManagedModel: Sendable, Hashable, Identifiable {
    public let providerID: ProviderID
    public let modelID: String
    /// Nom donne par le fournisseur (nil pour un modele purement manuel).
    public let providerName: String?
    /// Nom d'affichage choisi par l'utilisateur.
    public let customName: String?
    /// Vrai tant que le fournisseur ne publie pas ce modele (etiquette « Ajouté manuellement »).
    public let isManual: Bool
    public let isHidden: Bool
    /// Le fournisseur l'a refuse au dernier envoi.
    public let isRejected: Bool
    public let addedAt: Date?

    public var id: String { providerID.rawValue + "|" + ModelConfigRules.key(modelID) }
    /// Nom choisi, sinon nom du fournisseur, sinon identifiant.
    public var displayName: String { customName ?? providerName ?? modelID }
    public var info: ModelInfo { ModelInfo(id: modelID, displayName: displayName, providerID: providerID, isManual: isManual) }
}

/// Modeles d'un fournisseur, tels que proposes dans le selecteur (`models` : visibles) et dans Reglages (`entries` : tous).
public struct ProviderModels: Sendable, Hashable, Identifiable {
    public let provider: ProviderDescriptor
    /// Modeles visibles (non masques), dans l'ordre : fournisseur puis manuels par date d'ajout.
    public let models: [ModelInfo]
    /// Vrai si la liste vient de la liste de secours (aucune liste recuperee, aucun cache).
    public let isFallback: Bool
    public let hasKey: Bool
    /// Tous les modeles, masques compris.
    public let entries: [ManagedModel]
    /// Date de la liste fournisseur affichee (nil : jamais recuperee).
    public let fetchedAt: Date?
    /// Vrai si l'actualisation a echoue et que la derniere liste locale est affichee.
    public let isStale: Bool
    /// Cause de l'echec de la derniere actualisation, le cas echeant.
    public let refreshFailure: ChatFailureKind?
    public var id: ProviderID { provider.id }

    /// Age au-dela duquel Reglages actualise la liste a son ouverture (addendum 4, valeur de depart a confirmer).
    public static let refreshInterval: TimeInterval = 24 * 3600

    /// Vrai si la liste n'a jamais ete recuperee ou date de plus de 24 h (fournisseur avec cle seulement).
    public func needsRefresh(now: Date = .now) -> Bool {
        guard hasKey else { return false }
        guard let fetchedAt else { return true }
        return now.timeIntervalSince(fetchedAt) > Self.refreshInterval
    }

    public var manualCount: Int { entries.filter(\.isManual).count }
    public var hiddenCount: Int { entries.filter(\.isHidden).count }

    package init(
        provider: ProviderDescriptor, models: [ModelInfo], isFallback: Bool, hasKey: Bool = true, entries: [ManagedModel] = [],
        fetchedAt: Date? = nil, isStale: Bool = false, refreshFailure: ChatFailureKind? = nil
    ) {
        self.provider = provider
        self.models = models
        self.isFallback = isFallback
        self.hasKey = hasKey
        self.entries = entries
        self.fetchedAt = fetchedAt
        self.isStale = isStale
        self.refreshFailure = refreshFailure
    }

    /// Le modele (visible ou masque) d'un fournisseur.
    public func entry(for modelID: String) -> ManagedModel? {
        let key = ModelConfigRules.key(modelID)
        return entries.first { ModelConfigRules.key($0.modelID) == key }
    }
}

/// Catalogue des modeles. Seuls les fournisseurs ayant une cle sont proposes dans le selecteur (`catalog`) ;
/// Reglages voit tous les fournisseurs (`settingsCatalog`). La liste vient de l'API du fournisseur, memorisee localement avec sa date :
/// en cas d'echec, la derniere liste locale est reprise, sinon la liste de secours. Les modeles manuels s'y ajoutent a la lecture.
public actor ModelCatalogService {
    private struct Raw {
        var models: [ModelInfo]
        var isFallback: Bool
        var fetchedAt: Date?
        var failure: ChatFailureKind?
        var isStale: Bool
    }

    private let registry: ProviderRegistry
    private let credentials: CredentialsService
    private let store: ModelConfigStore?
    private var cache: [ProviderID: Raw] = [:]

    package init(registry: ProviderRegistry, credentials: CredentialsService, store: ModelConfigStore? = nil) {
        self.registry = registry
        self.credentials = credentials
        self.store = store
    }

    // MARK: Lecture

    /// Modeles proposes dans le Chat (fournisseurs avec cle). Interroge le reseau si la liste n'est pas deja en memoire.
    /// `forceRefresh` ignore la memoire de session.
    public func catalog(forceRefresh: Bool = false) async -> [ProviderModels] {
        await build(includeWithoutKey: false, network: .ifNeeded(force: forceRefresh))
    }

    /// Comme `catalog`, sans reseau : memoire de session, sinon dernier cache local. Pour afficher tout de suite (cache d'abord).
    public func cachedCatalog() async -> [ProviderModels] {
        await build(includeWithoutKey: false, network: .never)
    }

    /// Tous les fournisseurs (Reglages) ; ceux sans cle n'ont que leurs modeles manuels.
    public func settingsCatalog(forceRefresh: Bool = false, network: Bool = true) async -> [ProviderModels] {
        await build(includeWithoutKey: true, network: network ? .ifNeeded(force: forceRefresh) : .never)
    }

    /// Actualise la liste d'un fournisseur (bouton « Actualiser la liste »).
    public func refresh(_ provider: ProviderID) async -> ProviderModels? {
        await build(includeWithoutKey: true, network: .ifNeeded(force: true), only: provider).first
    }

    /// Oublie la memoire de session d'un fournisseur (apres ajout / suppression de cle). La suppression d'une cle vide aussi le cache local.
    public func invalidate(_ provider: ProviderID? = nil) async {
        if let provider { cache[provider] = nil } else { cache.removeAll() }
        for descriptor in await registry.descriptors() where provider == nil || provider == descriptor.id {
            if (try? await credentials.summary(for: descriptor.id)) == nil { try? await store?.clearList(providerID: descriptor.id) }
        }
    }

    private enum NetworkPolicy { case never, ifNeeded(force: Bool) }

    private func build(includeWithoutKey: Bool, network: NetworkPolicy, only: ProviderID? = nil) async -> [ProviderModels] {
        let entries = (try? await store?.entries()) ?? []
        var result: [ProviderModels] = []
        for descriptor in await registry.descriptors() where only == nil || only == descriptor.id {
            let hasKey = (try? await credentials.summary(for: descriptor.id)) != nil
            guard hasKey || includeWithoutKey else {
                cache[descriptor.id] = nil
                continue
            }
            var raw: Raw?
            if hasKey { raw = await loadRaw(descriptor, network: network) } else { cache[descriptor.id] = nil }
            result.append(Self.compose(descriptor, hasKey: hasKey, raw: raw, entries: entries.filter { $0.providerID == descriptor.id }))
        }
        return result
    }

    private func loadRaw(_ descriptor: ProviderDescriptor, network: NetworkPolicy) async -> Raw? {
        let force: Bool
        switch network {
        case .never:
            if let memory = cache[descriptor.id] { return memory }
            guard let stored = try? await store?.loadList(providerID: descriptor.id) else { return nil }
            let raw = Raw(models: stored.models, isFallback: false, fetchedAt: stored.fetchedAt, failure: nil, isStale: false)
            cache[descriptor.id] = raw
            return raw
        case .ifNeeded(let forced):
            force = forced
        }
        if !force, let memory = cache[descriptor.id], !memory.isFallback, memory.failure == nil { return memory }
        guard let provider = await registry.provider(for: descriptor.id) else { return nil }
        let raw: Raw
        do {
            let models = try await provider.listModels()
            guard !models.isEmpty else { throw AIError.malformedResponse("liste vide") }
            let now = Date.now
            try? await store?.saveList(providerID: descriptor.id, models: models, date: now)
            raw = Raw(models: models, isFallback: false, fetchedAt: now, failure: nil, isStale: false)
        } catch {
            let failure = ChatFailureKind(error: error)
            if let stored = try? await store?.loadList(providerID: descriptor.id) {
                raw = Raw(models: stored.models, isFallback: false, fetchedAt: stored.fetchedAt, failure: failure, isStale: true)
            } else {
                raw = Raw(models: provider.fallbackModels, isFallback: true, fetchedAt: nil, failure: failure, isStale: false)
            }
        }
        cache[descriptor.id] = raw
        return raw
    }

    /// Fusion fournisseur + reglages locaux (addendum, section 4). Fonction pure.
    private static func compose(_ descriptor: ProviderDescriptor, hasKey: Bool, raw: Raw?, entries: [ModelEntry]) -> ProviderModels {
        var byKey: [String: ModelEntry] = [:]
        for entry in entries { byKey[ModelConfigRules.key(entry.modelID)] = entry }
        var managed: [ManagedModel] = []
        var published: Set<String> = []
        for model in raw?.models ?? [] {
            let key = ModelConfigRules.key(model.id)
            guard published.insert(key).inserted else { continue }
            let entry = byKey[key]
            // Publie par le fournisseur : plus d'etiquette « manuel », nom choisi et masquage conserves.
            managed.append(ManagedModel(
                providerID: descriptor.id, modelID: model.id, providerName: model.displayName, customName: entry?.displayName,
                isManual: false, isHidden: entry?.isHidden ?? false, isRejected: entry?.isRejected ?? false, addedAt: entry?.addedAt
            ))
        }
        for entry in entries.filter(\.isManual).sorted(by: { $0.addedAt < $1.addedAt }) where !published.contains(ModelConfigRules.key(entry.modelID)) {
            managed.append(ManagedModel(
                providerID: descriptor.id, modelID: entry.modelID, providerName: nil, customName: entry.displayName,
                isManual: true, isHidden: entry.isHidden, isRejected: entry.isRejected, addedAt: entry.addedAt
            ))
        }
        return ProviderModels(
            provider: descriptor, models: managed.filter { !$0.isHidden }.map(\.info), isFallback: raw?.isFallback ?? false,
            hasKey: hasKey, entries: managed, fetchedAt: raw?.fetchedAt, isStale: raw?.isStale ?? false, refreshFailure: raw?.failure
        )
    }

    // MARK: Modeles manuels (CRUD)

    /// Identifiants (en minuscules) publies par le fournisseur d'apres la derniere liste connue (la liste de secours n'en fait pas partie).
    private func publishedIDs(_ provider: ProviderID) async -> Set<String> {
        if let raw = cache[provider] { return raw.isFallback ? [] : Set(raw.models.map { ModelConfigRules.key($0.id) }) }
        guard let stored = try? await store?.loadList(providerID: provider) else { return [] }
        return Set(stored.models.map { ModelConfigRules.key($0.id) })
    }

    private func requireStore() throws(ModelConfigError) -> ModelConfigStore {
        guard let store else { throw .storageFailed }
        return store
    }

    private func managed(_ provider: ProviderID, _ modelID: String) async -> ManagedModel? {
        await build(includeWithoutKey: true, network: .never, only: provider).first?.entry(for: modelID)
    }

    /// Ajoute un modele manuel. Aucun appel reseau : un identifiant inconnu n'est pas bloque ici (l'erreur du fournisseur s'affiche a l'envoi).
    @discardableResult
    public func addManualModel(providerID: ProviderID, modelID: String, displayName: String?) async throws(ModelConfigError) -> ManagedModel {
        let store = try requireStore()
        let entry = try await store.addManual(providerID: providerID, modelID: modelID, displayName: displayName, providerModelIDs: await publishedIDs(providerID))
        guard let result = await managed(providerID, entry.modelID) else { throw .notFound }
        return result
    }

    /// Modifie un modele manuel (identifiant compris). Les conversations existantes gardent l'ancien identifiant.
    @discardableResult
    public func updateManualModel(providerID: ProviderID, modelID: String, newModelID: String, displayName: String?) async throws(ModelConfigError) -> ManagedModel {
        let store = try requireStore()
        let entry = try await store.updateManual(
            providerID: providerID, currentModelID: modelID, newModelID: newModelID, displayName: displayName, providerModelIDs: await publishedIDs(providerID)
        )
        guard let result = await managed(providerID, entry.modelID) else { throw .notFound }
        return result
    }

    public func deleteManualModel(providerID: ProviderID, modelID: String) async throws(ModelConfigError) {
        try await requireStore().deleteManual(providerID: providerID, modelID: modelID)
    }

    /// Masque ou affiche un modele (recupere ou manuel). Reversible, sans confirmation.
    public func setHidden(providerID: ProviderID, modelID: String, hidden: Bool) async throws(ModelConfigError) {
        try await requireStore().setHidden(providerID: providerID, modelID: modelID, hidden: hidden)
    }

    // MARK: Choix par defaut

    /// Choix du modele d'une nouvelle conversation : le dernier utilise s'il est encore disponible, sinon le premier.
    public nonisolated func defaultModel(in catalog: [ProviderModels], lastUsed: (providerID: ProviderID, modelID: String)?) -> ModelInfo? {
        Self.defaultModel(in: catalog, lastUsed: lastUsed)
    }

    public static func defaultModel(in catalog: [ProviderModels], lastUsed: (providerID: ProviderID, modelID: String)?) -> ModelInfo? {
        if let lastUsed,
           let match = catalog.first(where: { $0.id == lastUsed.providerID })?.models.first(where: { $0.id == lastUsed.modelID }) {
            return match
        }
        return catalog.first(where: { !$0.models.isEmpty })?.models.first
    }
}
