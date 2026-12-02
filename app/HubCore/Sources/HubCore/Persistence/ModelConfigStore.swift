import Foundation
import SwiftData

/// Erreurs de validation et de stockage des modeles ajoutes a la main.
public enum ModelConfigError: Error, Sendable, Hashable {
    case emptyID
    case idContainsWhitespace
    case idTooLong
    case nameTooLong
    /// Le fournisseur publie deja ce modele.
    case duplicateInProviderList
    /// Deja ajoute a la main chez ce fournisseur.
    case duplicateManual
    /// Existe deja mais masque.
    case duplicateHidden
    case notFound
    case storageFailed
}

extension ModelConfigError: LocalizedError {
    public var errorDescription: String? {
        switch self {
        case .emptyID: String(localized: "Saisissez l’identifiant du modèle.", bundle: .module)
        case .idContainsWhitespace: String(localized: "L’identifiant ne doit pas contenir d’espace.", bundle: .module)
        case .idTooLong: String(localized: "L’identifiant est trop long (200 caractères au plus).", bundle: .module)
        case .nameTooLong: String(localized: "Le nom d’affichage est trop long (60 caractères au plus).", bundle: .module)
        case .duplicateInProviderList: String(localized: "Ce modèle existe déjà dans la liste du fournisseur. Saisissez un autre identifiant.", bundle: .module)
        case .duplicateManual: String(localized: "Vous avez déjà ajouté ce modèle chez ce fournisseur.", bundle: .module)
        case .duplicateHidden: String(localized: "Ce modèle existe déjà mais il est masqué. Affichez-le depuis la liste.", bundle: .module)
        case .notFound: String(localized: "Modèle introuvable.", bundle: .module)
        case .storageFailed: String(localized: "Enregistrement local impossible.", bundle: .module)
        }
    }
}

/// Regles de saisie d'un modele manuel (H7 de l'addendum) : valeurs de depart.
public enum ModelConfigRules {
    public static let maxIDLength = 200
    public static let maxNameLength = 60

    /// Normalise la saisie : espaces de bordure retires ; espace ou caractere de controle interne refuse ;
    /// nom d'affichage vide = absent. Fonction pure, utilisable par l'interface pour valider en continu.
    public static func normalize(modelID: String, displayName: String?) throws(ModelConfigError) -> (id: String, name: String?) {
        let id = modelID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !id.isEmpty else { throw .emptyID }
        guard !id.unicodeScalars.contains(where: { CharacterSet.whitespacesAndNewlines.contains($0) || $0.properties.generalCategory == .control }) else {
            throw .idContainsWhitespace
        }
        guard id.count <= maxIDLength else { throw .idTooLong }
        let trimmedName = displayName?.trimmingCharacters(in: .whitespacesAndNewlines)
        if let trimmedName, trimmedName.count > maxNameLength { throw .nameTooLong }
        return (id, (trimmedName?.isEmpty ?? true) ? nil : trimmedName)
    }

    /// Cle d'unicite : insensible a la casse.
    public static func key(_ modelID: String) -> String { modelID.lowercased() }
}

/// Instantane `Sendable` d'un reglage local de modele.
public struct ModelEntry: Sendable, Hashable, Identifiable {
    public let providerID: ProviderID
    public let modelID: String
    public let displayName: String?
    public let isManual: Bool
    public let isHidden: Bool
    public let isRejected: Bool
    public let addedAt: Date
    public var id: String { providerID.rawValue + "|" + ModelConfigRules.key(modelID) }
}

/// Acces SwiftData aux reglages de modeles et au cache des listes fournisseur (acteur de modele, sorties `Sendable`).
public actor ModelConfigStore: ModelActor {
    public nonisolated let modelContainer: ModelContainer
    public nonisolated let modelExecutor: any ModelExecutor

    public init(modelContainer: ModelContainer) {
        let context = ModelContext(modelContainer)
        context.autosaveEnabled = false
        self.modelContainer = modelContainer
        self.modelExecutor = DefaultSerialModelExecutor(modelContext: context)
    }

    // MARK: Lecture

    public func entries() throws(ModelConfigError) -> [ModelEntry] {
        try fetch(FetchDescriptor<ModelEntryEntity>(sortBy: [SortDescriptor(\.addedAt)])).map(\.snapshot)
    }

    public func entry(providerID: ProviderID, modelID: String) throws(ModelConfigError) -> ModelEntry? {
        try entity(providerID, modelID)?.snapshot
    }

    // MARK: Modeles manuels

    /// Ajoute un modele manuel. `providerModelIDs` : identifiants deja publies par le fournisseur (liste connue localement).
    @discardableResult
    public func addManual(providerID: ProviderID, modelID: String, displayName: String?, providerModelIDs: Set<String>) throws(ModelConfigError) -> ModelEntry {
        let (id, name) = try ModelConfigRules.normalize(modelID: modelID, displayName: displayName)
        if let existing = try entity(providerID, id) {
            if existing.isHidden { throw .duplicateHidden }
            if existing.isManual { throw .duplicateManual }
            if providerModelIDs.contains(ModelConfigRules.key(id)) { throw .duplicateInProviderList }
            // Reglage residuel d'un modele que le fournisseur ne publie plus : il devient un modele manuel.
            existing.isManual = true
            existing.displayName = name
            existing.modelID = id
            try save()
            return existing.snapshot
        }
        if providerModelIDs.contains(ModelConfigRules.key(id)) { throw .duplicateInProviderList }
        let created = ModelEntryEntity(providerID: providerID.rawValue, modelID: id, displayName: name, isManual: true)
        modelContext.insert(created)
        try save()
        return created.snapshot
    }

    /// Modifie un modele manuel (identifiant compris). Les conversations existantes gardent l'ancien identifiant.
    @discardableResult
    public func updateManual(
        providerID: ProviderID, currentModelID: String, newModelID: String, displayName: String?, providerModelIDs: Set<String>
    ) throws(ModelConfigError) -> ModelEntry {
        guard let current = try entity(providerID, currentModelID), current.isManual else { throw .notFound }
        let (id, name) = try ModelConfigRules.normalize(modelID: newModelID, displayName: displayName)
        let newKey = ModelEntryEntity.makeKey(providerID: providerID.rawValue, modelID: id)
        if newKey != current.key {
            if let other = try entity(providerID, id) {
                throw other.isHidden ? .duplicateHidden : (other.isManual ? .duplicateManual : .duplicateInProviderList)
            }
            if providerModelIDs.contains(ModelConfigRules.key(id)) { throw .duplicateInProviderList }
            current.key = newKey
            current.isRejected = false // nouvel identifiant : l'ancien rejet ne s'applique plus
        }
        current.modelID = id
        current.displayName = name
        try save()
        return current.snapshot
    }

    public func deleteManual(providerID: ProviderID, modelID: String) throws(ModelConfigError) {
        guard let found = try entity(providerID, modelID), found.isManual else { throw .notFound }
        modelContext.delete(found)
        try save()
    }

    // MARK: Masquage et rejet (modeles recuperes ou manuels)

    public func setHidden(providerID: ProviderID, modelID: String, hidden: Bool) throws(ModelConfigError) {
        if let found = try entity(providerID, modelID) {
            found.isHidden = hidden
            pruneIfEmpty(found)
        } else if hidden {
            modelContext.insert(ModelEntryEntity(providerID: providerID.rawValue, modelID: modelID, displayName: nil, isManual: false, isHidden: true))
        }
        try save()
    }

    /// Le fournisseur a refuse ce modele au dernier envoi.
    public func markRejected(providerID: ProviderID, modelID: String) throws(ModelConfigError) {
        if let found = try entity(providerID, modelID) {
            guard !found.isRejected else { return }
            found.isRejected = true
        } else {
            modelContext.insert(ModelEntryEntity(providerID: providerID.rawValue, modelID: modelID, displayName: nil, isManual: false, isRejected: true))
        }
        try save()
    }

    /// Efface le rejet apres un envoi reussi (aucune ecriture si rien a effacer).
    public func clearRejected(providerID: ProviderID, modelID: String) throws(ModelConfigError) {
        guard let found = try entity(providerID, modelID), found.isRejected else { return }
        found.isRejected = false
        pruneIfEmpty(found)
        try save()
    }

    // MARK: Cache des listes fournisseur

    public func saveList(providerID: ProviderID, models: [ModelInfo], date: Date) throws(ModelConfigError) {
        let payload: Data
        do { payload = try JSONEncoder().encode(models.map { CachedModel(id: $0.id, displayName: $0.displayName) }) } catch { throw .storageFailed }
        let raw = providerID.rawValue
        var descriptor = FetchDescriptor<ProviderListCacheEntity>(predicate: #Predicate { $0.providerID == raw })
        descriptor.fetchLimit = 1
        if let found = try fetch(descriptor).first {
            found.payload = payload
            found.fetchedAt = date
        } else {
            modelContext.insert(ProviderListCacheEntity(providerID: raw, fetchedAt: date, payload: payload))
        }
        try save()
    }

    public func loadList(providerID: ProviderID) throws(ModelConfigError) -> (models: [ModelInfo], fetchedAt: Date)? {
        let raw = providerID.rawValue
        var descriptor = FetchDescriptor<ProviderListCacheEntity>(predicate: #Predicate { $0.providerID == raw })
        descriptor.fetchLimit = 1
        guard let found = try fetch(descriptor).first,
              let decoded = try? JSONDecoder().decode([CachedModel].self, from: found.payload) else { return nil }
        return (decoded.map { ModelInfo(id: $0.id, displayName: $0.displayName, providerID: providerID) }, found.fetchedAt)
    }

    public func clearList(providerID: ProviderID) throws(ModelConfigError) {
        let raw = providerID.rawValue
        for found in try fetch(FetchDescriptor<ProviderListCacheEntity>(predicate: #Predicate { $0.providerID == raw })) {
            modelContext.delete(found)
        }
        try save()
    }

    // MARK: Interne

    private struct CachedModel: Codable { let id: String; let displayName: String }

    private func entity(_ providerID: ProviderID, _ modelID: String) throws(ModelConfigError) -> ModelEntryEntity? {
        let key = ModelEntryEntity.makeKey(providerID: providerID.rawValue, modelID: modelID.trimmingCharacters(in: .whitespacesAndNewlines))
        var descriptor = FetchDescriptor<ModelEntryEntity>(predicate: #Predicate { $0.key == key })
        descriptor.fetchLimit = 1
        return try fetch(descriptor).first
    }

    /// Un reglage non manuel sans effet (ni masque, ni rejete, ni nom) est supprime.
    private func pruneIfEmpty(_ entity: ModelEntryEntity) {
        if !entity.isManual, !entity.isHidden, !entity.isRejected, entity.displayName == nil { modelContext.delete(entity) }
    }

    private func fetch<T: PersistentModel>(_ descriptor: FetchDescriptor<T>) throws(ModelConfigError) -> [T] {
        do { return try modelContext.fetch(descriptor) } catch { throw .storageFailed }
    }

    private func save() throws(ModelConfigError) {
        do { try modelContext.save() } catch {
            modelContext.rollback()
            throw .storageFailed
        }
    }
}

extension ModelEntryEntity {
    var snapshot: ModelEntry {
        ModelEntry(
            providerID: ProviderID(providerID), modelID: modelID, displayName: displayName,
            isManual: isManual, isHidden: isHidden, isRejected: isRejected, addedAt: addedAt
        )
    }
}
