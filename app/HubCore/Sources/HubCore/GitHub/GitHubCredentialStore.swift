import Foundation
import HubShared
import Security

public enum GitHubAccountError: Error, Sendable, Hashable {
    /// Jeton vide, trop long ou contenant autre chose que de l'ASCII imprimable sans espace.
    case invalidToken
    /// Erreur du Trousseau (code `OSStatus`, jamais de valeur).
    case keychain(status: Int32)
}

extension GitHubAccountError: LocalizedError {
    public var errorDescription: String? {
        switch self {
        case .invalidToken: String(localized: "Le jeton GitHub est vide ou mal formé.", bundle: .module)
        case .keychain: String(localized: "Le Trousseau a refusé l’opération sur le jeton GitHub.", bundle: .module)
        }
    }
}

/// Stockage du jeton d'acces personnel GitHub : UN seul jeton, sous un service du Trousseau DISTINCT de celui des cles d'IA
/// (`HubCoreServices.githubKeychainService`). `package` : l'interface ne lit jamais le jeton (elle passe par `GitHubAccount`).
package protocol GitHubCredentialStore: Sendable {
    func save(_ credential: GitHubCredential) async throws(GitHubAccountError)
    /// Renvoie une NOUVELLE instance a chaque appel : l'appelant peut l'effacer (`zeroize()`) sans toucher au stockage.
    func load() async throws(GitHubAccountError) -> GitHubCredential?
    func delete() async throws(GitHubAccountError)
    /// Un jeton est-il enregistre ? Requete d'ATTRIBUTS seule : la valeur n'est JAMAIS lue (F-37, pas de `kSecReturnData`).
    func exists() async throws(GitHubAccountError) -> Bool
}

/// Implementation Trousseau (mot de passe generique ; meme politique d'acces que les cles d'IA).
/// Limite : les API `Security`/`Data` font des copies internes que ce code ne peut pas effacer ; seule la copie locale l'est.
package struct KeychainGitHubCredentialStore: GitHubCredentialStore {
    package static let account = "personal-access-token"
    package let service: String
    package let dataProtection: Bool

    package init(service: String, dataProtection: Bool) {
        self.service = service
        self.dataProtection = dataProtection
    }

    private var baseQuery: [String: Any] {
        var query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: Self.account
        ]
        if dataProtection { query[kSecUseDataProtectionKeychain as String] = true }
        return query
    }

    package func save(_ credential: GitHubCredential) async throws(GitHubAccountError) {
        var data = credential.withBytes { Data($0) }
        defer { Self.wipe(&data) }
        guard !data.isEmpty else { throw .invalidToken }
        var addQuery = baseQuery
        addQuery[kSecValueData as String] = data
        addQuery[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        var status = SecItemAdd(addQuery as CFDictionary, nil)
        if status == errSecDuplicateItem {
            status = SecItemUpdate(baseQuery as CFDictionary, [kSecValueData as String: data] as CFDictionary)
        }
        guard status == errSecSuccess else { throw .keychain(status: status) }
    }

    package func load() async throws(GitHubAccountError) -> GitHubCredential? {
        var query = baseQuery
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess else { throw .keychain(status: status) }
        guard let data = item as? Data, let credential = GitHubCredential(bytes: data) else { throw .invalidToken }
        return credential
    }

    package func exists() async throws(GitHubAccountError) -> Bool {
        var query = baseQuery
        query[kSecReturnAttributes as String] = true      // attributs SEULS : ni `kSecReturnData`, ni lecture de la valeur
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        if status == errSecItemNotFound { return false }
        guard status == errSecSuccess else { throw .keychain(status: status) }
        return true
    }

    package func delete() async throws(GitHubAccountError) {
        let status = SecItemDelete(baseQuery as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else { throw .keychain(status: status) }
    }

    private static func wipe(_ data: inout Data) {
        data.withUnsafeMutableBytes { raw in
            if let base = raw.baseAddress, raw.count > 0 { _ = memset_s(base, raw.count, 0, raw.count) }
        }
    }
}

/// Stockage en memoire (tests, demonstration). Ne persiste rien ; chaque `load` renvoie une copie independante.
package actor InMemoryGitHubCredentialStore: GitHubCredentialStore {
    private var bytes: Data?
    /// Compteur observable par les tests : nombre d'ecritures reelles.
    package private(set) var saveCount = 0

    package init() {}

    package func save(_ credential: GitHubCredential) {
        bytes = credential.withBytes { Data($0) }
        saveCount += 1
    }

    package func load() -> GitHubCredential? {
        guard let bytes else { return nil }
        return GitHubCredential(bytes: bytes)
    }

    package func delete() { bytes = nil }

    package func exists() -> Bool { bytes != nil }
}
