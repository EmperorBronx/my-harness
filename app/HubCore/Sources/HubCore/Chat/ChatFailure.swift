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
        case .serverError, .malformedResponse, .invalidRequest: self = .provider
        case .modelNotFound(let detail): self = .modelNotFound(detail: detail)
        case .cancelled: self = .other
        }
    }

    /// Reessayer a un sens (sinon l'action principale est d'ouvrir Comptes IA).
    public var canRetry: Bool {
        switch self {
        case .keyMissing, .keyRejected: false
        default: true
        }
    }

    /// Action « Ouvrir Comptes IA ».
    public var suggestsAccounts: Bool {
        switch self {
        case .keyMissing, .keyRejected, .quota, .rateLimited: true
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
