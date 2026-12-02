import SwiftUI
import Observation
import HubCore

/// Etat de presentation de Reglages > Modeles (addendum 2 a 5). Les regles (validation, doublons, fusion, cache, delai de 24 h)
/// sont dans HubCore (`ModelCatalogService`, `ModelConfigRules`) ; ce type ne suit que l'etat des sections, de la feuille et des taches.
@MainActor
@Observable
final class ModelsModel {
    /// Feuille d'ajout / modification.
    struct Form: Identifiable, Equatable {
        enum Mode: Equatable {
            case add
            case edit(ManagedModel)
        }
        let id = UUID()
        var mode: Mode
        var providerID: ProviderID
        var modelID = ""
        var displayName = ""
        /// Erreur a afficher (apres la premiere soumission, puis en continu).
        var error: ModelConfigError?
        var showsErrors = false
        /// Fournisseur impose par le contexte (bouton du bloc, modification) : le focus initial va a l'identifiant.
        var providerPreselected = false

        var isEditing: Bool { if case .edit = mode { true } else { false } }
    }

    private let services: HubCoreServices
    private let defaults: UserDefaults

    private(set) var providers: [ProviderModels] = []
    private(set) var hasLoaded = false
    /// Fournisseurs dont la liste est en cours d'actualisation.
    private(set) var refreshing: Set<ProviderID> = []
    /// Squelettes : seulement au-dela de 200 ms.
    private(set) var showsSkeleton: Set<ProviderID> = []
    var form: Form?
    var pendingDeletion: ManagedModel?
    /// Ligne a focaliser apres un ajout (`ManagedModel.id`).
    private(set) var focusedRow: String?
    var filters: [ProviderID: String] = [:]
    private var tasks: [ProviderID: Task<Void, Never>] = [:]
    /// Notifie le Chat (selecteur, noms) qu'un modele a change.
    var onChanged: (@MainActor () async -> Void)?

    init(services: HubCoreServices, defaults: UserDefaults = .standard) {
        self.services = services
        self.defaults = defaults
    }

    // MARK: Sections repliables (persistees par fournisseur)

    func isExpanded(_ id: ProviderID) -> Bool { defaults.bool(forKey: "hub.modelsExpanded.\(id.rawValue)") }

    func setExpanded(_ id: ProviderID, _ value: Bool) {
        defaults.set(value, forKey: "hub.modelsExpanded.\(id.rawValue)")
        revision += 1
    }
    /// Force la relecture de `isExpanded` (UserDefaults n'est pas observable).
    private(set) var revision = 0

    func provider(_ id: ProviderID) -> ProviderModels? { providers.first { $0.id == id } }

    // MARK: Chargement (cache local d'abord)

    /// Lecture locale seule (demarrage de l'app, menu Fichier) : aucun reseau.
    func loadCached() async {
        providers = await services.models.settingsCatalog(network: false)
        hasLoaded = true
    }

    /// Affiche tout de suite le cache local, puis actualise les listes absentes ou datant de plus de 24 h.
    func load() async {
        providers = await services.models.settingsCatalog(network: false)
        hasLoaded = true
        for entry in providers where entry.needsRefresh() { refresh(entry.id, announceResult: false) }
    }

    /// Relecture locale apres un changement de cle (ajout : liste recuperee ; suppression : liste videe).
    func keysChanged(provider id: ProviderID?) async {
        providers = await services.models.settingsCatalog(network: false)
        if let id, provider(id)?.hasKey == true { refresh(id, announceResult: false) }
    }

    func refresh(_ id: ProviderID, announceResult: Bool = true) {
        guard tasks[id] == nil, provider(id)?.hasKey == true else { return }
        refreshing.insert(id)
        let skeleton = Task {
            try? await Task.sleep(for: .milliseconds(200))
            if !Task.isCancelled { showsSkeleton.insert(id) }
        }
        tasks[id] = Task { [weak self] in
            guard let self else { return }
            let result = await self.services.models.refresh(id)
            skeleton.cancel()
            self.tasks[id] = nil
            self.refreshing.remove(id)
            self.showsSkeleton.remove(id)
            guard !Task.isCancelled else { return }
            self.providers = await self.services.models.settingsCatalog(network: false)
            await self.onChanged?()
            guard announceResult, let result else { return }
            if result.refreshFailure == nil {
                announce(String(localized: "Liste actualisée, \(result.entries.count) modèles"))
            } else {
                announce(String(localized: "Liste non actualisée"))
            }
        }
    }

    // MARK: Feuille

    /// `provider` nil : choix dans la feuille (bouton d'en-tete, menu Fichier) ; le premier fournisseur avec cle est preselectionne.
    func beginAdd(provider: ProviderID? = nil) {
        let fallback = providers.first { $0.hasKey }?.id ?? providers.first?.id ?? ProviderID("")
        var created = Form(mode: .add, providerID: provider ?? fallback)
        created.providerPreselected = provider != nil
        form = created
    }

    func beginEdit(_ model: ManagedModel) {
        guard model.isManual else { return }
        var edit = Form(mode: .edit(model), providerID: model.providerID)
        edit.providerPreselected = true
        edit.modelID = model.modelID
        edit.displayName = model.customName ?? ""
        form = edit
    }

    func cancelForm() { form = nil }

    /// Validation en continu (apres la premiere soumission) : fonction pure de HubCore, sans doublons (verifies a l'enregistrement).
    func revalidate() {
        guard var current = form, current.showsErrors else { return }
        do throws(ModelConfigError) {
            _ = try ModelConfigRules.normalize(modelID: current.modelID, displayName: current.displayName)
            current.error = nil
        } catch {
            current.error = error
        }
        form = current
    }

    func submit() {
        guard var current = form else { return }
        current.showsErrors = true
        do throws(ModelConfigError) {
            _ = try ModelConfigRules.normalize(modelID: current.modelID, displayName: current.displayName)
        } catch {
            current.error = error
            form = current
            return
        }
        form = current
        let formID = current.id
        Task {
            do throws(ModelConfigError) {
                let saved: ManagedModel
                switch current.mode {
                case .add:
                    saved = try await services.models.addManualModel(providerID: current.providerID, modelID: current.modelID, displayName: current.displayName)
                case .edit(let original):
                    saved = try await services.models.updateManualModel(
                        providerID: original.providerID, modelID: original.modelID, newModelID: current.modelID, displayName: current.displayName
                    )
                }
                providers = await services.models.settingsCatalog(network: false)
                form = nil
                focusedRow = saved.id
                await onChanged?()
                let providerName = provider(saved.providerID)?.provider.displayName ?? ""
                announce(current.isEditing
                    ? String(localized: "Modèle \(saved.displayName) modifié")
                    : String(localized: "Modèle \(saved.displayName) ajouté à \(providerName)"))
            } catch {
                guard form?.id == formID else { return }
                form?.error = error
            }
        }
    }

    // MARK: Lignes

    func setHidden(_ model: ManagedModel, hidden: Bool) {
        Task {
            guard (try? await services.models.setHidden(providerID: model.providerID, modelID: model.modelID, hidden: hidden)) != nil else {
                providers = await services.models.settingsCatalog(network: false)
                return
            }
            providers = await services.models.settingsCatalog(network: false)
            await onChanged?()
            announce(hidden ? String(localized: "Modèle \(model.displayName) masqué") : String(localized: "Modèle \(model.displayName) affiché"))
        }
    }

    func requestDeletion(_ model: ManagedModel) {
        guard model.isManual else { return }
        pendingDeletion = model
    }

    func confirmDeletion() {
        guard let model = pendingDeletion else { return }
        pendingDeletion = nil
        Task {
            guard (try? await services.models.deleteManualModel(providerID: model.providerID, modelID: model.modelID)) != nil else { return }
            let before = provider(model.providerID)?.entries ?? []
            providers = await services.models.settingsCatalog(network: false)
            // Focus : ligne suivante, sinon precedente (addendum 7.2).
            if let index = before.firstIndex(where: { $0.id == model.id }) {
                let remaining = before.filter { $0.id != model.id }
                focusedRow = remaining.indices.contains(index) ? remaining[index].id : remaining.last?.id
            }
            await onChanged?()
            announce(String(localized: "Modèle \(model.displayName) supprimé"))
        }
    }

    func clearFocus() { focusedRow = nil }
}
