import Foundation
import HubShared

/// Comment le clonage s'authentifie aupres de GitHub. Le jeton n'est lu (Trousseau) QUE pour `storedToken` : un depot public se clone
/// sans jeton, et l'interface ne propose le jeton qu'apres un echec `notFoundOrPrivate` (ou pour un depot connu comme prive).
public enum CloneAccess: Sendable, Hashable {
    case anonymous
    case storedToken
}

/// Demande de clonage presentee par l'interface. `parent` vient d'un choix de dossier par l'utilisateur (panneau systeme).
public struct CloneStartRequest: Sendable {
    public let repository: RepositoryReference
    public let parent: ProjectLocation
    /// Absent : nom du depot.
    public let folderName: FolderName?
    /// Absent ou vide : nom du depot (regles de nom de `ProjectRules`).
    public let projectName: String?
    public let access: CloneAccess
    /// « Recommencer » apres une interruption : la ligne `interrupted` de CE projet est reprise (elle repasse a `cloning`) au lieu d'etre
    /// supprimee d'abord ; si la relance ne demarre pas, elle redevient `interrupted`. `nil` : nouveau projet.
    public let restarting: UUID?

    public init(repository: RepositoryReference, parent: ProjectLocation, folderName: FolderName? = nil,
                projectName: String? = nil, access: CloneAccess = .anonymous, restarting: UUID? = nil) {
        self.restarting = restarting
        self.repository = repository
        self.parent = parent
        self.folderName = folderName
        self.projectName = projectName
        self.access = access
    }
}

/// Refus immediat d'un clonage (avant toute tache). Aucune valeur associee ne porte de texte git, de chemin ni de secret.
public enum CloneStartError: Error, Sendable, Hashable {
    /// Un clonage est deja en cours : aucune seconde tache n'est creee.
    case busy
    /// Outils en ligne de commande d'Apple absents : precondition, pas une des 7 causes d'echec.
    case commandLineToolsMissing
    /// `CloneAccess.storedToken` demande mais aucun jeton enregistre.
    case tokenRequired
    /// Le Trousseau n'a pas rendu le jeton.
    case tokenUnreadable
    /// Nom invalide, depot ou dossier deja pris (`duplicateRepository`, `duplicateFolder` portent le projet existant), stockage.
    case project(ProjectError)
    /// Le nom de dossier ou le parent ne forment pas une destination valide.
    case invalidDestination
    /// Le helper est injoignable (connexion perdue, non autorise, protocole incompatible).
    case helperUnreachable
    /// Le helper a refuse la demande ; cause normalisee parmi les 7 (jamais de texte brut).
    case failed(CloneFailureKind)
    /// Annule avant que le helper ait demarre.
    case cancelled

    /// Correspondance des erreurs du helper vers un refus de demarrage.
    static func from(_ error: HelperError) -> CloneStartError {
        switch error {
        case .busy: .busy
        case .gitUnavailable: .commandLineToolsMissing
        case .connectionLost, .unavailable, .unauthorizedClient, .incompatibleProtocol: .helperUnreachable
        case .invalidRequest, .limitReached, .unknownProject, .unknownClone, .folderUnavailable, .consentInvalid,
             .confirmationRequired, .confirmationInvalid: .failed(.other)
        }
    }
}

extension CloneStartError: LocalizedError {
    public var errorDescription: String? {
        switch self {
        case .busy:
            String(localized: "Un clonage est déjà en cours.", bundle: .module)
        case .commandLineToolsMissing:
            String(localized: "Les outils en ligne de commande d’Apple sont nécessaires pour cloner un dépôt.", bundle: .module)
        case .tokenRequired:
            String(localized: "Aucun jeton GitHub n’est enregistré. Ajoutez-le dans les Réglages.", bundle: .module)
        case .tokenUnreadable:
            String(localized: "Le jeton GitHub n’a pas pu être lu dans le Trousseau.", bundle: .module)
        case .project(let error):
            error.errorDescription
        case .invalidDestination:
            String(localized: "Le dossier de destination n’est pas valide.", bundle: .module)
        case .helperUnreachable:
            String(localized: "Le service de clonage est injoignable.", bundle: .module)
        case .failed:
            String(localized: "Le clonage n’a pas pu démarrer.", bundle: .module)
        case .cancelled:
            String(localized: "Clonage annulé.", bundle: .module)
        }
    }
}

/// Issue d'un clonage, presentable. Une seule par clonage : terminee OU annulee, jamais les deux.
public enum CloneResult: Sendable, Hashable {
    /// Clone et enregistre : le projet est `ready`, identite du dossier fournie par le helper.
    case completed(ProjectSnapshot)
    /// Clone, mais l'enregistrement local a echoue (stockage) ou le depot cloné ne correspond pas : rien n'est supprime.
    case completedUnregistered(ProjectError)
    /// `cleanup` : le helper a-t-il CONFIRME la suppression du dossier partiel ? (`notConfirmed` : ne jamais ecrire « supprime »).
    case failed(CloneFailureKind, cleanup: CloneCleanup)
    case cancelled(cleaned: Bool)
    /// Helper ou connexion perdus avant l'issue ; le projet reste `interrupted` (voir `recoverInterruptedClones`).
    case interrupted
}

/// Flux observable par l'interface. Terminer l'iteration (ou annuler la tache qui itere) ANNULE le clonage en cours.
public enum CloneUpdate: Sendable, Hashable {
    case progress(CloneProgress)
    /// L'annulation est demandee, l'issue n'est pas encore connue (elle peut etre `completed` si trop tard).
    case cancelling
    case finished(CloneResult)
}

/// Ce que le helper a repondu quand on lui a signale un clonage interrompu.
public enum CloneCleanupStatus: Sendable, Hashable {
    /// Le helper connait le clonage et a recu la demande ; c'est lui seul qui supprime (apres ses propres controles).
    case signaled
    /// Le helper n'a plus aucun enregistrement de ce clonage (son propre nettoyage au demarrage est passe).
    case helperHasNoRecord
    /// Helper injoignable : le signal sera renvoye au prochain demarrage.
    case helperUnavailable
    /// Aucun identifiant de clonage exploitable : rien a signaler.
    case nothingToSignal
}

public struct CloneRecovery: Sendable, Hashable {
    public let projectID: UUID
    public let name: String
    public let cleanup: CloneCleanupStatus
}
