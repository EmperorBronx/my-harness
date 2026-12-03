import Foundation
import Security

public enum CredentialError: Error, Sendable, Hashable {
    /// Cle vide ou mal formee.
    case invalidKey
    /// Erreur Keychain (code `OSStatus`, jamais de valeur).
    case keychain(status: Int32)
}

extension CredentialError: LocalizedError {
    public var errorDescription: String? {
        switch self {
        case .invalidKey: String(localized: "La clé d’API est vide ou mal formée.", bundle: .module)
        case .keychain: String(localized: "Le Trousseau a refusé l’opération.", bundle: .module)
        }
    }
}

/// Stockage des cles d'API. `package` : l'interface ne peut PAS lire une cle (elle passe par `CredentialsService`,
/// qui n'expose que les 4 derniers caracteres).
package protocol CredentialStore: Sendable {
    func save(_ key: APIKey, for provider: ProviderID) async throws(CredentialError)
    func load(for provider: ProviderID) async throws(CredentialError) -> APIKey?
    func delete(for provider: ProviderID) async throws(CredentialError)
}

/// Implementation Keychain (mot de passe generique, un item par fournisseur).
///
/// - `dataProtection: true` utilise le trousseau « data protection » (`kSecUseDataProtectionKeychain`),
///   requis pour App Sandbox / Mac App Store ; il necessite une app signee avec une identite d'equipe.
/// - `dataProtection: false` utilise le trousseau de fichiers classique (suffisant pour un build non signe / tests).
package struct KeychainCredentialStore: CredentialStore {
    package let service: String
    package let dataProtection: Bool

    package init(service: String, dataProtection: Bool) {
        self.service = service
        self.dataProtection = dataProtection
    }

    private func baseQuery(_ provider: ProviderID) -> [String: Any] {
        var query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: provider.rawValue
        ]
        if dataProtection { query[kSecUseDataProtectionKeychain as String] = true }
        return query
    }

    package func save(_ key: APIKey, for provider: ProviderID) async throws(CredentialError) {
        let data = Data(key.reveal().utf8)
        let query = baseQuery(provider)
        var addQuery = query
        addQuery[kSecValueData as String] = data
        addQuery[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        var status = SecItemAdd(addQuery as CFDictionary, nil)
        if status == errSecDuplicateItem {
            status = SecItemUpdate(query as CFDictionary, [kSecValueData as String: data] as CFDictionary)
        }
        guard status == errSecSuccess else { throw .keychain(status: status) }
    }

    package func load(for provider: ProviderID) async throws(CredentialError) -> APIKey? {
        var query = baseQuery(provider)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess else { throw .keychain(status: status) }
        guard let data = item as? Data, let string = String(data: data, encoding: .utf8), let key = APIKey(string) else {
            throw .invalidKey
        }
        return key
    }

    package func delete(for provider: ProviderID) async throws(CredentialError) {
        let status = SecItemDelete(baseQuery(provider) as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else { throw .keychain(status: status) }
    }
}

/// Stockage en memoire (previews, tests). Ne persiste rien.
package actor InMemoryCredentialStore: CredentialStore {
    private var keys: [ProviderID: APIKey] = [:]
    package init() {}
    package func save(_ key: APIKey, for provider: ProviderID) { keys[provider] = key }
    package func load(for provider: ProviderID) -> APIKey? { keys[provider] }
    package func delete(for provider: ProviderID) { keys[provider] = nil }
}

/// Resume affichable d'une cle : jamais plus que les 4 derniers caracteres.
public struct CredentialSummary: Sendable, Hashable {
    public let provider: ProviderID
    public let last4: String
    public init(provider: ProviderID, last4: String) {
        self.provider = provider
        self.last4 = last4
    }
}

/// Facade destinee a l'interface : enregistrer, supprimer, tester une cle ; lire uniquement le resume.
public actor CredentialsService {
    private let store: any CredentialStore
    private let registry: ProviderRegistry

    package init(store: any CredentialStore, registry: ProviderRegistry) {
        self.store = store
        self.registry = registry
    }

    /// Enregistre la cle (apres validation de forme) et renvoie son resume.
    @discardableResult
    public func save(rawKey: String, for provider: ProviderID) async throws(CredentialError) -> CredentialSummary {
        guard let key = APIKey(rawKey) else { throw .invalidKey }
        try await store.save(key, for: provider)
        return CredentialSummary(provider: provider, last4: key.last4)
    }

    public func summary(for provider: ProviderID) async throws(CredentialError) -> CredentialSummary? {
        guard let key = try await store.load(for: provider) else { return nil }
        return CredentialSummary(provider: provider, last4: key.last4)
    }

    public func delete(for provider: ProviderID) async throws(CredentialError) {
        try await store.delete(for: provider)
    }

    /// Teste la connexion : avec `candidateKey` (avant enregistrement) ou, a defaut, avec la cle stockee.
    public func testConnection(provider: ProviderID, candidateKey: String? = nil) async throws(AIError) {
        let aiProvider = try await registry.requireProvider(provider)
        let key: APIKey
        if let candidateKey {
            guard let parsed = APIKey(candidateKey) else { throw .invalidAPIKey }
            key = parsed
        } else {
            let stored: APIKey?
            do { stored = try await store.load(for: provider) } catch { throw .missingAPIKey }
            guard let stored else { throw .missingAPIKey }
            key = stored
        }
        do throws(AIError) {
            try await aiProvider.testConnection(apiKey: key)
        } catch {
            // Le message d'un refus sera AFFICHE : nettoye et borne ici avec la cle reellement testee, quel que soit le fournisseur.
            guard case .invalidRequest(let message) = error else { throw error }
            throw .invalidRequest(ProviderSupport.displayableMessage(message, secrets: [key.reveal()]))
        }
    }

    /// Teste la connexion et renvoie un resultat presentable (jamais d'erreur brute), avec delai maximal.
    /// Annuler la tache appelante donne `.cancelled`.
    public func verify(provider: ProviderID, candidateKey: String? = nil, timeout: Duration = .seconds(10)) async -> ConnectionTestOutcome {
        await withTaskGroup(of: ConnectionTestOutcome.self) { group in
            group.addTask {
                do throws(AIError) {
                    try await self.testConnection(provider: provider, candidateKey: candidateKey)
                    return .valid
                } catch {
                    return ConnectionTestOutcome(error: error)
                }
            }
            group.addTask {
                do { try await Task.sleep(for: timeout) } catch { return .cancelled }
                return .timedOut
            }
            let first = await group.next() ?? .cancelled
            group.cancelAll()
            return Task.isCancelled ? .cancelled : first
        }
    }

    /// Ajout / remplacement : teste la cle candidate, et ne l'enregistre que si le test reussit
    /// (une cle existante n'est jamais ecrasee par une cle refusee).
    public func verifyAndSave(rawKey: String, for provider: ProviderID, timeout: Duration = .seconds(10)) async -> KeySaveResult {
        guard APIKey(rawKey) != nil else { return KeySaveResult(outcome: .malformedKey, summary: nil) }
        let outcome = await verify(provider: provider, candidateKey: rawKey, timeout: timeout)
        guard outcome.acceptsKey else { return KeySaveResult(outcome: outcome, summary: nil) }
        do {
            let summary = try await save(rawKey: rawKey, for: provider)
            return KeySaveResult(outcome: outcome, summary: summary)
        } catch {
            return KeySaveResult(outcome: .storageFailed, summary: nil)
        }
    }
}

/// Resultat d'un test de connexion, destine a l'affichage (voir SPEC 6).
public enum ConnectionTestOutcome: Sendable, Hashable {
    /// Cle acceptee.
    case valid
    /// Cle acceptee mais limite d'utilisation atteinte.
    case validButLimited
    /// Cle refusee (401/403).
    case rejected
    /// Test impossible : pas de connexion.
    case unreachable
    /// Test impossible : delai depasse.
    case timedOut
    /// Test impossible : erreur du fournisseur (5xx, reponse illisible).
    case unavailable
    /// Cle non limitee a un espace de travail (Anthropic) : inutilisable telle quelle, jamais enregistree.
    case keyNotScopedToWorkspace
    /// Requete refusee par le fournisseur (400/404/413/422...). `message` : texte du serveur, NON FIABLE, deja nettoye et borne ;
    /// a afficher en texte brut. Peut etre vide.
    case refused(message: String)
    /// Aucune cle a tester.
    case missingKey
    /// Forme de cle inutilisable (vide, espaces).
    case malformedKey
    /// Le Trousseau a refuse l'ecriture.
    case storageFailed
    /// Annule par l'utilisateur.
    case cancelled

    init(error: AIError) {
        switch error {
        case .invalidAPIKey: self = .rejected
        case .rateLimited, .quotaExceeded: self = .validButLimited
        case .network: self = .unreachable
        case .missingAPIKey: self = .missingKey
        case .cancelled: self = .cancelled
        case .keyNotScopedToWorkspace: self = .keyNotScopedToWorkspace
        case .invalidRequest(let message): self = .refused(message: message)
        case .malformedResponse, .serverError, .modelNotFound: self = .unavailable
        }
    }

    /// Vrai si la cle peut etre enregistree.
    public var acceptsKey: Bool { self == .valid || self == .validButLimited }
    /// Vrai si l'echec vient de la cle (et non d'un probleme de connexion).
    public var isKeyProblem: Bool { self == .rejected || self == .missingKey || self == .malformedKey || self == .keyNotScopedToWorkspace }
    /// Vrai si le test ne valide ni ne rejette la cle (statut « Non verifiee » d'une cle enregistree).
    public var isInconclusive: Bool {
        switch self {
        case .unreachable, .timedOut, .unavailable, .refused, .keyNotScopedToWorkspace: true
        case .valid, .validButLimited, .rejected, .missingKey, .malformedKey, .storageFailed, .cancelled: false
        }
    }
}

public struct KeySaveResult: Sendable, Hashable {
    public let outcome: ConnectionTestOutcome
    /// Non nil si et seulement si la cle a ete enregistree.
    public let summary: CredentialSummary?
}
