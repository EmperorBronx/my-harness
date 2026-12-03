import Foundation

/// Erreurs typees de la couche fournisseurs.
///
/// Les valeurs associees sont des chaines **deja nettoyees** (voir `SecretScrubber`) :
/// elles ne peuvent contenir ni cle d'API ni corps de requete.
public enum AIError: Error, Sendable, Hashable {
    /// Echec reseau (hors ligne, DNS, TLS, delai). Le detail est le code `URLError`, jamais l'URL.
    case network(String)
    /// Limite de debit atteinte (HTTP 429). `retryAfter` en secondes si le serveur l'indique.
    case rateLimited(retryAfter: TimeInterval?)
    /// Quota, plafond de depense ou facturation (HTTP 402, plafond Anthropic).
    case quotaExceeded
    /// Cle refusee par le fournisseur (401, 403, cle invalide ou sans permission).
    case invalidAPIKey
    /// Aucune cle enregistree pour ce fournisseur.
    case missingAPIKey
    /// Reponse inattendue : JSON invalide, flux tronque.
    case malformedResponse(String)
    /// Erreur serveur (5xx, surcharge).
    case serverError(status: Int, message: String)
    /// Requete refusee (400/404), contenu bloque, modele inconnu.
    case invalidRequest(String)
    /// La cle n'est pas limitee a un espace de travail (Anthropic, HTTP 400) : le fournisseur exige alors l'en-tete
    /// `anthropic-workspace-id`, que l'app n'envoie pas. La cle doit etre remplacee.
    case keyNotScopedToWorkspace
    /// Le fournisseur ne reconnait pas l'identifiant du modele (ou la cle n'y a pas acces) : HTTP 404 sur l'envoi,
    /// code `model_not_found`. Le detail est le message du fournisseur, deja nettoye.
    case modelNotFound(String)
    /// Operation annulee par l'appelant.
    case cancelled
}

extension AIError: LocalizedError {
    public var errorDescription: String? {
        switch self {
        case .network:
            String(localized: "Erreur réseau : impossible de joindre le fournisseur.", bundle: .module)
        case .rateLimited:
            String(localized: "Limite de débit atteinte. Réessayez dans un instant.", bundle: .module)
        case .quotaExceeded:
            String(localized: "Quota ou plafond de dépense atteint chez le fournisseur.", bundle: .module)
        case .invalidAPIKey:
            String(localized: "Clé d’API refusée par le fournisseur.", bundle: .module)
        case .missingAPIKey:
            String(localized: "Aucune clé d’API n’est enregistrée pour ce fournisseur.", bundle: .module)
        case .malformedResponse:
            String(localized: "Réponse inattendue du fournisseur.", bundle: .module)
        case .serverError:
            String(localized: "Le fournisseur est indisponible ou surchargé.", bundle: .module)
        case .invalidRequest:
            String(localized: "Le fournisseur a refusé la requête.", bundle: .module)
        case .keyNotScopedToWorkspace:
            String(localized: "La clé d’API n’est pas limitée à un espace de travail.", bundle: .module)
        case .modelNotFound:
            String(localized: "Modèle introuvable chez le fournisseur.", bundle: .module)
        case .cancelled:
            String(localized: "Opération annulée.", bundle: .module)
        }
    }

    /// Detail technique nettoye, pour les journaux (jamais pour l'utilisateur).
    public var technicalDetail: String {
        switch self {
        case .network(let d): "network: \(d)"
        case .rateLimited(let r): "rateLimited retryAfter=\(r.map { String($0) } ?? "nil")"
        case .quotaExceeded: "quotaExceeded"
        case .invalidAPIKey: "invalidAPIKey"
        case .missingAPIKey: "missingAPIKey"
        case .malformedResponse(let d): "malformedResponse: \(d)"
        case .serverError(let s, let m): "serverError \(s): \(m)"
        case .invalidRequest(let d): "invalidRequest: \(d)"
        case .keyNotScopedToWorkspace: "keyNotScopedToWorkspace"
        case .modelNotFound(let d): "modelNotFound: \(d)"
        case .cancelled: "cancelled"
        }
    }
}

extension AIError {
    /// Convertit n'importe quelle erreur en `AIError` sans jamais reprendre de texte brut potentiellement sensible.
    static func normalize(_ error: any Error) -> AIError {
        if let ai = error as? AIError { return ai }
        if error is CancellationError { return .cancelled }
        if let url = error as? URLError {
            if url.code == .cancelled { return .cancelled }
            return .network("URLError \(url.code.rawValue)")
        }
        if error is DecodingError { return .malformedResponse("JSON invalide") }
        return .network(String(describing: type(of: error)))
    }

    /// Execute `body` en convertissant toute erreur en `AIError`.
    static func wrapping<T>(_ body: () async throws -> T) async throws(AIError) -> T {
        do { return try await body() } catch { throw AIError.normalize(error) }
    }
}
