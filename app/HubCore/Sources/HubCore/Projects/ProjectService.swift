import Foundation
import HubShared

/// Regles metier et orchestration des projets : validation du nom et du depot, doublons, detachement, consentement par projet.
/// L'etat reel du dossier (introuvable, identite, origine relue) vient du helper (lot 4a-3) : ici, uniquement les champs et les regles.
public actor ProjectService {
    private let store: ProjectStore
    private let now: @Sendable () -> Date

    public init(store: ProjectStore, now: @escaping @Sendable () -> Date = { Date() }) {
        self.store = store
        self.now = now
    }

    // MARK: Lecture (cache local d'abord)

    public func projects(matching query: String = "") async throws(ProjectError) -> [ProjectSummary] {
        try await store.projects(matching: query)
    }

    public func project(id: UUID) async throws(ProjectError) -> ProjectSnapshot? {
        try await store.project(id: id)
    }

    // MARK: Creation, nom, suppression

    /// Ajoute un projet depuis une adresse saisie. `name` absent ou vide = nom du depot.
    @discardableResult
    public func add(
        repositoryURL: String, name: String? = nil, folderPath: String, folderLabel: String,
        folderIdentity: FolderIdentity?, createdByHub: Bool
    ) async throws(ProjectError) -> ProjectSnapshot {
        let repository: RepositoryReference
        do { repository = try RepositoryReference.parse(repositoryURL) } catch { throw .invalidRepository(error) }
        return try await add(
            repository: repository, name: name, folderPath: folderPath, folderLabel: folderLabel,
            folderIdentity: folderIdentity, createdByHub: createdByHub
        )
    }

    @discardableResult
    public func add(
        repository: RepositoryReference, name: String? = nil, folderPath: String, folderLabel: String,
        folderIdentity: FolderIdentity?, createdByHub: Bool
    ) async throws(ProjectError) -> ProjectSnapshot {
        let trimmed = name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let finalName = trimmed.isEmpty ? ProjectRules.defaultName(for: repository) : try ProjectRules.normalize(name: trimmed)
        return try await store.create(NewProject(
            name: finalName, repository: repository, folderPath: folderPath, folderLabel: folderLabel,
            folderIdentity: folderIdentity, createdByHub: createdByHub, addedAt: now()
        ))
    }

    // MARK: Clonage (lot 4a-2)

    /// Reserve le projet d'un clonage qui demarre : nom par defaut = nom du depot, memes regles de nom et de doublon que `add`.
    public func beginClone(
        repository: RepositoryReference, name: String?, folderPath: String, folderLabel: String, partialPath: String
    ) async throws(ProjectError) -> ProjectSnapshot {
        let trimmed = name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let finalName = trimmed.isEmpty ? ProjectRules.defaultName(for: repository) : try ProjectRules.normalize(name: trimmed)
        return try await store.beginClone(NewProject(
            name: finalName, repository: repository, folderPath: folderPath, folderLabel: folderLabel,
            folderIdentity: nil, createdByHub: true, addedAt: now()
        ), partialPath: partialPath)
    }

    /// Relance d'un clonage interrompu : la ligne existante repasse a `cloning` (voir `ProjectStore.resumeClone`).
    public func resumeClone(_ id: UUID, repository: RepositoryReference, folderPath: String, partialPath: String) async throws(ProjectError) -> ProjectSnapshot {
        try await store.resumeClone(id, repoKey: repository.repoKey, folderPath: folderPath, partialPath: partialPath, at: now())
    }

    public func finishClone(_ id: UUID, folderIdentity: FolderIdentity) async throws(ProjectError) -> ProjectSnapshot {
        try await store.finishClone(id, folderIdentity: folderIdentity, at: now())
    }

    public func markClone(_ id: UUID, state: ProjectCloneState, keepPartialPath: Bool) async throws(ProjectError) {
        try await store.markClone(id, state: state, keepPartialPath: keepPartialPath, at: now())
    }

    public func updateClonePartialPath(_ id: UUID, partialPath: String) async throws(ProjectError) {
        try await store.setPartialPath(id, partialPath: partialPath)
    }

    public func pendingCloneRecoveries() async throws(ProjectError) -> [PendingCloneRecovery] {
        try await store.pendingCloneRecoveries()
    }

    public func rename(_ id: UUID, to name: String) async throws(ProjectError) -> ProjectSnapshot {
        let normalized = try ProjectRules.normalize(name: name)
        return try await store.rename(id, to: normalized, at: now())
    }

    /// Supprime le projet et son consentement ; ses conversations sont detachees (jamais supprimees). Retourne le nombre detache.
    @discardableResult
    public func remove(_ id: UUID) async throws(ProjectError) -> Int {
        try await store.delete(id)
    }

    // MARK: Conversations

    public func attach(conversation: UUID, to project: UUID) async throws(ProjectError) {
        try await store.attach(conversation: conversation, to: project)
    }

    public func detach(conversation: UUID) async throws(ProjectError) {
        try await store.detach(conversation: conversation)
    }

    public func conversationIDs(in project: UUID) async throws(ProjectError) -> [UUID] {
        try await store.conversationIDs(in: project)
    }

    /// Rattachements (conversation -> projet) pour les etiquettes du Chat. Un projet absent de `projects()` = reference orpheline.
    public func assignments() async throws(ProjectError) -> [UUID: UUID] {
        try await store.assignments()
    }

    public func projectID(ofConversation conversation: UUID) async throws(ProjectError) -> UUID? {
        try await store.projectID(ofConversation: conversation)
    }

    // MARK: Etat du dossier, relocalisation (lot 4a-4)

    /// Enregistre l'etat du dossier calcule par le helper (voir `ProjectFolderService`).
    public func setFolderState(_ id: UUID, state: ProjectFolderState, branch: String? = nil) async throws(ProjectError) {
        try await store.setFolderState(id, state: state, branch: branch, at: now())
    }

    /// Pointe le projet vers un autre dossier. Les regles « meme depot » sont dans `ProjectFolderService` ; ici, l'unicite du dossier.
    public func relocate(
        _ id: UUID, folderPath: String, folderLabel: String, folderIdentity: FolderIdentity?, branch: String? = nil
    ) async throws(ProjectError) -> ProjectSnapshot {
        try await store.relocate(id, folderPath: folderPath, folderLabel: folderLabel, folderIdentity: folderIdentity, branch: branch, at: now())
    }

    // MARK: Consentement par projet (F-01)

    /// Enregistre le consentement de CE projet pour l'etat observe. Exige l'identite du dossier et la version courante du texte ;
    /// l'etat observe doit decrire le depot du projet. Remplace un consentement anterieur du meme projet.
    @discardableResult
    public func grantConsent(projectID: UUID, observed: ConsentObservation) async throws(ProjectError) -> ConsentRecord {
        guard let project = try await store.project(id: projectID) else { throw .projectNotFound }
        guard observed.textVersion == ConsentRules.currentTextVersion else { throw .consentTextOutdated }
        guard observed.repoKey == project.repoKey else { throw .consentContextMismatch }
        guard observed.folderIdentity != nil else { throw .folderIdentityRequired }
        guard observed.configTrust.isActivable else { throw .configTrustNotAvailable }
        let record = ConsentRecord(
            projectID: projectID, repoKey: observed.repoKey, originHash: observed.originHash, folderIdentity: observed.folderIdentity,
            textVersion: observed.textVersion, configTrust: observed.configTrust, nativeSandbox: observed.nativeSandbox, grantedAt: now()
        )
        try await store.saveConsent(record)
        return record
    }

    /// Validite du consentement de `projectID` face a l'etat observe. Le coeur refuse tout lancement d'agent sans `.valid`.
    public func consentStatus(projectID: UUID, observed: ConsentObservation) async throws(ProjectError) -> ConsentValidity {
        ConsentRules.evaluate(try await store.consent(for: projectID), for: projectID, observed: observed)
    }

    /// Retire l'accord (n'arrete aucun agent en cours). `true` s'il existait.
    @discardableResult
    public func revokeConsent(projectID: UUID) async throws(ProjectError) -> Bool {
        try await store.revokeConsent(for: projectID)
    }

    /// Projets ayant un accord enregistre (liste de Reglages > Agents).
    public func consents() async throws(ProjectError) -> [ConsentRecord] {
        try await store.consents()
    }
}
