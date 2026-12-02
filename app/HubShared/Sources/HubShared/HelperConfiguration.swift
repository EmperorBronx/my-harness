import Foundation

/// Niveaux LIVRABLES en v1 de la prise en compte de la configuration du depot (E11, E12). Ordre : du plus restrictif au moins restrictif.
/// Le niveau « Confiance au depot » (hooks, `.mcp.json` et reglages du depot executes sans dialogue : F-04) n'est PAS livre en v1 :
/// il n'existe pas dans ce type, donc aucun appel (ni helper, ni mock) ne peut l'activer. `ConfigTrustLevel.repository` cote HubCore
/// n'est conserve que pour la compatibilite du schema SwiftData et n'a pas d'equivalent ici.
public enum RepositoryConfigTrust: Sendable, Hashable, Codable, CaseIterable {
    /// Mode isole (`--safe-mode`) : aucune configuration (CLAUDE.md, hooks, MCP, skills) chargee. Defaut POUR UN DEPOT TIERS.
    case isolated
    /// Seule la configuration de l'utilisateur est chargee (`--setting-sources user`) ; celle du depot ne l'est pas.
    /// Defaut pour un depot de l'utilisateur.
    case notLoaded

    /// 0 = le plus restrictif. Sert a detecter un affaiblissement.
    public var looseness: Int {
        switch self {
        case .isolated: 0
        case .notLoaded: 1
        }
    }
}

public enum WebAccess: Sendable, Hashable, Codable { case disabled, enabled }

/// Configuration VALIDEE ET TENUE COTE HELPER. Aucun de ces reglages n'est un parametre de lancement (F-07).
/// Valeurs par defaut = celles de l'architecture (D6, D7), les plus restrictives compatibles avec l'usage normal. Durees en secondes.
///
/// Point ouvert (P-A8, E12) : `repositoryConfigTrust` est ICI un reglage global du helper. Le passage automatique en mode
/// isole pour un depot TIERS exige une provenance par projet (`isThirdParty`, architecture §7.2, marquee [HYPOTHESE]) qui n'est
/// pas encore dans le contrat : elle sera ajoutee avec la reponse du helper a `registerProject` (4a-3/4b-2), pas ici.
public struct HelperConfiguration: Sendable, Hashable, Codable {
    public static let concurrencyRange = 1...3
    public static let durationRange = 60...28_800     // 1 min a 8 h
    public static let `default` = HelperConfiguration(
        nativeSandbox: true, repositoryConfigTrust: .notLoaded, webAccess: .disabled,
        maxConcurrentRuns: 3, maxRunDurationSeconds: 7_200)

    public var nativeSandbox: Bool
    public var repositoryConfigTrust: RepositoryConfigTrust
    public var webAccess: WebAccess
    public var maxConcurrentRuns: Int
    public var maxRunDurationSeconds: Int

    public init(nativeSandbox: Bool, repositoryConfigTrust: RepositoryConfigTrust, webAccess: WebAccess,
                maxConcurrentRuns: Int, maxRunDurationSeconds: Int) {
        self.nativeSandbox = nativeSandbox
        self.repositoryConfigTrust = repositoryConfigTrust
        self.webAccess = webAccess
        self.maxConcurrentRuns = maxConcurrentRuns
        self.maxRunDurationSeconds = maxRunDurationSeconds
    }

    public var isWithinBounds: Bool {
        Self.concurrencyRange.contains(maxConcurrentRuns) && Self.durationRange.contains(maxRunDurationSeconds)
    }

    /// Vrai si `self` est moins restrictive que `current` sur au moins un reglage.
    public func isWeakening(from current: HelperConfiguration) -> Bool {
        (current.nativeSandbox && !nativeSandbox)
            || repositoryConfigTrust.looseness > current.repositoryConfigTrust.looseness
            || (current.webAccess == .disabled && webAccess == .enabled)
            || maxConcurrentRuns > current.maxConcurrentRuns
            || maxRunDurationSeconds > current.maxRunDurationSeconds
    }
}
