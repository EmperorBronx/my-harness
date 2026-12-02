import Foundation

/// Demande de clonage. N'est PAS `Codable` (elle porte le jeton) : le journal et le transport utilisent `summary`
/// et un argument `Data` separe pour le jeton. Aucune URL, aucun executable, aucun argument : le helper reconstruit tout.
public struct CloneRequest: Sendable {
    public let id: CloneID
    public let repository: RepositoryReference
    public let parent: ProjectLocation
    public let folderName: FolderName
    public let credential: GitHubCredential?

    public init(id: CloneID = CloneID(), repository: RepositoryReference, parent: ProjectLocation,
                folderName: FolderName, credential: GitHubCredential? = nil) {
        self.id = id
        self.repository = repository
        self.parent = parent
        self.folderName = folderName
        self.credential = credential
    }

    public var summary: CloneRequestSummary {
        CloneRequestSummary(id: id, repository: repository, folderName: folderName, hasCredential: credential != nil)
    }
}

/// Forme journalisable d'une demande : sans jeton, sans chemin.
public struct CloneRequestSummary: Sendable, Hashable, Codable {
    public let id: CloneID
    public let repository: RepositoryReference
    public let folderName: FolderName
    public let hasCredential: Bool
}

public enum CloneStage: Sendable, Hashable, Codable {
    case connecting, downloading, preparing

    var rank: Int {
        switch self {
        case .connecting: 0
        case .downloading: 1
        case .preparing: 2
        }
    }
}

/// Progression lisible : etape + pourcentage optionnel (0...100, seulement pendant le telechargement).
public struct CloneProgress: Sendable, Hashable, Codable {
    public let stage: CloneStage
    public let percent: Int?

    public init(stage: CloneStage, percent: Int? = nil) {
        self.stage = stage
        self.percent = (stage == .downloading) ? percent.map { min(100, max(0, $0)) } : nil
    }

    public static let connecting = CloneProgress(stage: .connecting)
    public static let preparing = CloneProgress(stage: .preparing)
    public static func downloading(_ percent: Int?) -> CloneProgress { CloneProgress(stage: .downloading, percent: percent) }
}

/// Les 7 causes de l'addendum (§6). `cancelled(cleaned:)` : `cleaned` n'est vrai que si le helper confirme
/// avoir supprime le dossier partiel. « Outils en ligne de commande absents » n'est pas ici (`GitAvailability`).
public enum CloneFailureKind: Sendable, Hashable, Codable {
    case notFoundOrPrivate, tokenRejected, network, destinationExists, insufficientSpace
    case cancelled(cleaned: Bool)
    case other

    public static let allRepresentatives: [CloneFailureKind] = [
        .notFoundOrPrivate, .tokenRejected, .network, .destinationExists, .insufficientSpace,
        .cancelled(cleaned: true), .other
    ]
}

public struct ClonedRepository: Sendable, Hashable, Codable {
    public let project: RegisteredProject
    public let folderName: FolderName
    public init(project: RegisteredProject, folderName: FolderName) {
        self.project = project
        self.folderName = folderName
    }
}

/// Issue d'un clonage. `interrupted` : le helper est mort ou la connexion perdue avant l'issue.
public enum CloneOutcome: Sendable, Hashable, Codable {
    case completed(ClonedRepository)
    case failed(CloneFailureKind)
    case interrupted
}

/// Confirmation de nettoyage du dossier partiel apres un ECHEC (extension 4a-3 du contrat, protocole 1.1, voir CONTRAT.md « Ecarts »).
/// Emise par le helper AVANT `finished(.failed(...))` : `confirmed` seulement si le helper a verifie la disparition du dossier partiel.
/// Un helper qui n'emet rien (version 1.0, mock non configure) = `notConfirmed` cote app : jamais de « supprime » sans confirmation.
public enum CloneCleanup: Sendable, Hashable, Codable {
    case confirmed
    case notConfirmed
}

public enum CloneEvent: Sendable, Hashable, Codable {
    case progress(CloneProgress)
    /// Nettoyage apres un echec (voir `CloneCleanup`). Absent pour une reussite et pour `cancelled(cleaned:)` (qui porte deja `cleaned`).
    case cleanup(CloneCleanup)
    case finished(CloneOutcome)
}
