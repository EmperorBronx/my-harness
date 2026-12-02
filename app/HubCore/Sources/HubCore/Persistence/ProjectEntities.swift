import Foundation
import SwiftData
import HubShared

/// Etat du dossier d'un projet, tel que dernierement calcule par le helper (lot 4a-3). Ici : champ et valeurs seulement.
public enum ProjectFolderState: String, Sendable, Codable, Hashable {
    /// Jamais verifie ou present au dernier controle.
    case available
    /// Le helper ne retrouve plus le dossier.
    case missing
}

/// Etat de clonage (rempli par `CloneService`, lot 4a-2).
public enum ProjectCloneState: String, Sendable, Codable, Hashable {
    case cloning, ready, failed, interrupted
}

/// Niveau de confiance de la configuration du depot pour le CLI (F-01). Ordre = exposition croissante.
///
/// v1 (E11, E12) : seuls `isolated` et `notLoaded` sont ACTIVABLES (ils correspondent a `HubShared.RepositoryConfigTrust`).
/// `repository` (« Confiance au depot » : hooks et `.mcp.json` du depot executes sans dialogue, F-04) n'est PAS livre en v1 ;
/// le cas est conserve uniquement pour que les valeurs deja ecrites par le schema V3 restent lisibles. Il n'a pas d'equivalent
/// dans le contrat du helper, `ProjectService.grantConsent` le refuse et `ConsentRules.evaluate` ne le tient jamais pour valide.
public enum ConfigTrustLevel: String, Sendable, Codable, Hashable, CaseIterable {
    /// `--safe-mode` : aucune configuration (CLAUDE.md, hooks, MCP, skills) chargee. Defaut pour un depot tiers.
    case isolated
    /// Defaut : seule la configuration de l'utilisateur est chargee ; celle du depot ne l'est PAS (« non chargee »).
    case notLoaded
    /// COMPATIBILITE DE SCHEMA SEULEMENT, jamais activable en v1 : hooks, `.mcp.json` et reglages du depot s'executent sans dialogue.
    case repository

    /// Niveaux qu'une interface ou un reglage peut proposer en v1 (jamais `repository`).
    public static let activable: [ConfigTrustLevel] = [.isolated, .notLoaded]

    public var isActivable: Bool { self != .repository }

    /// Plus la valeur est elevee, plus le depot peut executer de code.
    public var exposure: Int {
        switch self {
        case .isolated: 0
        case .notLoaded: 1
        case .repository: 2
        }
    }

    /// Niveau du contrat du helper ; `nil` pour `repository` (non livre : ne doit jamais etre transmis au helper).
    public var helperLevel: RepositoryConfigTrust? {
        switch self {
        case .isolated: .isolated
        case .notLoaded: .notLoaded
        case .repository: nil
        }
    }

    public init(helperLevel: RepositoryConfigTrust) {
        switch helperLevel {
        case .isolated: self = .isolated
        case .notLoaded: self = .notLoaded
        }
    }
}

/// Codage JSON de l'identite d'un dossier (type `HubShared.FolderIdentity`, fourni par le helper) pour le stockage SwiftData.
/// Le type est UNIQUE (defini dans HubShared) : un `UInt64` local aurait diverge du `Int64` du contrat (`st_dev` est signe).
/// Compatibilite : les anciens enregistrements (peripherique positif) se decodent a l'identique.
extension FolderIdentity {
    var encoded: Data? { try? JSONEncoder().encode(self) }
    static func decode(_ data: Data?) -> FolderIdentity? {
        guard let data else { return nil }
        return try? JSONDecoder().decode(FolderIdentity.self, from: data)
    }
}

/// Projet = depot GitHub clone (ou ajoute) dans un dossier. Public pour `@Query` ; ecritures par `ProjectStore` seulement.
/// Aucun secret : l'URL d'origine est canonique et sans identifiants (`RepositoryReference`).
@Model
public final class ProjectEntity {
    @Attribute(.unique) public var id: UUID
    /// 1 a 60 caracteres, borne retiree.
    public var name: String
    public var repoOwner: String
    public var repoName: String
    /// `proprietaire/depot` en minuscules : un depot = un seul projet.
    @Attribute(.unique) public var repoKey: String
    /// URL d'origine canonique (`https://github.com/Owner/Repo`), sans identifiants.
    public var originDisplay: String
    /// Chemin canonique du dossier : un dossier = un seul projet. Conserve ici car le helper est sans etat ;
    /// l'interface n'affiche que `folderLabel`.
    @Attribute(.unique) public var folderPath: String
    /// Libelle affichable abrege (ex. `~/Developer/depot`), calcule par l'appelant ; jamais le chemin complet par defaut.
    public var folderLabel: String
    /// `FolderIdentity` encodee (JSON borne), fournie par le helper.
    public var folderIdentity: Data?
    public var createdByHub: Bool
    public var addedAt: Date
    public var updatedAt: Date
    public var cloneStateRaw: String
    public var partialPath: String?
    public var folderStateRaw: String
    public var folderCheckedAt: Date?
    public var currentBranch: String?
    public var configTrustRaw: String
    public var nativeSandbox: Bool

    public init(
        id: UUID = UUID(), name: String, repoOwner: String, repoName: String, repoKey: String, originDisplay: String,
        folderPath: String, folderLabel: String, folderIdentity: Data?, createdByHub: Bool, addedAt: Date = .now
    ) {
        self.id = id
        self.name = name
        self.repoOwner = repoOwner
        self.repoName = repoName
        self.repoKey = repoKey
        self.originDisplay = originDisplay
        self.folderPath = folderPath
        self.folderLabel = folderLabel
        self.folderIdentity = folderIdentity
        self.createdByHub = createdByHub
        self.addedAt = addedAt
        self.updatedAt = addedAt
        self.cloneStateRaw = ProjectCloneState.ready.rawValue
        self.partialPath = nil
        self.folderStateRaw = ProjectFolderState.available.rawValue
        self.folderCheckedAt = nil
        self.currentBranch = nil
        self.configTrustRaw = ConfigTrustLevel.notLoaded.rawValue
        self.nativeSandbox = true
    }
}

/// Consentement a l'autonomie complete, UN par projet (F-01). Jamais transferable : cle = `projectID`.
@Model
public final class ProjectConsentEntity {
    @Attribute(.unique) public var projectID: UUID
    /// Depot au moment du consentement (`repoKey`) et hachage SHA-256 de l'URL d'origine canonique.
    public var repoKey: String
    public var originHash: String
    /// `FolderIdentity` au moment du consentement.
    public var folderIdentity: Data?
    /// Version du texte de consentement accepte.
    public var textVersion: Int
    public var configTrustRaw: String
    public var nativeSandbox: Bool
    public var grantedAt: Date

    public init(
        projectID: UUID, repoKey: String, originHash: String, folderIdentity: Data?, textVersion: Int,
        configTrustRaw: String, nativeSandbox: Bool, grantedAt: Date
    ) {
        self.projectID = projectID
        self.repoKey = repoKey
        self.originHash = originHash
        self.folderIdentity = folderIdentity
        self.textVersion = textVersion
        self.configTrustRaw = configTrustRaw
        self.nativeSandbox = nativeSandbox
        self.grantedAt = grantedAt
    }
}
