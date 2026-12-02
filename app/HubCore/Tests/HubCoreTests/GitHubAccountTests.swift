import Foundation
import Testing
import HubShared
@testable import HubCore

// Jetons FICTIFS (ne sont pas des secrets reels).
private let classicToken = "ghp_FAKEFAKEFAKE0123456789abcdefABCDEF"
private let otherToken = "ghp_OTHEROTHER9876543210zyxwvuZYXWVU"
private let fineGrainedToken = "github_pat_FAKEFAKE0123456789_ABCDEFGHIJKLMNOPQRSTUVWXYZabcdef"
/// Fragment distinctif commun a tout rendu qui laisserait fuir `classicToken`.
private let tokenFragment = "0123456789abcdef"

private func data(_ text: String) -> Data { Data(text.utf8) }

/// Transport dont la reponse n'est rendue qu'apres ouverture de la porte (annulable : le flux d'attente l'est).
private struct GatedTransport: HTTPTransport {
    let inner: ScriptedTransport
    let gate: AsyncStream<Void>

    func data(for request: URLRequest) async throws -> (Data, HTTPResponseHead) {
        var iterator = gate.makeAsyncIterator()
        _ = await iterator.next()
        try Task.checkCancellation()
        return try await inner.data(for: request)
    }

    func lines(for request: URLRequest) async throws -> (HTTPResponseHead, AsyncThrowingStream<String, any Error>) {
        throw URLError(.unsupportedURL)
    }
}

/// Magasin qui garde les references recues : permet de verifier que le jeton a ete efface apres usage.
private actor SpyGitHubStore: GitHubCredentialStore {
    private let inner = InMemoryGitHubCredentialStore()
    private(set) var saved: [GitHubCredential] = []
    func save(_ credential: GitHubCredential) async throws(GitHubAccountError) { saved.append(credential); await inner.save(credential) }
    func load() async throws(GitHubAccountError) -> GitHubCredential? { loadCount += 1; return await inner.load() }
    func delete() async throws(GitHubAccountError) { await inner.delete() }
    private(set) var loadCount = 0
    func exists() async throws(GitHubAccountError) -> Bool { await inner.exists() }
    var saveCount: Int { get async { await inner.saveCount } }
}

private func ok(scopes: String? = nil) -> ScriptedTransport.Reply {
    .body(status: 200, headers: scopes.map { ["x-oauth-scopes": $0] } ?? [:], text: #"{"login":"octocat"}"#)
}

@Suite("GitHubAccount : jeton, test de connexion, 6 etats")
struct GitHubAccountTests {
    private func account(_ replies: [ScriptedTransport.Reply], store: any GitHubCredentialStore = InMemoryGitHubCredentialStore(),
                         sink: CapturingLogSink = CapturingLogSink(), timeout: Duration = .seconds(5)) -> (GitHubAccount, ScriptedTransport) {
        let transport = ScriptedTransport(replies)
        return (GitHubAccount(store: store, transport: transport, logSink: sink, timeout: timeout), transport)
    }

    // MARK: Requete

    @Test("Requete de test : GET https://api.github.com/user, Bearer en en-tete, version d'API, jeton absent de l'URL et du corps")
    func requestShape() async throws {
        let (account, transport) = account([ok()])
        let result = await account.verifyAndSave(token: data(classicToken))
        #expect(result.outcome.acceptsToken)
        let request = try #require(transport.requests.first)
        #expect(request.httpMethod == "GET" && request.httpBody == nil)
        #expect(request.url?.absoluteString == "https://api.github.com/user")
        #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer \(classicToken)")
        #expect(request.value(forHTTPHeaderField: "X-GitHub-Api-Version") == GitHubAccount.apiVersion)
        #expect(request.value(forHTTPHeaderField: "Accept") == "application/vnd.github+json")
        let urlText = request.url?.absoluteString ?? ""
        #expect(!urlText.contains("ghp_") && !urlText.contains(tokenFragment))
    }

    // MARK: Les 6 etats

    @Test("Etats : non configure, saisie, test en cours, valide, invalide, non verifie")
    func sixStates() async throws {
        let store = InMemoryGitHubCredentialStore()
        let gate = AsyncStream<Void>.makeStream()
        let transport = GatedTransport(inner: ScriptedTransport([ok(), .body(status: 401, text: "{}"), .body(status: 503, text: "x"), .failure(URLError(.notConnectedToInternet))]), gate: gate.stream)
        let account = GitHubAccount(store: store, transport: transport, timeout: .seconds(5))

        // 1. non configure
        #expect(await account.status == .notConfigured)
        try await account.refresh()
        #expect(await account.status == .notConfigured)

        // 2. saisie
        await account.beginEditing()
        #expect(await account.status == .editing)

        // 3. test en cours (observe par le flux de statuts), puis 4. valide
        let updates = await account.statusUpdates()
        let saving = Task { await account.verifyAndSave(token: data(classicToken)) }
        for await status in updates where status == .testing { break }
        #expect(await account.status == .testing)
        gate.continuation.yield(())
        let saved = await saving.value
        #expect(saved.summary?.last4 == "CDEF")
        #expect(await account.status == .valid(.undetectable), "pas d'en-tete de portees : droits indetectables")

        // 5. invalide
        gate.continuation.yield(())
        #expect(await account.testStored() == .rejected)
        #expect(await account.status == .invalid)

        // 6. non verifie (erreur GitHub, puis hors ligne) : ce n'est PAS un refus
        gate.continuation.yield(())
        #expect(await account.testStored() == .unavailable)
        #expect(await account.status == .unverified(.unavailable))
        gate.continuation.yield(())
        #expect(await account.testStored() == .unreachable)
        #expect(await account.status == .unverified(.offline))
    }

    @Test("Jeton deja enregistre au demarrage : « non verifie » tant qu'aucun test n'a eu lieu ; suppression = non configure")
    func refreshAndDelete() async throws {
        let store = InMemoryGitHubCredentialStore()
        await store.save(try #require(GitHubCredential(bytes: data(classicToken))))
        let (account, _) = account([ok()], store: store)
        #expect(try await account.refresh()?.last4 == "CDEF")
        #expect(await account.status == .unverified(.notTested))
        try await account.delete()
        #expect(await account.status == .notConfigured)
        #expect(try await account.summary() == nil)
        #expect(await !account.hasStoredToken())
    }

    @Test("F-37 : hasStoredToken ne lit JAMAIS la valeur (requete d'attributs seule)")
    func hasStoredTokenDoesNotReadValue() async throws {
        let store = SpyGitHubStore()
        try await store.save(try #require(GitHubCredential(bytes: data(classicToken))))
        let (account, _) = account([ok()], store: store)
        #expect(await account.hasStoredToken())
        #expect(await store.loadCount == 0)
        try await store.delete()
        #expect(await !account.hasStoredToken())
        #expect(await store.loadCount == 0)
    }

    @Test("Delai depasse : non verifie (delai), annulation = aucun changement")
    func timeoutAndCancel() async throws {
        let store = InMemoryGitHubCredentialStore()
        await store.save(try #require(GitHubCredential(bytes: data(classicToken))))
        let gate = AsyncStream<Void>.makeStream()
        let account = GitHubAccount(store: store, transport: GatedTransport(inner: ScriptedTransport([ok()]), gate: gate.stream), timeout: .milliseconds(80))
        #expect(await account.testStored() == .timedOut)
        #expect(await account.status == .unverified(.timeout))

        let task = Task { await account.testStored(timeout: .seconds(30)) }
        for await status in await account.statusUpdates() where status == .testing { break }
        task.cancel()
        #expect(await task.value == .cancelled)
        #expect(await account.status == .unverified(.timeout), "une annulation ne change pas le dernier verdict")
    }

    @Test("Un second test pendant un test : busy, aucune seconde requete")
    func busy() async throws {
        let gate = AsyncStream<Void>.makeStream()
        let scripted = ScriptedTransport([ok()])
        let account = GitHubAccount(store: InMemoryGitHubCredentialStore(), transport: GatedTransport(inner: scripted, gate: gate.stream))
        let first = Task { await account.verifyAndSave(token: data(classicToken)) }
        for await status in await account.statusUpdates() where status == .testing { break }
        #expect(await account.verifyAndSave(token: data(otherToken)).outcome == .busy)
        gate.continuation.yield(())
        #expect(await first.value.outcome.acceptsToken)
        #expect(scripted.requests.count == 1)
    }

    // MARK: Statuts HTTP

    @Test("Classification des reponses", arguments: [
        (200, [String: String](), GitHubTestOutcome.valid(.undetectable)),
        (401, [:], .rejected),
        (403, [:], .rejected),
        (403, ["x-ratelimit-remaining": "0"], .unavailable),
        (403, ["retry-after": "30"], .unavailable),
        (429, [:], .unavailable),
        (404, [:], .unavailable),
        (500, [:], .unavailable),
        (503, [:], .unavailable)
    ])
    func classification(status: Int, headers: [String: String], expected: GitHubTestOutcome) async throws {
        let store = InMemoryGitHubCredentialStore()
        await store.save(try #require(GitHubCredential(bytes: data(classicToken))))
        let (account, _) = account([.body(status: status, headers: headers, text: "{}")], store: store)
        #expect(await account.testStored() == expected)
    }

    // MARK: Droits d'ecriture

    @Test("Portees d'un jeton classique : ecriture detectee (avertissement non bloquant), lecture seule, indetectable", arguments: [
        ("repo, workflow", GitHubTokenPermissions.writeScopeDetected),
        ("public_repo", .writeScopeDetected),
        ("read:user, repo", .writeScopeDetected),
        ("write:packages", .writeScopeDetected),
        ("admin:org", .writeScopeDetected),
        ("read:user, user:email, read:org", .readOnlyScopes),
        ("", .readOnlyScopes)
    ])
    func scopes(header: String, expected: GitHubTokenPermissions) async throws {
        let (account, _) = account([ok(scopes: header)])
        let result = await account.verifyAndSave(token: data(classicToken))
        #expect(result.outcome == .valid(expected))
        #expect(result.summary != nil, "l'avertissement n'empeche JAMAIS l'enregistrement")
        #expect(expected.showsWriteWarning == (expected == .writeScopeDetected))
    }

    @Test("Jeton a granularite fine : pas d'en-tete de portees, ecriture INDETECTABLE (limite documentee)")
    func fineGrained() async throws {
        let (account, _) = account([ok()])
        let result = await account.verifyAndSave(token: data(fineGrainedToken))
        #expect(result.outcome == .valid(.undetectable))
        #expect(!GitHubTokenPermissions.undetectable.showsWriteWarning)
    }

    // MARK: Enregistrement

    @Test("Remplacement refuse tant que le test n'a pas reussi ; l'ancien jeton reste intact")
    func replacementOnlyAfterSuccess() async throws {
        let store = SpyGitHubStore()
        let (account, _) = account([ok(), .body(status: 401, text: "{}"), .body(status: 500, text: "x"), .failure(URLError(.timedOut)), ok()], store: store)
        #expect(await account.verifyAndSave(token: data(classicToken)).summary?.last4 == "CDEF")
        for expected in [GitHubTestOutcome.rejected, .unavailable, .timedOut] {
            let result = await account.verifyAndSave(token: data(otherToken))
            #expect(result.outcome == expected && result.summary == nil)
            #expect(try await account.summary()?.last4 == "CDEF", "l'ancien jeton n'est jamais ecrase par un jeton refuse ou non verifiable")
        }
        #expect(await store.saveCount == 1)
        let replaced = await account.verifyAndSave(token: data(otherToken))
        #expect(replaced.summary?.last4 == String(otherToken.suffix(4)))
        #expect(try await account.summary()?.last4 == String(otherToken.suffix(4)))
        #expect(await store.saveCount == 2)
    }

    @Test("Jeton mal forme (vide, espace interne, non ASCII) : refuse sans requete ; espaces de bordure ignores")
    func malformed() async throws {
        let (account, transport) = account([ok()])
        for bad in ["", "   ", "ghp_a b", "ghp_é1234", "ghp_\u{0}abcd"] {
            let result = await account.verifyAndSave(token: data(bad))
            #expect(result.outcome == .malformedToken && result.summary == nil, "\(bad.debugDescription)")
        }
        #expect(transport.requests.isEmpty)
        let padded = await account.verifyAndSave(token: data("  \(classicToken)\r\n"))
        #expect(padded.outcome.acceptsToken)
        #expect(transport.requests.first?.value(forHTTPHeaderField: "Authorization") == "Bearer \(classicToken)")
    }

    @Test("Echec d'ecriture au Trousseau : storageFailed, aucun etat « valide »")
    func storageFailure() async throws {
        struct FailingStore: GitHubCredentialStore {
            func save(_ credential: GitHubCredential) async throws(GitHubAccountError) { throw .keychain(status: -25308) }
            func load() async throws(GitHubAccountError) -> GitHubCredential? { nil }
            func delete() async throws(GitHubAccountError) {}
            func exists() async throws(GitHubAccountError) -> Bool { false }
        }
        let (account, _) = account([ok()], store: FailingStore())
        let result = await account.verifyAndSave(token: data(classicToken))
        #expect(result.outcome == .storageFailed && result.summary == nil)
        #expect(await account.status == .notConfigured)
    }

    // MARK: Secrets

    @Test("Le jeton est efface (zeroize) apres usage : copie recue par le magasin, copie de clonage")
    func zeroizedAfterUse() async throws {
        let store = SpyGitHubStore()
        let (account, _) = account([ok()], store: store)
        _ = await account.verifyAndSave(token: data(classicToken))
        let received = try #require(await store.saved.first)
        #expect(received.isZeroized, "le jeton remis au magasin doit etre efface apres l'enregistrement")
        // Copie independante pour le clonage : l'effacer ne touche pas au stockage.
        let copy = try #require(try await account.credentialForClone())
        #expect(!copy.isZeroized)
        copy.zeroize()
        #expect(try await account.summary()?.last4 == "CDEF")
    }

    @Test("Le jeton n'apparait dans aucune sortie : statuts, resultats, erreurs, journal (corpus d'echecs qui le repetent)")
    func neverInOutputs() async throws {
        let sink = CapturingLogSink()
        let echo = #"{"message":"Bad credentials ghp_FAKEFAKEFAKE0123456789abcdefABCDEF","authorization":"Bearer ghp_FAKEFAKEFAKE0123456789abcdefABCDEF"}"#
        let (account, transport) = account([
            .body(status: 401, text: echo), .body(status: 500, text: echo), .body(status: 403, headers: ["x-ratelimit-remaining": "0"], text: echo),
            .failure(URLError(.cannotFindHost)), ok(scopes: "repo")
        ], sink: sink)
        var outputs: [String] = []
        func capture(_ value: some Any) {
            outputs.append(String(describing: value)); outputs.append(String(reflecting: value))
            var dumped = ""; dump(value, to: &dumped); outputs.append(dumped)
        }
        for _ in 0..<5 {
            let result = await account.verifyAndSave(token: data(classicToken))
            capture(result); capture(result.outcome); capture(await account.status)
            capture(GitHubAccountError.keychain(status: -1)); capture(GitHubAccountError.invalidToken)
            outputs.append(GitHubAccountError.invalidToken.errorDescription ?? "")
        }
        capture(try #require(GitHubCredential(bytes: data(classicToken))))
        outputs.append(contentsOf: sink.messages)
        #expect(!sink.messages.isEmpty, "le journal doit avoir recu des messages pour que le controle ait un sens")
        for text in outputs {
            #expect(!text.contains(tokenFragment) && !text.contains("ghp_FAKE"), "fuite dans : \(text.prefix(120))")
        }
        // Le jeton n'est que dans l'en-tete Authorization.
        for request in transport.requests {
            let urlText = request.url?.absoluteString ?? ""
            #expect(!urlText.contains("ghp_"))
            #expect(request.httpBody == nil)
        }
    }

    @Test("Resume : jamais plus de 4 caracteres")
    func summaryIsLast4() async throws {
        let store = InMemoryGitHubCredentialStore()
        await store.save(try #require(GitHubCredential(bytes: data(fineGrainedToken))))
        let (account, _) = account([ok()], store: store)
        let summary = try #require(try await account.summary())
        #expect(summary.last4 == String(fineGrainedToken.suffix(4)) && summary.last4.count == 4)
        #expect(!"\(summary)".contains("github_pat"))
    }

    // MARK: Trousseau

    @Test("Service du Trousseau du jeton GitHub : distinct de celui des cles d'IA")
    func distinctService() {
        #expect(HubCoreServices.githubKeychainService == "com.bricecourault.luinaharness.github")
        #expect(HubCoreServices.githubKeychainService != "com.bricecourault.luinaharness.api-keys")
    }

    @Test("Keychain reel (trousseau de fichiers) pour le jeton GitHub : ajout, lecture, mise a jour, suppression")
    func keychainRoundTrip() async throws {
        let store = KeychainGitHubCredentialStore(service: "com.bricecourault.luinaharness.tests.github.\(UUID().uuidString)", dataProtection: false)
        defer { Task { try? await store.delete() } }
        #expect(try await store.load() == nil)
        try await store.save(try #require(GitHubCredential(bytes: data(classicToken))))
        let loaded = try #require(try await store.load())
        #expect(loaded.last4 == "CDEF")
        loaded.zeroize()
        try await store.save(try #require(GitHubCredential(bytes: data(otherToken))))
        #expect(try await store.load()?.last4 == String(otherToken.suffix(4)))
        try await store.delete()
        #expect(try await store.load() == nil)
        try await store.delete()
    }
}
