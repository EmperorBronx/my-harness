import Foundation
import Synchronization
import SwiftData
import Testing
import HubShared
@testable import HubCore

// Jetons et depots FICTIFS.
private let cloneToken = "ghp_FAKECLONE0123456789abcdefghijklmnop"

private let consentHash: ConsentTextHash = {
    guard let hash = ConsentTextHash(hex: String(repeating: "ab", count: 32)) else { preconditionFailure("hachage de test invalide") }
    return hash
}()

private func parent(_ path: String = "/Users/test/Developer") throws -> ProjectLocation {
    try #require(ProjectLocation(path: path))
}

private func repository(_ owner: String = "acme", _ name: String = "widgets") throws -> RepositoryReference {
    try RepositoryReference.parse("https://github.com/\(owner)/\(name)")
}

/// Helper qui enregistre ce qu'il recoit puis delegue au mock : permet d'observer le jeton AU MOMENT de `startClone`.
private final class RecordingHelper: ProjectHelper {
    struct Record: Sendable {
        var credentials: [GitHubCredential?] = []
        var bytesAtStart: [Data?] = []
        var cancelledIDs: [CloneID] = []
        var startedIDs: [CloneID] = []
    }

    let mock: MockProjectHelper
    private let record = Mutex(Record())
    /// Si fourni, remplace le depot annonce dans l'issue `completed` (helper compromis ou bogue).
    private let reportedRepository: RepositoryReference?
    /// Depot PRIVE simule : sans jeton le clonage echoue en `notFoundOrPrivate`, avec jeton il reussit.
    private let privateRepository: Bool
    /// Rangs (1, 2) des tentatives qui se terminent AVANT d'etre observees : l'entrelacement est provoque ici, sans horloge.
    private let lateObservedAttempts: Set<Int>

    init(mock: MockProjectHelper, reportedRepository: RepositoryReference? = nil, privateRepository: Bool = false,
         lateObservedAttempts: Set<Int> = []) {
        self.mock = mock
        self.reportedRepository = reportedRepository
        self.privateRepository = privateRepository
        self.lateObservedAttempts = lateObservedAttempts
    }

    var snapshot: Record { record.withLock { $0 } }

    func handshake(app: HelperProtocolVersion) async throws(HelperError) -> HelperInfo { try await mock.handshake(app: app) }
    func gitAvailability() async throws(HelperError) -> GitAvailability { try await mock.gitAvailability() }
    func registerProject(_ registration: ProjectRegistration) async throws(HelperError) -> RegisteredProject { try await mock.registerProject(registration) }
    func startClone(_ request: CloneRequest) async throws(HelperError) {
        let bytes = request.credential?.withBytes { Data($0) }
        record.withLock { $0.credentials.append(request.credential); $0.bytesAtStart.append(bytes); $0.startedIDs.append(request.id) }
        if privateRepository {
            await mock.setCloneScript(request.credential == nil
                ? .init(steps: [.connecting], ending: .failure(.notFoundOrPrivate)) : .init())
        }
        try await mock.startClone(request)
    }
    func cancelClone(_ id: CloneID) async throws(HelperError) {
        record.withLock { $0.cancelledIDs.append(id) }
        try await mock.cancelClone(id)
    }
    func observeClone(_ id: CloneID) async throws(HelperError) -> AsyncStream<CloneEvent> {
        if lateObservedAttempts.contains(snapshot.startedIDs.count) { await mock.runToEnd() }
        let stream = try await mock.observeClone(id)
        guard let reportedRepository else { return stream }
        return AsyncStream { continuation in
            let task = Task {
                for await event in stream {
                    if case .finished(.completed(let cloned)) = event {
                        let tampered = RegisteredProject(id: cloned.project.id, folder: cloned.project.folder, repository: reportedRepository)
                        continuation.yield(.finished(.completed(ClonedRepository(project: tampered, folderName: cloned.folderName))))
                    } else {
                        continuation.yield(event)
                    }
                }
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }
    func configuration() async throws(HelperError) -> HelperConfiguration { try await mock.configuration() }
    func tightenConfiguration(_ proposed: HelperConfiguration) async throws(HelperError) { try await mock.tightenConfiguration(proposed) }
    func requestWeakeningConfirmation(for proposed: HelperConfiguration) async throws(HelperError) -> ConfirmationToken { try await mock.requestWeakeningConfirmation(for: proposed) }
    func weakenConfiguration(_ proposed: HelperConfiguration, confirmation: ConfirmationToken) async throws(HelperError) { try await mock.weakenConfiguration(proposed, confirmation: confirmation) }
    func startAgent(_ request: AgentLaunchRequest) async throws(HelperError) -> AgentLaunchReceipt { try await mock.startAgent(request) }
}

/// Magasin qui compte les lectures du jeton (le jeton ne doit etre lu que pour `CloneAccess.storedToken`).
private actor CountingGitHubStore: GitHubCredentialStore {
    private let inner = InMemoryGitHubCredentialStore()
    private(set) var loadCount = 0
    func save(_ credential: GitHubCredential) async throws(GitHubAccountError) { await inner.save(credential) }
    func load() async throws(GitHubAccountError) -> GitHubCredential? { loadCount += 1; return await inner.load() }
    func delete() async throws(GitHubAccountError) { await inner.delete() }
    private(set) var existsCount = 0
    var existsFailure: GitHubAccountError?
    func setExistsFailure(_ failure: GitHubAccountError?) { existsFailure = failure }
    func exists() async throws(GitHubAccountError) -> Bool {
        existsCount += 1
        if let existsFailure { throw existsFailure }
        return await inner.exists()
    }
}

private struct Rig {
    let mock: MockProjectHelper
    let helper: RecordingHelper
    let projects: ProjectService
    let store: ProjectStore
    let container: ModelContainer
    let github: GitHubAccount
    let githubStore: CountingGitHubStore
    let service: CloneService

    static func make(script: MockProjectHelper.CloneScript = .init(), git: GitAvailability = .available, storeToken: Bool = false,
                     reportedRepository: RepositoryReference? = nil, container: ModelContainer? = nil,
                     privateRepository: Bool = false, mock existingMock: MockProjectHelper? = nil,
                     lateObservedAttempts: Set<Int> = []) async throws -> Rig {
        let container = try container ?? HubCoreServices.makeContainer(storeURL: nil, inMemory: true)
        let store = ProjectStore(modelContainer: container)
        let projects = ProjectService(store: store)
        let mock = existingMock ?? MockProjectHelper(consentPolicy: ConsentPolicy(currentTextVersion: 1, currentTextHash: consentHash), git: git, script: script)
        let helper = RecordingHelper(mock: mock, reportedRepository: reportedRepository, privateRepository: privateRepository,
                                     lateObservedAttempts: lateObservedAttempts)
        let githubStore = CountingGitHubStore()
        if storeToken { try await githubStore.save(try #require(GitHubCredential(bytes: Data(cloneToken.utf8)))) }
        let github = GitHubAccount(store: githubStore, transport: ScriptedTransport([.body(status: 200, text: "{}")]))
        let service = CloneService(helper: helper, projects: projects, github: github, homeDirectory: "/Users/test")
        return Rig(mock: mock, helper: helper, projects: projects, store: store, container: container, github: github,
                   githubStore: githubStore, service: service)
    }

    /// Demarre, consomme le flux en tache et fait avancer le mock jusqu'a la fin.
    func run(_ request: CloneStartRequest) async throws(CloneStartError) -> [CloneUpdate] {
        let stream = try await service.start(request)
        let collector = collectUpdates(stream)
        await mock.runToEnd()
        return await collector.value
    }

    /// Comme `run`, mais fait avancer le mock tant que l'issue n'est pas arrivee (une seconde tentative demarre apres la premiere issue).
    /// Le pilote peut finir cette tentative avant qu'elle soit observee : le mock rejoue alors son issue.
    func runUntilFinished(_ request: CloneStartRequest) async throws(CloneStartError) -> [CloneUpdate] {
        let stream = try await service.start(request)
        let done = Mutex(false)
        let collector = Task { () -> [CloneUpdate] in
            let all = await collectUpdates(stream).value
            done.withLock { $0 = true }
            return all
        }
        while !done.withLock({ $0 }) {
            await mock.runToEnd()
            try? await Task.sleep(for: .milliseconds(2))
        }
        return await collector.value
    }

    func rows() async throws -> [ProjectSummary] { try await projects.projects() }
}

private func request(_ repo: RepositoryReference, name: String? = nil, access: CloneAccess = .anonymous, folder: String? = nil) throws -> CloneStartRequest {
    CloneStartRequest(repository: repo, parent: try parent(), folderName: folder.flatMap { FolderName($0) }, projectName: name, access: access)
}

private func result(of updates: [CloneUpdate]) -> CloneResult? {
    updates.compactMap { if case .finished(let result) = $0 { result } else { nil } }.last
}

/// Collecte un flux de mises a jour en tache. Borne a 10 s : une regression qui laisserait un flux ouvert fait ECHOUER les attentes
/// (liste vide, donc pas d'issue) au lieu de bloquer la suite de tests.
private func collectUpdates(_ stream: AsyncStream<CloneUpdate>) -> Task<[CloneUpdate], Never> {
    Task {
        await withTaskGroup(of: [CloneUpdate]?.self) { group in
            group.addTask {
                var all: [CloneUpdate] = []
                for await update in stream { all.append(update) }
                return all
            }
            group.addTask {
                try? await Task.sleep(for: .seconds(10))
                return nil
            }
            let first = await group.next() ?? nil
            group.cancelAll()
            return first ?? []
        }
    }
}

/// Attend (sans `sleep` de synchronisation) qu'une condition asynchrone devienne vraie ; echec explicite au bout de 5 s.
private func eventually(_ condition: () async -> Bool) async -> Bool {
    let deadline = ContinuousClock.now + .seconds(5)
    while ContinuousClock.now < deadline {
        if await condition() { return true }
        try? await Task.sleep(for: .milliseconds(5))
    }
    return false
}

private let gitPhrases = ["fatal:", "remote:", "Authentication failed", "Repository not found", "could not read", "unable to access",
                          "Could not resolve", "terminal prompts", "No space left", "Permission denied"]

@Suite("CloneService : un clonage a la fois, annulation, issue unique, reprise", .timeLimit(.minutes(1)))
struct CloneServiceTests {
    // MARK: Succes et enregistrement

    @Test("Succes : projet enregistre a la fin (nom du depot, identite fournie par le helper, chemin, etat ready), progression observable")
    func success() async throws {
        let rig = try await Rig.make()
        let updates = try await rig.run(request(try repository()))
        guard case .completed(let project) = result(of: updates) else { Issue.record("attendu : completed, obtenu \(String(describing: result(of: updates)))"); return }
        #expect(project.name == "widgets" && project.repoKey == "acme/widgets" && project.originURL == "https://github.com/acme/widgets")
        #expect(project.cloneState == .ready && project.createdByHub)
        #expect(project.folderPath == "/Users/test/Developer/widgets" && project.folderLabel == "~/Developer/widgets")
        #expect(project.folderIdentity == FolderIdentity(device: 1, inode: 10_000), "l'identite vient du helper (RegisteredProject)")
        #expect(project.configTrust == .notLoaded)
        let progress = updates.compactMap { if case .progress(let value) = $0 { value } else { nil } }
        #expect(progress.contains(.connecting) && progress.contains(.downloading(50)))
        if case .completed = await rig.service.state {} else { Issue.record("l'etat final du service doit etre completed") }
        #expect(try await rig.projects.project(id: project.id) == project)
        // L'identite du dossier suffit pour l'accord par projet (F-01) : le lot 4b s'appuiera dessus.
        let observed = ConsentObservation(originURL: project.originURL, folderIdentity: project.folderIdentity, configTrust: .notLoaded, nativeSandbox: true)
        _ = try await rig.projects.grantConsent(projectID: project.id, observed: observed)
    }

    @Test("Nom : par defaut = depot ; nom saisi normalise ; nom invalide refuse AVANT tout clonage")
    func names() async throws {
        let rig = try await Rig.make()
        let updates = try await rig.run(request(try repository(), name: "  Mon projet \n"))
        guard case .completed(let project) = result(of: updates) else { Issue.record("attendu : completed"); return }
        #expect(project.name == "Mon projet")

        let other = try await Rig.make()
        for (bad, expected) in [(String(repeating: "a", count: 61), ProjectError.nameTooLong(length: 61)), ("a\nb", .nameContainsControlCharacters)] {
            await #expect(throws: CloneStartError.project(expected)) { _ = try await other.service.start(request(repository(), name: bad)) }
        }
        #expect(await other.mock.startedCloneCount == 0)
        #expect(try await other.rows().isEmpty)
        #expect(await other.service.state == .idle, "un refus remet le service au repos")
    }

    @Test("Doublons refuses avant de cloner, avec le projet existant dans l'erreur et un message exploitable")
    func duplicates() async throws {
        let rig = try await Rig.make()
        _ = try await rig.run(request(try repository()))
        let before = await rig.mock.startedCloneCount

        // meme depot (ecrit autrement), autre dossier
        let sameRepo = CloneStartRequest(repository: try RepositoryReference.parse("https://github.com/Acme/Widgets.git"), parent: try parent("/Users/test/Autre"))
        do throws(CloneStartError) {
            _ = try await rig.service.start(sameRepo)
            Issue.record("doublon de depot accepte")
        } catch {
            guard case .project(.duplicateRepository(_, let name)) = error else { Issue.record("mauvaise erreur : \(error)"); return }
            #expect(name == "widgets")
            #expect(error.errorDescription?.contains("widgets") == true, "le message nomme le projet existant")
        }
        // meme dossier, autre depot
        let sameFolder = try request(try repository("acme", "gadgets"), folder: "widgets")
        do throws(CloneStartError) {
            _ = try await rig.service.start(sameFolder)
            Issue.record("doublon de dossier accepte")
        } catch {
            guard case .project(.duplicateFolder(_, let name)) = error else { Issue.record("mauvaise erreur : \(error)"); return }
            #expect(name == "widgets" && error.errorDescription?.contains("widgets") == true)
        }
        #expect(await rig.mock.startedCloneCount == before, "aucun clonage inutile n'est lance")
        #expect(try await rig.rows().count == 1)
    }

    @Test("Le depot annonce par le helper doit etre celui demande : sinon echec et projet non « pret »")
    func repositoryMismatch() async throws {
        let rig = try await Rig.make(reportedRepository: try repository("evil", "widgets"))
        let updates = try await rig.run(request(try repository()))
        #expect(result(of: updates) == .failed(.other, cleanup: .notConfirmed))
        let rows = try await rig.rows()
        #expect(rows.allSatisfy { $0.project.cloneState != .ready })
    }

    // MARK: Les 7 causes

    @Test("Les 7 causes de clonage sont rendues telles quelles ; le projet reserve est retire", arguments: CloneFailureKind.allRepresentatives)
    func causes(kind: CloneFailureKind) async throws {
        let rig = try await Rig.make(script: .init(ending: .failure(kind)))
        let updates = try await rig.run(request(try repository()))
        switch kind {
        case .cancelled(let cleaned): #expect(result(of: updates) == .cancelled(cleaned: cleaned))
        default: #expect(result(of: updates) == .failed(kind, cleanup: .confirmed))
        }
        #expect(try await rig.rows().isEmpty, "echec ou annulation nettoyee : aucun projet ne reste")
        #expect(await rig.mock.terminalEventCount == 1)
        #expect(updates.filter { if case .finished = $0 { true } else { false } }.count == 1, "une seule issue")
    }

    @Test("Annulation non nettoyee : la trace reste (failed), jamais un faux « nettoye »")
    func uncleanedCancel() async throws {
        let rig = try await Rig.make(script: .init(cleanedOnCancel: false))
        let stream = try await rig.service.start(request(try repository()))
        await rig.service.cancel()
        let collector = collectUpdates(stream)
        await rig.mock.runToEnd()
        #expect(result(of: await collector.value) == .cancelled(cleaned: false))
        let rows = try await rig.rows()
        #expect(rows.count == 1 && rows[0].project.cloneState == .failed)
    }

    @Test("Aucun texte brut git dans aucune erreur ni aucun resultat")
    func noRawGitText() async throws {
        var texts: [String] = []
        let helperErrors: [HelperError] = [.unavailable, .connectionLost, .unauthorizedClient, .incompatibleProtocol(helper: 2, app: 1), .gitUnavailable,
                                           .invalidRequest, .limitReached, .busy, .unknownProject, .unknownClone, .folderUnavailable,
                                           .consentInvalid(.malformed), .confirmationRequired, .confirmationInvalid]
        for error in helperErrors {
            let mapped = CloneStartError.from(error)
            texts += [String(describing: mapped), String(reflecting: mapped), mapped.errorDescription ?? ""]
        }
        let results: [CloneResult] = CloneFailureKind.allRepresentatives.map { .failed($0, cleanup: .notConfirmed) } + [.interrupted, .cancelled(cleaned: false), .completedUnregistered(.storageFailed)]
        for value in results { texts += [String(describing: value), String(reflecting: value)] }
        for status in [CloneCleanupStatus.signaled, .helperHasNoRecord, .helperUnavailable, .nothingToSignal] { texts.append(String(describing: status)) }
        for text in texts {
            for phrase in gitPhrases { #expect(!text.localizedCaseInsensitiveContains(phrase), "« \(phrase) » dans « \(text) »") }
        }
        // Table de correspondance des erreurs du helper (les 14 cas).
        #expect(CloneStartError.from(.busy) == .busy && CloneStartError.from(.gitUnavailable) == .commandLineToolsMissing)
        for error in [HelperError.connectionLost, .unavailable, .unauthorizedClient, .incompatibleProtocol(helper: 2, app: 1)] {
            #expect(CloneStartError.from(error) == .helperUnreachable)
        }
        for error in [HelperError.invalidRequest, .limitReached, .unknownProject, .unknownClone, .folderUnavailable, .consentInvalid(.folderMismatch), .confirmationRequired, .confirmationInvalid] {
            #expect(CloneStartError.from(error) == .failed(.other))
        }
    }

    // MARK: Un seul clonage a la fois

    @Test("Double appel : busy, une seule tache, une seule reservation, un seul clonage chez le helper")
    func busy() async throws {
        let rig = try await Rig.make()
        let first = try await rig.service.start(request(try repository()))
        await #expect(throws: CloneStartError.busy) { _ = try await rig.service.start(request(repository("acme", "gadgets"))) }
        await #expect(throws: CloneStartError.busy) { _ = try await rig.service.start(request(repository())) }
        #expect(await rig.service.startedTaskCount == 1)
        #expect(await rig.mock.startedCloneCount == 1)
        #expect(try await rig.rows().count == 1)
        // Fin du premier : un nouveau clonage est possible ensuite.
        let collector = collectUpdates(first)
        await rig.mock.runToEnd()
        #expect(result(of: await collector.value) != nil)
        let second = try await rig.run(request(try repository("acme", "gadgets")))
        #expect(result(of: second) != nil)
        #expect(await rig.service.startedTaskCount == 2)
    }

    @Test("Appels simultanes : un seul demarre (la decision est prise avant tout await)")
    func simultaneousStarts() async throws {
        let rig = try await Rig.make()
        let repos = try (0..<6).map { try repository("acme", "r\($0)") }
        let location = try parent()
        let outcomes = await withTaskGroup(of: Bool.self) { group in
            for repo in repos {
                group.addTask { (try? await rig.service.start(CloneStartRequest(repository: repo, parent: location))) != nil }
            }
            var successes = 0
            for await ok in group where ok { successes += 1 }
            return successes
        }
        #expect(outcomes == 1)
        #expect(await rig.service.startedTaskCount == 1)
        #expect(await rig.mock.startedCloneCount == 1)
        #expect(try await rig.rows().count == 1)
    }

    // MARK: Annulation

    @Test("Annulation : annulee (jamais terminee), projet retire, une seule issue")
    func cancel() async throws {
        let rig = try await Rig.make()
        let stream = try await rig.service.start(request(try repository()))
        let collector = collectUpdates(stream)
        await rig.service.cancel()
        await rig.service.cancel()   // idempotent
        await rig.mock.runToEnd()
        let updates = await collector.value
        #expect(result(of: updates) == .cancelled(cleaned: true))
        #expect(updates.contains(.cancelling))
        #expect(await rig.mock.cancelRequestCount == 1)
        #expect(await rig.mock.terminalEventCount == 1)
        #expect(try await rig.rows().isEmpty)
        #expect(await rig.service.state == .cancelled(cleaned: true))
    }

    @Test("Annulation tardive : terminee OU annulee, jamais les deux (terminee)")
    func lateCancelCompleted() async throws {
        let rig = try await Rig.make(script: .init(lateCancel: .tooLate))
        let stream = try await rig.service.start(request(try repository()))
        let collector = collectUpdates(stream)
        await rig.service.cancel()
        await rig.mock.runToEnd()
        let updates = await collector.value
        guard case .completed(let project) = result(of: updates) else { Issue.record("attendu : completed, obtenu \(String(describing: result(of: updates)))"); return }
        #expect(project.cloneState == .ready)
        #expect(updates.filter { if case .finished = $0 { true } else { false } }.count == 1)
        #expect(await rig.mock.terminalEventCount == 1)
        #expect(try await rig.rows().count == 1, "le clone termine reste enregistre")
    }

    @Test("Annulation tardive : echec reel du helper (reseau) -> echec, pas annule")
    func lateCancelFailed() async throws {
        let rig = try await Rig.make(script: .init(ending: .failure(.network), lateCancel: .tooLate))
        let stream = try await rig.service.start(request(try repository()))
        let collector = collectUpdates(stream)
        await rig.service.cancel()
        await rig.mock.runToEnd()
        #expect(result(of: await collector.value) == .failed(.network, cleanup: .confirmed))
        #expect(try await rig.rows().isEmpty)
    }

    @Test("Annulation du flux (iteration abandonnee ou tache annulee) => annulation du clonage")
    func streamCancellationCancelsClone() async throws {
        let rig = try await Rig.make()
        let stream = try await rig.service.start(request(try repository()))
        let consumer = Task { for await _ in stream {} }
        consumer.cancel()
        #expect(await eventually { await rig.mock.cancelRequestCount == 1 }, "la tache de clonage doit etre annulee quand le flux l'est")
        await rig.mock.runToEnd()
        #expect(await eventually { await rig.service.lastResult == .cancelled(cleaned: true) })
        #expect(try await rig.rows().isEmpty)
    }

    @Test("Fin normale du flux : aucune annulation parasite")
    func normalEndDoesNotCancel() async throws {
        let rig = try await Rig.make()
        _ = try await rig.run(request(try repository()))
        try await Task.sleep(for: .milliseconds(50))
        #expect(await rig.mock.cancelRequestCount == 0)
    }

    // MARK: Helper mort, reprise

    @Test("Helper mort pendant le clonage : interrompu, projet conserve (interrupted), jamais « echec reseau »")
    func helperDies() async throws {
        let rig = try await Rig.make(script: .init(ending: .crash))
        let updates = try await rig.run(request(try repository()))
        #expect(result(of: updates) == .interrupted)
        let rows = try await rig.rows()
        #expect(rows.count == 1 && rows[0].project.cloneState == .interrupted)
        #expect(await rig.service.state == .interrupted)
    }

    @Test("Relancement apres arret brutal de l'app : le clonage reste « cloning » en base -> interrompu, helper informe, aucun chemin supprime par HubCore")
    func recoveryAfterAppCrash() async throws {
        let parentFolder = FileManager.default.temporaryDirectory.appending(path: "hub-clone-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: parentFolder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: parentFolder) }
        let location = try #require(ProjectLocation(path: parentFolder.path))

        // Instance 1 : le clonage demarre, puis l'application « meurt » (le service n'a plus aucune part dans la suite).
        let first = try await Rig.make()
        // Le flux est GARDE vivant : l'abandonner annulerait le clonage, ce qui n'est pas ce que fait une application qui meurt.
        let heldStream = try await first.service.start(CloneStartRequest(repository: try repository(), parent: location))
        defer { withExtendedLifetime(heldStream) {} }
        let started = try #require(first.helper.snapshot.startedIDs.first)
        // Le dossier partiel que le helper aurait cree (nom contractuel) : HubCore ne doit jamais le supprimer.
        let partial = parentFolder.appending(path: ".hub-partial-\(started.rawValue.uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: partial, withIntermediateDirectories: true)
        try Data("x".utf8).write(to: partial.appending(path: "objet"))
        let before = try await first.rows()
        #expect(before.count == 1 && before[0].project.cloneState == .cloning)

        // Instance 2 : meme base, MEME helper vivant (il connait encore le clonage).
        let second = try await Rig.make(container: first.container, mock: first.mock)
        let recoveries = try await second.service.recoverInterruptedClones()
        #expect(recoveries.count == 1 && recoveries[0].cleanup == .signaled)
        #expect(first.helper.snapshot.startedIDs == [started])
        #expect(second.helper.snapshot.cancelledIDs == [started], "le helper est informe du clonage par son identifiant, jamais par un chemin")
        #expect(await first.mock.cancelRequestCount == 1)
        let rows = try await second.rows()
        #expect(rows.count == 1 && rows[0].project.cloneState == .interrupted, "visible dans la liste : « Clonage interrompu »")
        #expect(FileManager.default.fileExists(atPath: partial.appending(path: "objet").path), "HubCore ne supprime jamais un dossier")
        // Idempotent : rien a refaire.
        #expect(try await second.service.recoverInterruptedClones().isEmpty)
    }

    @Test("Reprise : helper redemarre (aucun enregistrement) ou injoignable (trace conservee, renvoi au prochain demarrage)")
    func recoveryHelperStates() async throws {
        let first = try await Rig.make()
        let heldStream = try await first.service.start(request(try repository()))
        defer { withExtendedLifetime(heldStream) {} }

        // Helper injoignable : le projet devient interrompu, le signal reste a faire.
        await first.mock.simulateCrash()
        let down = try await Rig.make(container: first.container, mock: first.mock)
        #expect(try await down.service.recoverInterruptedClones().map(\.cleanup) == [.helperUnavailable])
        #expect(try await down.rows().first?.project.cloneState == .interrupted)

        // Helper revenu mais sans memoire de ce clonage (nouvelle instance) : plus rien a signaler.
        let fresh = MockProjectHelper(consentPolicy: ConsentPolicy(currentTextVersion: 1, currentTextHash: consentHash))
        let next = try await Rig.make(container: first.container, mock: fresh)
        #expect(try await next.service.recoverInterruptedClones().map(\.cleanup) == [.helperHasNoRecord])
        #expect(try await next.service.recoverInterruptedClones().isEmpty)
        #expect(try await next.rows().first?.project.cloneState == .interrupted)
    }

    @Test("Reprise : un clonage en cours dans CE processus n'est jamais declare interrompu")
    func recoverySkipsActiveClone() async throws {
        let rig = try await Rig.make()
        let stream = try await rig.service.start(request(try repository()))
        #expect(try await rig.service.recoverInterruptedClones().isEmpty)
        #expect(try await rig.rows().first?.project.cloneState == .cloning)
        let collector = Task { for await _ in stream {} }
        await rig.mock.runToEnd()
        await collector.value
        #expect(try await rig.rows().first?.project.cloneState == .ready)
    }

    // MARK: Preconditions

    @Test("Outils en ligne de commande absents : precondition, rien n'est reserve ni lance")
    func gitMissing() async throws {
        let rig = try await Rig.make(git: .commandLineToolsMissing)
        await #expect(throws: CloneStartError.commandLineToolsMissing) { _ = try await rig.service.start(request(repository())) }
        #expect(try await rig.rows().isEmpty)
        #expect(rig.helper.snapshot.startedIDs.isEmpty)
        #expect(await rig.service.state == .idle)
    }

    @Test("Helper injoignable au demarrage : erreur typee, aucune reservation")
    func helperDown() async throws {
        let rig = try await Rig.make()
        await rig.mock.simulateCrash()
        await #expect(throws: CloneStartError.helperUnreachable) { _ = try await rig.service.start(request(repository())) }
        #expect(try await rig.rows().isEmpty)
        #expect(await rig.service.state == .idle)
    }

    // MARK: Jeton

    @Test("Depot PUBLIC avec jeton enregistre : clone SANS jeton, aucun jeton n'est envoye au helper")
    func publicRepositoryNeverSendsToken() async throws {
        let rig = try await Rig.make(storeToken: true)
        let updates = try await rig.runUntilFinished(request(try repository("acme", "public"), access: .storedToken))
        guard case .completed = result(of: updates) else { Issue.record("attendu : completed"); return }
        let record = rig.helper.snapshot
        #expect(record.startedIDs.count == 1, "une seule tentative")
        #expect(record.credentials.allSatisfy { $0 == nil }, "jamais de jeton pour un depot public")
        #expect(await rig.githubStore.loadCount == 0, "F-37 : le jeton n'est JAMAIS lu (kSecReturnData) pour un depot public ; seule l'existence est verifiee")
    }

    @Test("Depot PRIVE : premiere tentative sans jeton, echec notFoundOrPrivate, puis UNE seconde tentative avec le jeton (octets, efface au retour)")
    func privateRepositoryRetriesWithToken() async throws {
        let rig = try await Rig.make(storeToken: true, privateRepository: true)
        let updates = try await rig.runUntilFinished(request(try repository("acme", "private"), access: .storedToken))
        guard case .completed(let project) = result(of: updates) else { Issue.record("attendu : completed, obtenu \(String(describing: result(of: updates)))"); return }
        let record = rig.helper.snapshot
        #expect(record.startedIDs.count == 2)
        #expect(record.credentials.first.map { $0 == nil } == true, "la premiere tentative n'a pas de jeton")
        #expect(record.bytesAtStart.last == Data(cloneToken.utf8), "la seconde remet les octets du jeton au helper")
        #expect(record.startedIDs[0] != record.startedIDs[1])
        let sent = try #require(record.credentials.last ?? nil)
        #expect(sent.isZeroized, "le jeton est efface des que startClone a rendu la main")
        #expect(!String(describing: sent).contains("FAKECLONE") && !String(reflecting: sent).contains("FAKECLONE"))
        #expect(try await rig.rows().map(\.id) == [project.id], "un seul projet : la reservation est conservee")
        // Dossier partiel de la tentative en cours = celui de la 2e tentative (trace de reprise), puis efface a la fin.
        #expect(project.cloneState == .ready)
    }

    @Test("Depot prive SANS le droit d'acces du jeton (jeton present mais depot toujours introuvable) : une seule relance, echec notFoundOrPrivate")
    func retryHappensOnlyOnce() async throws {
        let rig = try await Rig.make(script: .init(steps: [.connecting], ending: .failure(.notFoundOrPrivate)), storeToken: true)
        let updates = try await rig.runUntilFinished(request(try repository("acme", "gone"), access: .storedToken))
        guard case .failed(.notFoundOrPrivate, _) = result(of: updates) else { Issue.record("attendu : failed(notFoundOrPrivate)"); return }
        #expect(rig.helper.snapshot.startedIDs.count == 2, "deux tentatives, pas plus")
        #expect(try await rig.rows().isEmpty, "projet libere apres l'echec")
    }

    @Test("Tentative terminee AVANT son observation, depot toujours introuvable : l'issue est conservee (jamais « interrompu »), une seule relance",
          arguments: [[2], [1, 2]] as [Set<Int>])
    func lateObservationKeepsFailure(lateAttempts: Set<Int>) async throws {
        let rig = try await Rig.make(script: .init(steps: [.connecting], ending: .failure(.notFoundOrPrivate)), storeToken: true,
                                     lateObservedAttempts: lateAttempts)
        let updates = try await rig.run(request(try repository("acme", "gone"), access: .storedToken))
        #expect(result(of: updates) == .failed(.notFoundOrPrivate, cleanup: .confirmed))
        #expect(rig.helper.snapshot.startedIDs.count == 2, "deux tentatives, pas plus")
        #expect(try await rig.rows().isEmpty, "projet libere apres l'echec")
    }

    @Test("Tentative terminee AVANT son observation, depot PRIVE : la seconde tentative aboutit", arguments: [[2], [1, 2]] as [Set<Int>])
    func lateObservationKeepsSuccess(lateAttempts: Set<Int>) async throws {
        let rig = try await Rig.make(storeToken: true, privateRepository: true, lateObservedAttempts: lateAttempts)
        let updates = try await rig.run(request(try repository("acme", "private"), access: .storedToken))
        guard case .completed(let project) = result(of: updates) else { Issue.record("attendu : completed, obtenu \(String(describing: result(of: updates)))"); return }
        #expect(project.cloneState == .ready)
        #expect(rig.helper.snapshot.startedIDs.count == 2)
        #expect(try await rig.rows().map(\.id) == [project.id])
    }

    @Test("Acces anonyme : jamais de lecture du jeton, meme apres notFoundOrPrivate (pas de seconde tentative)")
    func anonymousNeverReadsToken() async throws {
        let rig = try await Rig.make(script: .init(steps: [.connecting], ending: .failure(.notFoundOrPrivate)), storeToken: true)
        let updates = try await rig.runUntilFinished(request(try repository("acme", "private"), access: .anonymous))
        guard case .failed(.notFoundOrPrivate, _) = result(of: updates) else { Issue.record("attendu : failed(notFoundOrPrivate)"); return }
        #expect(await rig.githubStore.loadCount == 0)
        #expect(rig.helper.snapshot.startedIDs.count == 1)
    }

    @Test("Un autre echec (reseau) apres tentative sans jeton : pas de seconde tentative")
    func otherFailureDoesNotRetry() async throws {
        let rig = try await Rig.make(script: .init(steps: [.connecting], ending: .failure(.network)), storeToken: true)
        let updates = try await rig.runUntilFinished(request(try repository(), access: .storedToken))
        guard case .failed(.network, _) = result(of: updates) else { Issue.record("attendu : failed(network)"); return }
        #expect(rig.helper.snapshot.startedIDs.count == 1)
        #expect(rig.helper.snapshot.credentials.allSatisfy { $0 == nil })
    }

    @Test("Le helper refuse (busy chez le helper) : aucun jeton n'a ete envoye et la reservation est liberee")
    func busyHelperSendsNoToken() async throws {
        let rig = try await Rig.make(storeToken: true)
        // Un autre processus occupe deja le helper : `startClone` leve busy alors que ce service est au repos.
        let occupant = CloneRequest(repository: try repository("other", "busy"), parent: try parent(), folderName: try #require(FolderName("busy")))
        try await rig.mock.startClone(occupant)
        await #expect(throws: CloneStartError.busy) { _ = try await rig.service.start(request(repository(), access: .storedToken)) }
        #expect(rig.helper.snapshot.credentials.allSatisfy { $0 == nil })
        #expect(try await rig.rows().isEmpty)
        #expect(await rig.service.state == .idle)
    }

    @Test("F-37 : Trousseau illisible au controle prealable : tokenUnreadable, rien n'est lance ; la valeur n'est pas lue")
    func tokenUnreadableAtPrecheck() async throws {
        let rig = try await Rig.make(storeToken: true)
        await rig.githubStore.setExistsFailure(.keychain(status: -25308))
        await #expect(throws: CloneStartError.tokenUnreadable) { _ = try await rig.service.start(request(repository(), access: .storedToken)) }
        #expect(rig.helper.snapshot.startedIDs.isEmpty)
        #expect(await rig.githubStore.loadCount == 0)
    }

    @Test("F-37 : le controle prealable interroge les ATTRIBUTS (une fois) ; la valeur n'est lue que pour la seconde tentative d'un depot prive")
    func valueReadOnlyForRetry() async throws {
        let rig = try await Rig.make(storeToken: true, privateRepository: true)
        _ = try await rig.runUntilFinished(request(try repository("acme", "private"), access: .storedToken))
        #expect(await rig.githubStore.existsCount == 1)
        #expect(await rig.githubStore.loadCount == 1, "une seule lecture de la valeur : celle du nouvel essai")
    }

    @Test("storedToken sans jeton enregistre : tokenRequired, rien n'est lance (comportement inchange)")
    func tokenRequired() async throws {
        let rig = try await Rig.make(storeToken: false)
        await #expect(throws: CloneStartError.tokenRequired) { _ = try await rig.service.start(request(repository(), access: .storedToken)) }
        #expect(rig.helper.snapshot.startedIDs.isEmpty)
        #expect(try await rig.rows().isEmpty)
        #expect(await rig.service.state == .idle)
    }

    @Test("Jeton supprime entre la premiere tentative et la relance : l'echec notFoundOrPrivate est conserve, aucune seconde tentative")
    func tokenVanishesBeforeRetry() async throws {
        let rig = try await Rig.make(script: .init(steps: [.connecting], ending: .failure(.notFoundOrPrivate)), storeToken: true)
        let stream = try await rig.service.start(request(repository(), access: .storedToken))
        try await rig.githubStore.delete()
        let collector = collectUpdates(stream)
        await rig.mock.runToEnd()
        guard case .failed(.notFoundOrPrivate, _) = result(of: await collector.value) else { Issue.record("attendu : failed(notFoundOrPrivate)"); return }
        #expect(rig.helper.snapshot.startedIDs.count == 1)
    }

    @Test("Le resume de la demande n'a pas de jeton (journalisable)")
    func requestSummaryHasNoToken() async throws {
        let rig = try await Rig.make(storeToken: true, privateRepository: true)
        _ = try await rig.runUntilFinished(request(try repository(), access: .storedToken))
        let id = try #require(rig.helper.snapshot.startedIDs.last)
        let summary = CloneRequest(id: id, repository: try repository(), parent: try parent(), folderName: try #require(FolderName("widgets")),
                                   credential: try #require(rig.helper.snapshot.credentials.last ?? nil)).summary
        #expect(summary.hasCredential)
        #expect(!String(describing: summary).contains("FAKECLONE"))
    }

    // MARK: Aides pures

    @Test("Dossier partiel : nom contractuel, identifiant retrouve ; libelle abrege")
    func helpers() throws {
        let id = CloneID()
        let name = CloneService.partialFolderName(for: id)
        #expect(name == ".hub-partial-" + id.rawValue.uuidString)
        #expect(CloneService.cloneID(fromPartialPath: "/a/b/" + name) == id)
        for bad in ["/a/b/.hub-partial-xyz", "/a/b/widgets", "", "/a/.hub-partial-"] { #expect(CloneService.cloneID(fromPartialPath: bad) == nil) }
        #expect(CloneService.label(for: "/Users/test/Developer/x", home: "/Users/test") == "~/Developer/x")
        #expect(CloneService.label(for: "/Volumes/Ext/x", home: "/Users/test") == "/Volumes/Ext/x")
        #expect(CloneService.label(for: "/Users/testing/x", home: "/Users/test") == "/Users/testing/x", "prefixe de chaine, pas de dossier")
    }
}

/// Helper dont `startClone` est refuse APRES la reservation (les controles prealables - outils, joignabilite - passent).
private struct RefusingStartHelper: ProjectHelper {
    let inner: MockProjectHelper
    let error: HelperError
    func handshake(app: HelperProtocolVersion) async throws(HelperError) -> HelperInfo { try await inner.handshake(app: app) }
    func gitAvailability() async throws(HelperError) -> GitAvailability { try await inner.gitAvailability() }
    func registerProject(_ registration: ProjectRegistration) async throws(HelperError) -> RegisteredProject { try await inner.registerProject(registration) }
    func startClone(_ request: CloneRequest) async throws(HelperError) { throw error }
    func cancelClone(_ id: CloneID) async throws(HelperError) { try await inner.cancelClone(id) }
    func observeClone(_ id: CloneID) async throws(HelperError) -> AsyncStream<CloneEvent> { try await inner.observeClone(id) }
    func configuration() async throws(HelperError) -> HelperConfiguration { try await inner.configuration() }
    func tightenConfiguration(_ proposed: HelperConfiguration) async throws(HelperError) { try await inner.tightenConfiguration(proposed) }
    func requestWeakeningConfirmation(for proposed: HelperConfiguration) async throws(HelperError) -> ConfirmationToken { try await inner.requestWeakeningConfirmation(for: proposed) }
    func weakenConfiguration(_ proposed: HelperConfiguration, confirmation: ConfirmationToken) async throws(HelperError) { try await inner.weakenConfiguration(proposed, confirmation: confirmation) }
    func startAgent(_ request: AgentLaunchRequest) async throws(HelperError) -> AgentLaunchReceipt { try await inner.startAgent(request) }
}

@Suite("CloneService : « Recommencer » reprend la ligne interrompue ; confirmation de nettoyage", .timeLimit(.minutes(1)))
struct CloneRestartAndCleanupTests {
    /// Cree un projet « interrompu » comme apres un arret brutal.
    private func interruptedRig(script: MockProjectHelper.CloneScript = .init()) async throws -> (Rig, ProjectSnapshot) {
        let rig = try await Rig.make(script: script)
        let first = try await rig.service.start(request(try repository()))
        await rig.mock.simulateCrash()
        _ = await collectUpdates(first).value
        let rows = try await rig.rows()
        let row = try #require(rows.first?.project)
        #expect(row.cloneState == .interrupted)
        await rig.mock.restart()
        return (rig, row)
    }

    @Test("Relance acceptee : la MEME ligne repasse a cloning puis ready ; elle n'est jamais supprimee ni recreee")
    func restartReusesTheRow() async throws {
        let (rig, row) = try await interruptedRig()
        let updates = try await rig.run(CloneStartRequest(repository: try repository(), parent: try parent(), restarting: row.id))
        guard case .completed(let snapshot)? = result(of: updates) else { Issue.record("issue : \(String(describing: result(of: updates)))"); return }
        #expect(snapshot.id == row.id, "meme identifiant : la ligne n'a pas ete recreee")
        let rows = try await rig.rows()
        #expect(rows.count == 1 && rows[0].project.cloneState == .ready)
    }

    @Test("Relance qui ne demarre pas (helper injoignable, outils absents) : la ligne interrompue est CONSERVEE, intacte")
    func failedStartKeepsInterruptedRow() async throws {
        let (rig, row) = try await interruptedRig()
        await rig.mock.simulateCrash()
        await #expect(throws: CloneStartError.helperUnreachable) {
            _ = try await rig.service.start(CloneStartRequest(repository: try repository(), parent: try parent(), restarting: row.id))
        }
        var rows = try await rig.rows()
        #expect(rows.count == 1 && rows[0].project.id == row.id && rows[0].project.cloneState == .interrupted)
        // Helper revenu mais Outils absents : la precondition est verifiee AVANT la reprise de la ligne.
        await rig.mock.restart()
        await rig.mock.setGitAvailability(.commandLineToolsMissing)
        await #expect(throws: CloneStartError.commandLineToolsMissing) {
            _ = try await rig.service.start(CloneStartRequest(repository: try repository(), parent: try parent(), restarting: row.id))
        }
        rows = try await rig.rows()
        #expect(rows.count == 1 && rows[0].project.cloneState == .interrupted)
    }

    @Test("Relance REFUSEE par le helper apres la reprise de la ligne (busy, connexion perdue) : la ligne redevient interrompue, jamais supprimee")
    func helperRefusalAfterResumeKeepsTheRow() async throws {
        let (rig, row) = try await interruptedRig()
        for error in [HelperError.busy, .connectionLost, .invalidRequest] {
            let refusing = CloneService(helper: RefusingStartHelper(inner: rig.mock, error: error), projects: rig.projects, github: rig.github, homeDirectory: "/Users/test")
            await #expect(throws: CloneStartError.self) {
                _ = try await refusing.start(CloneStartRequest(repository: try repository(), parent: try parent(), restarting: row.id))
            }
            let rows = try await rig.rows()
            #expect(rows.count == 1 && rows[0].project.id == row.id && rows[0].project.cloneState == .interrupted, "apres « \(error) » : \(rows.map(\.project.cloneState))")
        }
        // Contraste : un NOUVEAU clonage refuse au meme endroit ne laisse aucune ligne (la reservation neuve est retiree).
        let fresh = try await Rig.make()
        let refusing = CloneService(helper: RefusingStartHelper(inner: fresh.mock, error: .busy), projects: fresh.projects, github: fresh.github, homeDirectory: "/Users/test")
        await #expect(throws: CloneStartError.busy) { _ = try await refusing.start(request(try repository())) }
        #expect(try await fresh.rows().isEmpty)
    }

    @Test("Relance d'une ligne qui n'est pas en attente de reprise, d'un autre depot ou inexistante : refusee, rien ne change")
    func restartRefusals() async throws {
        let rig = try await Rig.make()
        let updates = try await rig.run(request(try repository()))
        guard case .completed(let ready)? = result(of: updates) else { Issue.record("clone initial"); return }
        await #expect(throws: CloneStartError.project(.projectNotFound)) {
            _ = try await rig.service.start(CloneStartRequest(repository: try repository(), parent: try parent(), restarting: ready.id))
        }
        await #expect(throws: CloneStartError.project(.projectNotFound)) {
            _ = try await rig.service.start(CloneStartRequest(repository: try repository(), parent: try parent(), restarting: UUID()))
        }
        let rows = try await rig.rows()
        #expect(rows.count == 1 && rows[0].project.cloneState == .ready)
    }

    @Test("Confirmation de nettoyage : transmise a l'issue d'un echec ; absente (helper 1.0) = non confirmee ; jamais confirmee par defaut")
    func cleanupFlagReachesTheResult() async throws {
        for (script, expected) in [(MockProjectHelper.CloneScript(steps: [.connecting], ending: .failure(.network), failureCleanup: .confirmed), CloneCleanup.confirmed),
                                   (.init(steps: [.connecting], ending: .failure(.network), failureCleanup: .notConfirmed), .notConfirmed),
                                   (.init(steps: [.connecting], ending: .failure(.network), failureCleanup: nil), .notConfirmed)] {
            let rig = try await Rig.make(script: script)
            let updates = try await rig.run(request(try repository()))
            #expect(result(of: updates) == .failed(.network, cleanup: expected))
        }
    }
}
