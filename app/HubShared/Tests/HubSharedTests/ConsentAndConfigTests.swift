import Testing
import Foundation
@testable import HubShared

@Suite("Consentement (F-01) et configuration (F-07)")
struct ConsentAndConfigTests {
    @Test("Preuve valide : lancement accepte, etat pending")
    func validConsent() async throws {
        let mock = makeMock()
        let project = try await registerProject(mock)
        let receipt = try await mock.startAgent(launchRequest(project, consent: proof(for: project)))
        #expect(receipt.state == .pending)
    }

    @Test("ConsentProof invalide refuse par le mock, avec la raison typee")
    func invalidConsent() async throws {
        let mock = makeMock()
        let project = try await registerProject(mock)
        let other = repo("other", "repo").key
        let cases: [(ConsentProof, ConsentRejection)] = [
            (proof(for: project, version: 0), .malformed),
            (proof(for: project, version: 2), .outdatedTextVersion),
            (proof(for: project, hash: otherHash), .textHashMismatch),
            (proof(for: project, folder: FolderIdentity(device: 1, inode: 1)), .folderMismatch),
            (proof(for: project, repoKey: other), .repositoryMismatch)
        ]
        for (p, reason) in cases {
            await #expect(throws: HelperError.consentInvalid(reason)) {
                _ = try await mock.startAgent(launchRequest(project, consent: p))
            }
        }
    }

    @Test("Projet inconnu refuse ; plafond de concurrence applique par le helper")
    func unknownAndLimit() async throws {
        let mock = makeMock()
        let project = try await registerProject(mock)
        let ghost = RegisteredProject(id: ProjectID(), folder: projectFolder, repository: repo())
        await #expect(throws: HelperError.unknownProject) {
            _ = try await mock.startAgent(launchRequest(ghost, consent: proof(for: ghost)))
        }
        // Plafond par defaut = 3 (E9) : trois lancements passent, le quatrieme est refuse par le helper.
        for _ in 0..<HelperConfiguration.default.maxConcurrentRuns {
            _ = try await mock.startAgent(launchRequest(project, consent: proof(for: project)))
        }
        await #expect(throws: HelperError.limitReached) {
            _ = try await mock.startAgent(launchRequest(project, consent: proof(for: project)))
        }
    }

    @Test("Dossier non choisi/inconnu : enregistrement refuse ; enregistrement idempotent")
    func registration() async throws {
        let mock = makeMock()
        await #expect(throws: HelperError.folderUnavailable) {
            _ = try await mock.registerProject(ProjectRegistration(location: location("/Users/test/Inconnu")))
        }
        let a = try await registerProject(mock)
        let b = try await registerProject(mock)
        #expect(a == b)
    }

    @Test("Types de consentement : decodage strict")
    func consentDecoding() throws {
        #expect(ConsentTextHash(hex: "zz") == nil)
        #expect(ConsentTextHash(hex: String(repeating: "AB", count: 32)) == nil)   // majuscules refusees
        let bad = Data(#""nothex""#.utf8)
        #expect(throws: (any Error).self) { try JSONDecoder().decode(ConsentTextHash.self, from: bad) }
    }

    @Test("Affaiblir sans jeton : refuse ; tighten refuse un affaiblissement")
    func weakeningNeedsToken() async throws {
        let mock = makeMock()
        var weaker = HelperConfiguration.default
        weaker.nativeSandbox = false
        await #expect(throws: HelperError.confirmationRequired) { try await mock.tightenConfiguration(weaker) }
        #expect(try await mock.configuration() == .default)

        // Jeton forge par l'app : refuse.
        let forged = try #require(ConfirmationToken(rawValue: Data(repeating: 7, count: 32)))
        await #expect(throws: HelperError.confirmationInvalid) { try await mock.weakenConfiguration(weaker, confirmation: forged) }
        #expect(try await mock.configuration() == .default)
    }

    @Test("Jeton emis par le helper : lie au changement, usage unique")
    func tokenFlow() async throws {
        let mock = makeMock()
        var weaker = HelperConfiguration.default
        weaker.webAccess = .enabled
        var other = HelperConfiguration.default
        other.maxRunDurationSeconds = 10_000

        let token = try await mock.requestWeakeningConfirmation(for: weaker)
        await #expect(throws: HelperError.confirmationInvalid) { try await mock.weakenConfiguration(other, confirmation: token) }
        try await mock.weakenConfiguration(weaker, confirmation: token)
        #expect(try await mock.configuration().webAccess == .enabled)
        // Reutilisation : refusee (le changement redevient un affaiblissement par rapport a la valeur actuelle).
        var weakest = weaker
        weakest.maxRunDurationSeconds = 10_000
        await #expect(throws: HelperError.confirmationInvalid) { try await mock.weakenConfiguration(weakest, confirmation: token) }
        // Renforcer reste possible sans jeton.
        try await mock.tightenConfiguration(.default)
        #expect(try await mock.configuration() == .default)
    }

    @Test("Demande de jeton pour un non-affaiblissement ou une valeur hors bornes : invalide")
    func tokenRequestValidation() async throws {
        let mock = makeMock()
        await #expect(throws: HelperError.invalidRequest) { _ = try await mock.requestWeakeningConfirmation(for: .default) }
        var oob = HelperConfiguration.default
        oob.maxConcurrentRuns = 99
        await #expect(throws: HelperError.invalidRequest) { _ = try await mock.requestWeakeningConfirmation(for: oob) }
        await #expect(throws: HelperError.invalidRequest) { try await mock.tightenConfiguration(oob) }
    }

    @Test("Chaque reglage affaiblissant est detecte comme tel (depuis les valeurs par defaut)", arguments: [
        { (c: inout HelperConfiguration) in c.nativeSandbox = false },
        { (c: inout HelperConfiguration) in c.webAccess = .enabled },
        { (c: inout HelperConfiguration) in c.maxRunDurationSeconds = 10_000 }
    ] as [@Sendable (inout HelperConfiguration) -> Void])
    func weakeningDetected(mutate: @Sendable (inout HelperConfiguration) -> Void) {
        var c = HelperConfiguration.default
        mutate(&c)
        #expect(c.isWeakening(from: .default))
        #expect(!HelperConfiguration.default.isWeakening(from: c))
    }

    @Test("Niveaux de configuration du depot (E12) : isole plus restrictif que non chargee ; aucun niveau « confiance au depot »")
    func repositoryTrustLevels() throws {
        #expect(RepositoryConfigTrust.allCases == [.isolated, .notLoaded])
        var isolated = HelperConfiguration.default
        isolated.repositoryConfigTrust = .isolated
        #expect(!isolated.isWeakening(from: .default), "passer a isole = renforcer")
        #expect(HelperConfiguration.default.isWeakening(from: isolated), "revenir a non chargee = affaiblir : jeton exige")
        // Un niveau « trusted » issu d'un message forge ne se decode pas.
        for forged in ["trusted", "untrusted", "repository"] {
            let json = Data(#"{"\#(forged)":{}}"#.utf8)
            #expect(throws: (any Error).self) { try JSONDecoder().decode(RepositoryConfigTrust.self, from: json) }
        }
    }

    @Test("Plafond de concurrence : defaut 3 (decision utilisateur, E9) ; bornes 1 a 3 ; hausse = affaiblissement")
    func concurrency() {
        #expect(HelperConfiguration.default.maxConcurrentRuns == 3)
        #expect(HelperConfiguration.concurrencyRange == 1...3)
        var strict = HelperConfiguration.default
        strict.maxConcurrentRuns = 1
        var two = strict
        two.maxConcurrentRuns = 2
        #expect(two.isWeakening(from: strict) && !strict.isWeakening(from: two))
        for bad in [0, 4, 99, -1] {
            var c = HelperConfiguration.default
            c.maxConcurrentRuns = bad
            #expect(!c.isWithinBounds)
        }
    }

    @Test("Valeurs par defaut conformes a l'architecture")
    func defaults() {
        let d = HelperConfiguration.default
        #expect(d.nativeSandbox && d.repositoryConfigTrust == .notLoaded && d.webAccess == .disabled)
        #expect(d.maxConcurrentRuns == 3 && d.maxRunDurationSeconds == 7_200)
        #expect(d.isWithinBounds)
    }

    @Test("Entrees validees : depot, dossier, emplacement, consigne, jeton")
    func validation() throws {
        for bad in ["", ".", "..", "-x", "a b", "user:pw@h", "a/b", String(repeating: "a", count: 101)] {
            #expect(throws: RepositoryReferenceError.self) { try RepositoryReference(owner: bad, name: "ok") }
        }
        #expect(throws: RepositoryReferenceError.invalidName) { try RepositoryReference(owner: "ok", name: "x/y") }
        #expect(repo("Octo", "Hello").key.rawValue == "octo/hello")
        let tampered = Data(#"{"owner":"..","name":"x"}"#.utf8)
        #expect(throws: (any Error).self) { try JSONDecoder().decode(RepositoryReference.self, from: tampered) }

        for bad in ["", ".", "..", "a/b", "a:b", "a\u{0}b", String(repeating: "x", count: 256)] { #expect(FolderName(bad) == nil) }
        for bad in ["relatif", "/a/../b", "/", ""] { #expect(ProjectLocation(path: bad) == nil) }
        #expect(AgentPrompt("") == nil)
        #expect(AgentPrompt(String(repeating: "a", count: AgentPrompt.maxBytes + 1)) == nil)
        #expect(GitHubCredential(bytes: Data()) == nil)
        #expect(GitHubCredential(bytes: Data("a b".utf8)) == nil)
        #expect(ConfirmationToken(rawValue: Data(count: 4)) == nil)
    }
}
