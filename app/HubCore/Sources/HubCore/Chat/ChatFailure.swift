import Foundation

/// Nature d'un echec de generation, pour choisir le bandeau et les actions (SPEC 5). Aucune chaine technique.
public enum ChatFailureKind: Sendable, Hashable {
    /// Reseau perdu (ecran 05).
    case network
    /// Limite de debit : reessayer plus tard (ecran 06).
    case rateLimited(retryAfter: TimeInterval?)
    /// Quota / plafond de depense : changer de modele ou de compte (ecran 06).
    case quota
    /// Cle absente ou refusee : ouvrir Comptes IA, pas de Reessayer.
    case keyMissing
    case keyRejected
    /// Cle non limitee a un espace de travail (Anthropic) : a remplacer ; reessayer ne sert a rien.
    case keyNotScopedToWorkspace
    /// Un echec du a la cle (`concernsKey`) apres lequel une cle valide a ete enregistree : il ne reste qu'a reessayer. Jamais
    /// produit par `init(error:)`.
    case keyUpdated
    /// Fournisseur indisponible ou reponse invalide.
    case provider
    /// Le fournisseur ne reconnait pas le modele (ou la cle n'y a pas acces). Le detail du fournisseur est deja nettoye.
    case modelNotFound(detail: String)
    /// Autre (base locale, erreur interne).
    case other

    public init(error: any Error) {
        switch AIError.normalize(error) {
        case .network: self = .network
        case .rateLimited(let after): self = .rateLimited(retryAfter: after)
        case .quotaExceeded: self = .quota
        case .missingAPIKey: self = .keyMissing
        case .invalidAPIKey: self = .keyRejected
        case .keyNotScopedToWorkspace: self = .keyNotScopedToWorkspace
        case .serverError, .malformedResponse, .invalidRequest: self = .provider
        case .modelNotFound(let detail): self = .modelNotFound(detail: detail)
        case .cancelled: self = .other
        }
    }

    /// L'echec tient a la cle elle-meme : il demande de l'ajouter ou de la remplacer.
    public var concernsKey: Bool {
        switch self {
        case .keyMissing, .keyRejected, .keyNotScopedToWorkspace: true
        default: false
        }
    }

    /// Reessayer a un sens (sinon l'action principale est d'ouvrir Comptes IA).
    public var canRetry: Bool {
        switch self {
        case .keyMissing, .keyRejected, .keyNotScopedToWorkspace: false
        default: true
        }
    }

    /// Action « Ouvrir Comptes IA ».
    public var suggestsAccounts: Bool {
        switch self {
        case .keyMissing, .keyRejected, .keyNotScopedToWorkspace, .quota, .rateLimited: true
        default: false
        }
    }

    /// Action « Changer de modele ».
    public var suggestsModelChange: Bool {
        switch self {
        case .quota, .rateLimited, .provider, .modelNotFound: true
        default: false
        }
    }

    /// Avertissement (quota, debit) plutot qu'erreur.
    public var isWarning: Bool {
        switch self {
        case .quota, .rateLimited: true
        default: false
        }
    }
}
