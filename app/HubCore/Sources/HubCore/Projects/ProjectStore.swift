import Foundation
import HubShared
import SwiftData

/// Acces SwiftData aux projets et consentements (acteur de modele ; sorties = instantanes `Sendable`).
/// Les lectures viennent de la base locale (cache d'abord) ; aucune operation reseau ici.
/// Les verifications de doublon et l'ecriture s'executent dans une meme section sans suspension : deux appels simultanes
/// ne peuvent pas creer deux projets pour le meme depot ou dossier (la contrainte d'unicite SwiftData ne leverait pas d'erreur :
/// elle FUSIONNERAIT silencieusement l'enregistrement, d'ou le controle explicite).
public actor ProjectStore: ModelActor {
    public nonisolated let modelContainer: ModelContainer
    public nonisolated let modelExecutor: any ModelExecutor

    public init(modelContainer: ModelContainer) {
        let context = ModelContext(modelContainer)
        context.autosaveEnabled = false
        self.modelContainer = modelContainer
        self.modelExecutor = DefaultSerialModelExecutor(modelContext: context)
    }

    // MARK: Lecture

    public func project(id: UUID) throws(ProjectError) -> ProjectSnapshot? {
        try entity(id)?.snapshot
    }

    /// Projets tries par nom (comparaison « standard » : casse et accents ignores, nombres naturels), filtres par `query`
    /// (nom, proprietaire/depot) ; requete vide = tous.
    public func projects(matching query: String = "") throws(ProjectError) -> [ProjectSummary] {
        let all = try fetch(FetchDescriptor<ProjectEntity>())
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let filtered = needle.isEmpty ? all : all.filter {
            $0.name.localizedStandardContains(needle) || $0.repoKey.localizedStandardContains(needle)
        }
        let sorted = filtered.sorted {
            switch $0.name.localizedStandardCompare($1.name) {
            case .orderedAscending: true
            case .orderedDescending: false
            case .orderedSame: ($0.addedAt, $0.id.uuidString) < ($1.addedAt, $1.id.uuidString)
            }
        }
        var summaries: [ProjectSummary] = []
        for entity in sorted {
            summaries.append(ProjectSummary(project: entity.snapshot, conversationCount: try count(conversationsOf: entity.id)))
        }
        return summaries
    }

    public func conversationIDs(in projectID: UUID) throws(ProjectError) -> [UUID] {
        let descriptor = FetchDescriptor<ConversationEntity>(
            predicate: #Predicate { $0.projectID == projectID }, sortBy: [SortDescriptor(\.updatedAt, order: .reverse)]
        )
        return try fetch(descriptor).map(\.id)
    }

    /// Projet auquel une conversation est rattachee (`nil` : aucune, ou conversation inconnue).
    public func projectID(ofConversation conversationID: UUID) throws(ProjectError) -> UUID? {
        try conversation(conversationID)?.projectID
    }

    // MARK: Ecriture

    public func create(_ new: NewProject) throws(ProjectError) -> ProjectSnapshot {
        try insert(new, cloneState: .ready, partialPath: nil)
    }

    private func insert(_ new: NewProject, cloneState: ProjectCloneState, partialPath: String?) throws(ProjectError) -> ProjectSnapshot {
        let repoKey = new.repository.repoKey
        let folderPath = new.folderPath
        var byRepo = FetchDescriptor<ProjectEntity>(predicate: #Predicate { $0.repoKey == repoKey })
        byRepo.fetchLimit = 1
        var byFolder = FetchDescriptor<ProjectEntity>(predicate: #Predicate { $0.folderPath == folderPath })
        byFolder.fetchLimit = 1
        if let existing = try fetch(byRepo).first {
            throw .duplicateRepository(existingID: existing.id, existingName: existing.name)
        }
        if let existing = try fetch(byFolder).first {
            throw .duplicateFolder(existingID: existing.id, existingName: existing.name)
        }
        let created = ProjectEntity(
            id: new.id, name: new.name, repoOwner: new.repository.owner, repoName: new.repository.name, repoKey: repoKey,
            originDisplay: new.repository.canonicalURL, folderPath: new.folderPath, folderLabel: new.folderLabel,
            folderIdentity: new.folderIdentity?.encoded, createdByHub: new.createdByHub, addedAt: new.addedAt
        )
        created.cloneStateRaw = cloneState.rawValue
        created.partialPath = partialPath
        modelContext.insert(created)
        try save()
        return created.snapshot
    }

    // MARK: Clonage (lot 4a-2) : reservation, finalisation, reprise

    /// Reserve le projet au DEBUT d'un clonage (etat `cloning`, `partialPath` = dossier partiel que le helper creera). Memes regles de
    /// doublon que `create` : un depot ou un dossier deja pris est refuse AVANT tout clonage. Le chemin n'est qu'un enregistrement :
    /// ce module ne supprime JAMAIS un dossier, le helper nettoie seul.
    public func beginClone(_ new: NewProject, partialPath: String) throws(ProjectError) -> ProjectSnapshot {
        try insert(new, cloneState: .cloning, partialPath: partialPath)
    }

    /// Reprise d'un clonage `interrupted` / `failed` : la MEME ligne repasse a `cloning` (jamais supprimee puis recreee : si la relance
    /// ne demarre pas, l'appelant la remet a `interrupted`). Refuse si la ligne n'existe pas, n'est pas en attente de reprise, ou ne
    /// designe pas ce depot et ce dossier (`projectNotFound`).
    public func resumeClone(_ id: UUID, repoKey: String, folderPath: String, partialPath: String, at date: Date) throws(ProjectError) -> ProjectSnapshot {
        guard let found = try entity(id), found.repoKey == repoKey, found.folderPath == folderPath,
              found.cloneStateRaw == ProjectCloneState.interrupted.rawValue || found.cloneStateRaw == ProjectCloneState.failed.rawValue
        else { throw .projectNotFound }
        found.cloneStateRaw = ProjectCloneState.cloning.rawValue
        found.partialPath = partialPath
        found.updatedAt = date
        try save()
        return found.snapshot
    }

    /// Fin reussie : le projet devient `ready`, avec l'identite du dossier fournie par le helper ; plus de dossier partiel.
    public func finishClone(_ id: UUID, folderIdentity: FolderIdentity, at date: Date) throws(ProjectError) -> ProjectSnapshot {
        guard let found = try entity(id) else { throw .projectNotFound }
        found.cloneStateRaw = ProjectCloneState.ready.rawValue
        found.partialPath = nil
        found.folderIdentity = folderIdentity.encoded
        found.updatedAt = date
        try save()
        return found.snapshot
    }

    /// Seconde tentative de clonage (avec jeton) : le dossier partiel annonce au helper change avec l'identifiant de la tentative.
    public func setPartialPath(_ id: UUID, partialPath: String) throws(ProjectError) {
        guard let found = try entity(id) else { throw .projectNotFound }
        found.partialPath = partialPath
        try save()
    }

    /// Etat terminal non reussi qui laisse une trace (`failed` : dossier peut-etre present ; `interrupted` : app ou helper mort).
    /// `keepPartialPath: false` : plus rien a signaler au helper.
    public func markClone(_ id: UUID, state: ProjectCloneState, keepPartialPath: Bool, at date: Date) throws(ProjectError) {
        guard let found = try entity(id) else { throw .projectNotFound }
        found.cloneStateRaw = state.rawValue
        if !keepPartialPath { found.partialPath = nil }
        found.updatedAt = date
        try save()
    }

    /// Clonages a reprendre au demarrage : ceux restes `cloning` (l'app est morte) et ceux deja `interrupted` dont le helper n'a pas
    /// encore ete informe (`partialPath` non nul).
    public func pendingCloneRecoveries() throws(ProjectError) -> [PendingCloneRecovery] {
        let cloning = ProjectCloneState.cloning.rawValue
        let interrupted = ProjectCloneState.interrupted.rawValue
        let descriptor = FetchDescriptor<ProjectEntity>(
            predicate: #Predicate { $0.cloneStateRaw == cloning || ($0.cloneStateRaw == interrupted && $0.partialPath != nil) },
            sortBy: [SortDescriptor(\.addedAt)]
        )
        return try fetch(descriptor).map {
            PendingCloneRecovery(projectID: $0.id, name: $0.name, partialPath: $0.partialPath, wasCloning: $0.cloneStateRaw == cloning)
        }
    }

    public func rename(_ id: UUID, to name: String, at date: Date = .now) throws(ProjectError) -> ProjectSnapshot {
        guard let found = try entity(id) else { throw .projectNotFound }
        found.name = name
        found.updatedAt = date
        try save()
        return found.snapshot
    }

    /// Nouvel emplacement d'un projet (relocalisation, lot 4a-4). Un dossier = un seul projet : refuse si un AUTRE projet l'utilise.
    /// L'etat du dossier redevient `available` ; la branche n'est remplacee que si fournie.
    public func relocate(
        _ id: UUID, folderPath: String, folderLabel: String, folderIdentity: FolderIdentity?, branch: String?, at date: Date
    ) throws(ProjectError) -> ProjectSnapshot {
        guard let found = try entity(id) else { throw .projectNotFound }
        let target = folderPath
        var byFolder = FetchDescriptor<ProjectEntity>(predicate: #Predicate { $0.folderPath == target && $0.id != id })
        byFolder.fetchLimit = 1
        if let other = try fetch(byFolder).first { throw .duplicateFolder(existingID: other.id, existingName: other.name) }
        found.folderPath = folderPath
        found.folderLabel = folderLabel
        found.folderIdentity = folderIdentity?.encoded
        found.folderStateRaw = ProjectFolderState.available.rawValue
        found.folderCheckedAt = date
        if let branch { found.currentBranch = branch }
        found.updatedAt = date
        try save()
        return found.snapshot
    }

    /// Rattachements conversation -> projet (conversations rattachees seulement) : une seule lecture pour les etiquettes de la liste du Chat.
    public func assignments() throws(ProjectError) -> [UUID: UUID] {
        let descriptor = FetchDescriptor<ConversationEntity>(predicate: #Predicate { $0.projectID != nil })
        var result: [UUID: UUID] = [:]
        for conversation in try fetch(descriptor) {
            if let projectID = conversation.projectID { result[conversation.id] = projectID }
        }
        return result
    }

    /// Etat du dossier tel que calcule par le helper (lot 4a-3).
    public func setFolderState(_ id: UUID, state: ProjectFolderState, branch: String?, at date: Date) throws(ProjectError) {
        guard let found = try entity(id) else { throw .projectNotFound }
        found.folderStateRaw = state.rawValue
        found.folderCheckedAt = date
        if let branch { found.currentBranch = branch }
        try save()
    }

    /// Supprime le projet dans UNE transaction : ses conversations sont detachees (jamais supprimees), son consentement et lui-meme
    /// sont supprimes, puis un seul `save()`. En cas d'echec rien n'est modifie. Retourne le nombre de conversations detachees.
    /// `beforeSave` : point d'injection de test pour simuler une interruption entre les modifications et l'enregistrement.
    @discardableResult
    public func delete(_ id: UUID) throws(ProjectError) -> Int {
        try delete(id, beforeSave: nil)
    }

    @discardableResult
    func delete(_ id: UUID, beforeSave: (@Sendable () throws -> Void)?) throws(ProjectError) -> Int {
        guard let found = try entity(id) else { throw .projectNotFound }
        let linked = try fetch(FetchDescriptor<ConversationEntity>(predicate: #Predicate { $0.projectID == id }))
        for conversation in linked { conversation.projectID = nil }
        for consent in try fetch(FetchDescriptor<ProjectConsentEntity>(predicate: #Predicate { $0.projectID == id })) {
            modelContext.delete(consent)
        }
        modelContext.delete(found)
        do {
            try beforeSave?()
            try modelContext.save()
        } catch {
            modelContext.rollback()
            throw .storageFailed
        }
        return linked.count
    }

    /// Rattache (ou deplace) une conversation a un projet.
    public func attach(conversation conversationID: UUID, to projectID: UUID) throws(ProjectError) {
        guard try entity(projectID) != nil else { throw .projectNotFound }
        guard let found = try conversation(conversationID) else { throw .conversationNotFound }
        guard found.projectID != projectID else { return }
        found.projectID = projectID
        try save()
    }

    public func detach(conversation conversationID: UUID) throws(ProjectError) {
        guard let found = try conversation(conversationID) else { throw .conversationNotFound }
        guard found.projectID != nil else { return }
        found.projectID = nil
        try save()
    }

    // MARK: Consentements

    public func consent(for projectID: UUID) throws(ProjectError) -> ConsentRecord? {
        try consentEntity(projectID)?.record
    }

    public func consents() throws(ProjectError) -> [ConsentRecord] {
        try fetch(FetchDescriptor<ProjectConsentEntity>(sortBy: [SortDescriptor(\.grantedAt)])).map(\.record)
    }

    /// Enregistre (ou remplace) le consentement d'un projet existant. Un seul enregistrement par projet.
    public func saveConsent(_ record: ConsentRecord) throws(ProjectError) {
        guard try entity(record.projectID) != nil else { throw .projectNotFound }
        let identity = record.folderIdentity?.encoded
        if let existing = try consentEntity(record.projectID) {
            existing.repoKey = record.repoKey
            existing.originHash = record.originHash
            existing.folderIdentity = identity
            existing.textVersion = record.textVersion
            existing.configTrustRaw = record.configTrust.rawValue
            existing.nativeSandbox = record.nativeSandbox
            existing.grantedAt = record.grantedAt
        } else {
            modelContext.insert(ProjectConsentEntity(
                projectID: record.projectID, repoKey: record.repoKey, originHash: record.originHash, folderIdentity: identity,
                textVersion: record.textVersion, configTrustRaw: record.configTrust.rawValue, nativeSandbox: record.nativeSandbox,
                grantedAt: record.grantedAt
            ))
        }
        try save()
    }

    /// Retire le consentement ; `true` s'il en existait un.
    @discardableResult
    public func revokeConsent(for projectID: UUID) throws(ProjectError) -> Bool {
        guard let found = try consentEntity(projectID) else { return false }
        modelContext.delete(found)
        try save()
        return true
    }

    // MARK: Interne

    private func entity(_ id: UUID) throws(ProjectError) -> ProjectEntity? {
        var descriptor = FetchDescriptor<ProjectEntity>(predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        return try fetch(descriptor).first
    }

    private func conversation(_ id: UUID) throws(ProjectError) -> ConversationEntity? {
        var descriptor = FetchDescriptor<ConversationEntity>(predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        return try fetch(descriptor).first
    }

    private func consentEntity(_ projectID: UUID) throws(ProjectError) -> ProjectConsentEntity? {
        var descriptor = FetchDescriptor<ProjectConsentEntity>(predicate: #Predicate { $0.projectID == projectID })
        descriptor.fetchLimit = 1
        return try fetch(descriptor).first
    }

    private func count(conversationsOf projectID: UUID) throws(ProjectError) -> Int {
        do { return try modelContext.fetchCount(FetchDescriptor<ConversationEntity>(predicate: #Predicate { $0.projectID == projectID })) } catch { throw .storageFailed }
    }

    private func fetch<T: PersistentModel>(_ descriptor: FetchDescriptor<T>) throws(ProjectError) -> [T] {
        do { return try modelContext.fetch(descriptor) } catch { throw .storageFailed }
    }

    private func save() throws(ProjectError) {
        do { try modelContext.save() } catch {
            modelContext.rollback()
            throw .storageFailed
        }
    }
}

extension ProjectConsentEntity {
    /// Niveau inconnu en base : traite comme `isolated` (le plus restrictif), jamais comme un niveau permissif.
    var record: ConsentRecord {
        ConsentRecord(
            projectID: projectID, repoKey: repoKey, originHash: originHash, folderIdentity: FolderIdentity.decode(folderIdentity),
            textVersion: textVersion, configTrust: ConfigTrustLevel(rawValue: configTrustRaw) ?? .isolated,
            nativeSandbox: nativeSandbox, grantedAt: grantedAt
        )
    }
}
