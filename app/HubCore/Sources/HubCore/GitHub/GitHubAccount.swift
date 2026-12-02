import Foundation
import HubShared

// MARK: - Etats et resultats presentables

/// Droits du jeton, tels qu'on peut les observer. [HYPOTHESE non verifiee contre la documentation GitHub : aucun acces web au
/// moment de l'ecriture] un jeton « classique » renvoie ses portees dans l'en-tete `X-OAuth-Scopes` ; un jeton « a granularite
/// fine » ne renvoie PAS cet en-tete. La detection des droits d'ecriture d'un jeton fin est donc IMPOSSIBLE par cette requete.
public enum GitHubTokenPermissions: Sendable, Hashable {
    /// Jeton classique dont au moins une portee permet d'ecrire (`repo`, `workflow`, `write:*`, `admin:*`, `delete_repo`...).
    /// Avertissement NON BLOQUANT : une lecture seule est recommandee pour cloner.
    case writeScopeDetected
    /// Jeton classique sans portee d'ecriture reconnue.
    case readOnlyScopes
    /// Pas d'en-tete de portees (jeton fin, ou en-tete absent) : impossible de savoir.
    case undetectable

    public var showsWriteWarning: Bool { self == .writeScopeDetected }

    /// Analyse de l'en-tete `X-OAuth-Scopes` (liste separee par des virgules). Sont tenues pour NON ecrivantes : `read:*`,
    /// `user:email`, `user` n'etant pas dans la liste (il autorise la modification du profil). Tout le reste est suppose ecrivant
    /// (choix prudent : un faux avertissement vaut mieux qu'un jeton trop puissant passe sous silence).
    static func detect(scopesHeader: String?) -> GitHubTokenPermissions {
        guard let header = scopesHeader else { return .undetectable }
        let scopes = header.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces).lowercased() }.filter { !$0.isEmpty }
        let nonWriting: Set<String> = ["user:email"]
        let writes = scopes.contains { !$0.hasPrefix("read:") && !nonWriting.contains($0) }
        return writes ? .writeScopeDetected : .readOnlyScopes
    }
}

/// Raison d'un statut « non verifie » (le test n'a pas pu conclure : ce n'est PAS un refus du jeton).
public enum GitHubUnverifiedReason: Sendable, Hashable { case notTested, offline, timeout, unavailable }

/// Les six etats de la carte (comme `ProviderCard` des cles d'IA).
public enum GitHubConnectionStatus: Sendable, Hashable {
    case notConfigured
    /// Saisie en cours (l'interface a ouvert le champ).
    case editing
    case testing
    case valid(GitHubTokenPermissions)
    case invalid
    case unverified(GitHubUnverifiedReason)
}

public enum GitHubTestOutcome: Sendable, Hashable {
    case valid(GitHubTokenPermissions)
    /// GitHub a refuse le jeton (401, ou 403 sans limite de debit).
    case rejected
    case unreachable
    case timedOut
    /// Erreur GitHub (5xx, limite de debit, reponse inattendue).
    case unavailable
    /// Forme de jeton inutilisable (vide, espaces internes, caracteres non ASCII).
    case malformedToken
    case storageFailed
    /// Un test est deja en cours.
    case busy
    case cancelled

    public var acceptsToken: Bool { if case .valid = self { true } else { false } }
}

public struct GitHubTokenSummary: Sendable, Hashable {
    /// Les 4 derniers caracteres, jamais plus.
    public let last4: String
    public init(last4: String) { self.last4 = last4 }
}

public struct GitHubSaveResult: Sendable, Hashable {
    public let outcome: GitHubTestOutcome
    /// Non nil si et seulement si le jeton a ete enregistre.
    public let summary: GitHubTokenSummary?
}

// MARK: - Compte

/// Jeton d'acces personnel GitHub : enregistrement (apres test reussi), resume, suppression, test de connexion.
///
/// Garanties : le jeton circule en octets (`GitHubCredential`, efface par `zeroize()` apres usage) ; il n'est ni dans l'URL, ni dans
/// un journal, une erreur ou une description. Limites honnetes : la requete HTTP l'exige dans un en-tete (valeur `String`, non
/// effacable), et les copies faites par `Security`, `Data` et l'appelant echappent a l'effacement.
public actor GitHubAccount {
    /// [HYPOTHESE non verifiee] version de l'API a envoyer dans `X-GitHub-Api-Version`.
    static let apiVersion = "2022-11-28"
    static let host = "api.github.com"

    private let store: any GitHubCredentialStore
    private let transport: any HTTPTransport
    private let log: HubLogger
    private let defaultTimeout: Duration

    private var resting: GitHubConnectionStatus = .notConfigured
    private var isEditing = false
    private var isTesting = false
    private var observers: [UUID: AsyncStream<GitHubConnectionStatus>.Continuation] = [:]

    package init(store: any GitHubCredentialStore, transport: any HTTPTransport, logSink: any HubLogSink = NullLogSink(),
                 timeout: Duration = .seconds(10)) {
        self.store = store
        self.transport = transport
        self.log = HubLogger(sink: logSink, category: "GitHub")
        self.defaultTimeout = timeout
    }

    // MARK: Etat observable

    public var status: GitHubConnectionStatus {
        if isTesting { return .testing }
        if isEditing { return .editing }
        return resting
    }

    /// Flux des statuts (valeur courante d'abord). Terminer l'iteration retire l'observateur.
    public func statusUpdates() -> AsyncStream<GitHubConnectionStatus> {
        let (stream, continuation) = AsyncStream<GitHubConnectionStatus>.makeStream(bufferingPolicy: .bufferingNewest(8))
        let id = UUID()
        observers[id] = continuation
        continuation.yield(status)
        continuation.onTermination = { [weak self] _ in
            Task { await self?.removeObserver(id) }
        }
        return stream
    }

    private func removeObserver(_ id: UUID) { observers[id] = nil }

    private func publish() {
        let current = status
        for continuation in observers.values { continuation.yield(current) }
    }

    public func beginEditing() { isEditing = true; publish() }
    public func cancelEditing() { isEditing = false; publish() }

    // MARK: Lecture du Trousseau

    /// Lit le Trousseau et aligne l'etat de repos : sans jeton `notConfigured`, avec jeton `unverified(notTested)` tant qu'aucun
    /// test n'a eu lieu dans cette session.
    @discardableResult
    public func refresh() async throws(GitHubAccountError) -> GitHubTokenSummary? {
        let summary = try await summary()
        switch (summary, resting) {
        case (nil, _): resting = .notConfigured
        case (.some, .notConfigured): resting = .unverified(.notTested)
        default: break
        }
        publish()
        return summary
    }

    /// Resume affichable (4 derniers caracteres). `nil` : aucun jeton.
    public func summary() async throws(GitHubAccountError) -> GitHubTokenSummary? {
        guard let credential = try await store.load() else { return nil }
        defer { credential.zeroize() }
        return GitHubTokenSummary(last4: credential.last4)
    }

    /// Vrai si un jeton est enregistre. Requete d'ATTRIBUTS seule : la valeur n'est jamais lue (F-37).
    public func hasStoredToken() async -> Bool {
        (try? await store.exists()) ?? false
    }

    /// Pour `CloneService` : presence du jeton, ERREUR du Trousseau distinguee de l'absence (`tokenUnreadable` / `tokenRequired`).
    package func storedTokenExists() async throws(GitHubAccountError) -> Bool {
        try await store.exists()
    }

    /// Pour `CloneService` UNIQUEMENT (meme paquet) : une copie independante, que l'appelant doit effacer apres usage.
    package func credentialForClone() async throws(GitHubAccountError) -> GitHubCredential? {
        try await store.load()
    }

    // MARK: Suppression

    public func delete() async throws(GitHubAccountError) {
        try await store.delete()
        resting = .notConfigured
        isEditing = false
        publish()
    }

    // MARK: Test et enregistrement

    /// Teste le jeton stocke et met a jour le statut (valide / invalide / non verifie).
    @discardableResult
    public func testStored(timeout: Duration? = nil) async -> GitHubTestOutcome {
        guard !isTesting else { return .busy }
        let credential: GitHubCredential?
        do { credential = try await store.load() } catch { return .storageFailed }
        guard let credential else {
            resting = .notConfigured
            publish()
            return .malformedToken
        }
        defer { credential.zeroize() }
        isTesting = true
        publish()
        let outcome = await runTest(credential, timeout: timeout ?? defaultTimeout)
        isTesting = false
        switch outcome {
        case .valid(let permissions): resting = .valid(permissions)
        case .rejected: resting = .invalid
        case .unreachable: resting = .unverified(.offline)
        case .timedOut: resting = .unverified(.timeout)
        case .unavailable: resting = .unverified(.unavailable)
        case .malformedToken, .storageFailed, .busy, .cancelled: break
        }
        publish()
        return outcome
    }

    /// Ajout ou remplacement : teste le jeton candidat et ne l'enregistre QUE si le test reussit (un jeton existant n'est jamais
    /// ecrase par un jeton refuse ou non verifiable). `token` : octets du jeton (espaces et retours a la ligne de bordure ignores) ;
    /// l'appelant efface sa propre copie (limite : `Data` ne peut pas etre efface de l'exterieur).
    public func verifyAndSave(token: Data, timeout: Duration? = nil) async -> GitHubSaveResult {
        guard !isTesting else { return GitHubSaveResult(outcome: .busy, summary: nil) }
        guard let credential = GitHubCredential(bytes: Self.trimmed(token)) else {
            return GitHubSaveResult(outcome: .malformedToken, summary: nil)
        }
        defer { credential.zeroize() }
        isTesting = true
        publish()
        let outcome = await runTest(credential, timeout: timeout ?? defaultTimeout)
        isTesting = false
        guard case .valid(let permissions) = outcome else {
            publish()
            return GitHubSaveResult(outcome: outcome, summary: nil)
        }
        do {
            try await store.save(credential)
        } catch {
            publish()
            return GitHubSaveResult(outcome: .storageFailed, summary: nil)
        }
        resting = .valid(permissions)
        isEditing = false
        publish()
        return GitHubSaveResult(outcome: outcome, summary: GitHubTokenSummary(last4: credential.last4))
    }

    // MARK: Requete de test

    private static func trimmed(_ data: Data) -> Data {
        let whitespace: Set<UInt8> = [0x20, 0x09, 0x0A, 0x0D]
        var start = data.startIndex
        var end = data.endIndex
        while start < end, whitespace.contains(data[start]) { start = data.index(after: start) }
        while end > start, whitespace.contains(data[data.index(before: end)]) { end = data.index(before: end) }
        return Data(data[start..<end])
    }

    /// `GET https://api.github.com/user` avec `Authorization: Bearer` et `X-GitHub-Api-Version` [HYPOTHESE non verifiee].
    /// Le jeton n'apparait que dans l'en-tete, jamais dans l'URL.
    static func makeRequest(for credential: GitHubCredential) -> URLRequest? {
        var components = URLComponents()
        components.scheme = "https"
        components.host = host
        components.path = "/user"
        guard let url = components.url else { return nil }
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        let header = credential.withBytes { "Bearer " + String(decoding: $0, as: UTF8.self) }
        request.setValue(header, forHTTPHeaderField: "Authorization")
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue(apiVersion, forHTTPHeaderField: "X-GitHub-Api-Version")
        request.setValue("LuinaHarness", forHTTPHeaderField: "User-Agent")
        request.httpShouldHandleCookies = false
        request.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        return request
    }

    private func runTest(_ credential: GitHubCredential, timeout: Duration) async -> GitHubTestOutcome {
        guard let request = Self.makeRequest(for: credential) else { return .unavailable }
        let secret = credential.withBytes { String(decoding: $0, as: UTF8.self) }
        let transport = self.transport
        let log = self.log
        return await withTaskGroup(of: GitHubTestOutcome.self) { group in
            group.addTask { await Self.perform(request, transport: transport, log: log, secret: secret) }
            group.addTask {
                do { try await Task.sleep(for: timeout) } catch { return .cancelled }
                return .timedOut
            }
            let first = await group.next() ?? .cancelled
            group.cancelAll()
            return Task.isCancelled ? .cancelled : first
        }
    }

    private static func perform(_ request: URLRequest, transport: any HTTPTransport, log: HubLogger, secret: String) async -> GitHubTestOutcome {
        let data: Data
        let head: HTTPResponseHead
        do {
            (data, head) = try await transport.data(for: request)
        } catch {
            if error is CancellationError { return .cancelled }
            if let url = error as? URLError {
                switch url.code {
                case .cancelled: return .cancelled
                case .timedOut: return .timedOut
                default:
                    log.log(.info, "test GitHub : echec reseau URLError \(url.code.rawValue)", secrets: [secret])
                    return .unreachable
                }
            }
            log.log(.info, "test GitHub : echec reseau \(String(describing: type(of: error)))", secrets: [secret])
            return .unreachable
        }
        if (200..<300).contains(head.status) {
            return .valid(GitHubTokenPermissions.detect(scopesHeader: head.headers["x-oauth-scopes"]))
        }
        // Le corps d'erreur n'est JAMAIS repris dans un resultat ; seul un extrait nettoye va au journal (valeur du jeton + motifs GitHub).
        let excerpt = SecretScrubber.scrub(String(decoding: data.prefix(256), as: UTF8.self), secrets: [secret])
        log.log(.info, "test GitHub : HTTP \(head.status) \(excerpt)", secrets: [secret])
        switch head.status {
        case 401:
            return .rejected
        case 403:
            // [HYPOTHESE] une limite de debit repond 403 avec `x-ratelimit-remaining: 0` ou `retry-after` : ce n'est pas un refus du jeton.
            let limited = head.headers["x-ratelimit-remaining"] == "0" || head.headers["retry-after"] != nil
            return limited ? .unavailable : .rejected
        default:
            return .unavailable
        }
    }
}
