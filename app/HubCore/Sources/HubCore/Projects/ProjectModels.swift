import CryptoKit
import Foundation
import HubShared

// MARK: - Erreurs

/// Erreurs typees des projets (regles, stockage, consentement).
public enum ProjectError: Error, Sendable, Hashable {
    case nameEmpty
    case nameTooLong(length: Int)
    case nameContainsControlCharacters
    case invalidRepository(RepositoryReferenceError)
    /// Un projet existe deja pour ce depot (`repoKey`) : l'interface propose de l'ouvrir.
    case duplicateRepository(existingID: UUID, existingName: String)
    /// Un projet existe deja pour ce dossier.
    case duplicateFolder(existingID: UUID, existingName: String)
    case projectNotFound
    case conversationNotFound
    /// Le consentement exige l'identite du dossier (fournie par le helper).
    case folderIdentityRequired
    /// Le consentement presente ne correspond pas a la version courante du texte.
    case consentTextOutdated
    /// L'observation (depot) ne correspond pas au projet.
    case consentContextMismatch
    case storageFailed
    /// Niveau de configuration du depot non livre en v1 (« Confiance au depot ») : jamais accepte pour un accord.
    case configTrustNotAvailable
}

extension ProjectError: LocalizedError {
    public var errorDescription: String? {
        switch self {
        case .nameEmpty:
            String(localized: "Saisissez un nom de 1 à 60 caractères.", bundle: .module)
        case .nameTooLong(let length):
            String(localized: "Le nom est trop long (\(length) caractères, 60 au maximum).", bundle: .module)
        case .nameContainsControlCharacters:
            String(localized: "Le nom ne doit pas contenir de saut de ligne ni de caractère de contrôle.", bundle: .module)
        case .invalidRepository(let reason):
            reason.errorDescription
        case .duplicateRepository(_, let name):
            String(localized: "Ce dépôt est déjà dans vos projets sous le nom « \(name) ».", bundle: .module)
        case .duplicateFolder(_, let name):
            String(localized: "Ce dossier est déjà utilisé par le projet « \(name) ».", bundle: .module)
        case .projectNotFound:
            String(localized: "Projet introuvable.", bundle: .module)
        case .conversationNotFound:
            String(localized: "Conversation introuvable.", bundle: .module)
        case .folderIdentityRequired:
            String(localized: "L’identité du dossier du projet est inconnue : vérifiez d’abord le dossier.", bundle: .module)
        case .consentTextOutdated:
            String(localized: "Le texte de l’accord a changé : relisez-le avant d’accepter.", bundle: .module)
        case .consentContextMismatch:
            String(localized: "L’accord ne correspond pas à ce projet.", bundle: .module)
        case .storageFailed:
            String(localized: "Enregistrement local impossible.", bundle: .module)
        case .configTrustNotAvailable:
            String(localized: "Ce niveau de confiance envers la configuration du dépôt n’est pas disponible.", bundle: .module)
        }
    }
}

// MARK: - Regles de saisie

/// Regles du nom de projet (H6 de l'addendum) : fonction pure, utilisable par l'interface pour valider en continu.
public enum ProjectRules {
    public static let maxNameLength = 60

    /// Bordures (espaces, retours a la ligne) ignorees ; 1 a 60 caracteres ; aucun caractere de controle interne.
    public static func normalize(name: String) throws(ProjectError) -> String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw .nameEmpty }
        guard !trimmed.unicodeScalars.contains(where: { $0.properties.generalCategory == .control }) else { throw .nameContainsControlCharacters }
        guard trimmed.count <= maxNameLength else { throw .nameTooLong(length: trimmed.count) }
        return trimmed
    }

    /// Nom par defaut : celui du depot, tronque a 60 caracteres.
    public static func defaultName(for repository: RepositoryReference) -> String {
        String(repository.name.prefix(maxNameLength))
    }
}

// MARK: - Instantanes

/// Clonage a reprendre au demarrage (voir `ProjectStore.pendingCloneRecoveries`). `partialPath` n'est qu'une trace : il sert a retrouver
/// l'identifiant du clonage pour avertir le helper ; ce module ne supprime jamais ce dossier.
public struct PendingCloneRecovery: Sendable, Hashable {
    public let projectID: UUID
    public let name: String
    public let partialPath: String?
    /// Vrai si le projet etait encore `cloning` (l'app s'est arretee pendant le clonage).
    public let wasCloning: Bool
}

public struct ProjectSnapshot: Sendable, Hashable, Identifiable {
    public let id: UUID
    public let name: String
    public let repoOwner: String
    public let repoName: String
    public let repoKey: String
    /// URL d'origine canonique, sans identifiants.
    public let originURL: String
    /// Chemin canonique du dossier (a transmettre au helper) ; l'interface affiche `folderLabel`.
    public let folderPath: String
    public let folderLabel: String
    public let folderIdentity: FolderIdentity?
    public let createdByHub: Bool
    public let addedAt: Date
    public let updatedAt: Date
    public let cloneState: ProjectCloneState
    public let folderState: ProjectFolderState
    public let folderCheckedAt: Date?
    public let currentBranch: String?
    public let configTrust: ConfigTrustLevel
    public let nativeSandbox: Bool
}

public struct ProjectSummary: Sendable, Hashable, Identifiable {
    public let project: ProjectSnapshot
    public let conversationCount: Int
    public var id: UUID { project.id }
}

/// Donnees d'un nouveau projet (nom deja normalise).
public struct NewProject: Sendable {
    public let id: UUID
    public let name: String
    public let repository: RepositoryReference
    public let folderPath: String
    public let folderLabel: String
    public let folderIdentity: FolderIdentity?
    public let createdByHub: Bool
    public let addedAt: Date

    public init(
        id: UUID = UUID(), name: String, repository: RepositoryReference, folderPath: String, folderLabel: String,
        folderIdentity: FolderIdentity?, createdByHub: Bool, addedAt: Date = .now
    ) {
        self.id = id
        self.name = name
        self.repository = repository
        self.folderPath = folderPath
        self.folderLabel = folderLabel
        self.folderIdentity = folderIdentity
        self.createdByHub = createdByHub
        self.addedAt = addedAt
    }
}

extension ProjectEntity {
    var snapshot: ProjectSnapshot {
        ProjectSnapshot(
            id: id, name: name, repoOwner: repoOwner, repoName: repoName, repoKey: repoKey, originURL: originDisplay,
            folderPath: folderPath, folderLabel: folderLabel, folderIdentity: FolderIdentity.decode(folderIdentity),
            createdByHub: createdByHub, addedAt: addedAt, updatedAt: updatedAt,
            cloneState: ProjectCloneState(rawValue: cloneStateRaw) ?? .ready,
            folderState: ProjectFolderState(rawValue: folderStateRaw) ?? .available,
            folderCheckedAt: folderCheckedAt, currentBranch: currentBranch,
            configTrust: ConfigTrustLevel(rawValue: configTrustRaw) ?? .notLoaded, nativeSandbox: nativeSandbox
        )
    }
}

// MARK: - Consentement par projet (F-01)

/// Consentement enregistre (instantane `Sendable`).
public struct ConsentRecord: Sendable, Hashable, Identifiable {
    public let projectID: UUID
    public let repoKey: String
    public let originHash: String
    public let folderIdentity: FolderIdentity?
    public let textVersion: Int
    public let configTrust: ConfigTrustLevel
    public let nativeSandbox: Bool
    public let grantedAt: Date
    public var id: UUID { projectID }
}

/// Etat observe MAINTENANT (origine et dossier relus par le helper, reglages courants, version du texte).
public struct ConsentObservation: Sendable, Hashable {
    public let repoKey: String
    public let originHash: String
    public let folderIdentity: FolderIdentity?
    public let configTrust: ConfigTrustLevel
    public let nativeSandbox: Bool
    public let textVersion: Int

    /// `originURL` : URL d'origine telle que rapportee (avec ou sans `.git`) ; normalisee comme `RepositoryReference`.
    public init(originURL: String, folderIdentity: FolderIdentity?, configTrust: ConfigTrustLevel, nativeSandbox: Bool, textVersion: Int = ConsentRules.currentTextVersion) {
        let identity = ConsentRules.originIdentity(of: originURL)
        self.repoKey = identity.repoKey
        self.originHash = identity.hash
        self.folderIdentity = folderIdentity
        self.configTrust = configTrust
        self.nativeSandbox = nativeSandbox
        self.textVersion = textVersion
    }
}

public enum ConsentInvalidReason: Sendable, Hashable {
    case noConsent
    /// Un consentement d'un AUTRE projet ne vaut jamais ici.
    case wrongProject
    case textVersionChanged
    case originChanged
    case folderChanged
    case trustWeakened
    case sandboxWeakened
}

public enum ConsentValidity: Sendable, Hashable {
    case valid
    case invalid(ConsentInvalidReason)
    public var isValid: Bool { self == .valid }
}

/// Regles pures du consentement. Le consentement vaut pour un triplet (projet, depot/dossier, texte) et pour un niveau de risque :
/// plus de confiance accordee a la configuration du depot ou bac a sable retire = nouveau consentement.
public enum ConsentRules {
    /// Version du texte de consentement actuellement affiche (a incrementer a chaque changement de fond du texte).
    public static let currentTextVersion = 1

    public static func evaluate(_ record: ConsentRecord?, for projectID: UUID, observed: ConsentObservation) -> ConsentValidity {
        guard let record else { return .invalid(.noConsent) }
        guard record.projectID == projectID else { return .invalid(.wrongProject) }
        guard record.textVersion == observed.textVersion else { return .invalid(.textVersionChanged) }
        guard record.repoKey == observed.repoKey, record.originHash == observed.originHash else { return .invalid(.originChanged) }
        // Identite inconnue (nil) cote observe = non prouvee = invalide ; jamais de consentement sans identite (voir `ProjectService`).
        guard let recorded = record.folderIdentity, recorded == observed.folderIdentity else { return .invalid(.folderChanged) }
        // `repository` n'est pas livre en v1 : jamais valide, meme si un accord ancien porte ce niveau.
        guard observed.configTrust.isActivable, observed.configTrust.exposure <= record.configTrust.exposure else { return .invalid(.trustWeakened) }
        if record.nativeSandbox, !observed.nativeSandbox { return .invalid(.sandboxWeakened) }
        return .valid
    }

    /// Cle de depot et hachage SHA-256 (hexadecimal) de l'URL d'origine normalisee en minuscules.
    static func originIdentity(of originURL: String) -> (repoKey: String, hash: String) {
        let normalized: String
        let key: String
        if let reference = try? RepositoryReference.parse(originURL) {
            normalized = reference.canonicalURL.lowercased()
            key = reference.repoKey
        } else {
            normalized = originURL.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            key = normalized
        }
        let digest = SHA256.hash(data: Data(normalized.utf8))
        return (key, digest.map { String(format: "%02x", $0) }.joined())
    }
}
