#if DEBUG
import Foundation
import HubCore
import HubShared

/// Helper de DEMONSTRATION (builds Debug uniquement, jamais compile en Release) : enveloppe `MockProjectHelper` pour que le mode demo se
/// pilote tout seul et sans reseau.
///
/// - **Pilote** : le mock n'avance que par `step()` ; ce type l'appelle a un rythme lisible apres chaque `startClone`
///   (`-HubDemoFast` : quasi instantane). Les scenarios « lents » (annulation) gardent un rythme suffisant pour pouvoir annuler.
/// - **Scenario par mot-cle** dans le NOM DU DEPOT de l'adresse clonee (ex. `https://github.com/demo/introuvable`) : voir `Scenario`.
/// - **Dossiers** : un dossier choisi dans le panneau systeme est « enregistre » a la volee ; son depot d'origine est `mon-compte/<nom du dossier>`
///   (donc relocaliser un projet vers un dossier du meme nom reussit ; un dossier dont le nom contient `autre` contient un autre depot,
///   `pasgit` n'est pas un depot Git, `refuse` est refuse comme dossier sensible).
actor DemoProjectHelper: ProjectHelper {
    /// Mots-cles du nom de depot -> issue du clonage (documentes dans ARCHITECTURE.md §8).
    enum Scenario: String, CaseIterable, Sendable {
        case introuvable, prive, jeton, reseau, disque, destination, annule, nettoyage, tardif, crash, autre, lent, outils, service
    }

    private let mock: MockProjectHelper
    private let stepDelay: Duration
    private var knownIdentities: [String: (identity: FolderIdentity, repository: RepositoryReference?)] = [:]
    private var missingPaths: Set<String> = []
    private var clonePaths: [CloneID: String] = [:]
    /// Depots deja « plantes » une fois par le mot-cle `crash` : « Recommencer » (service relance) reussit ensuite.
    private var crashedRepositories: Set<String> = []

    init(fast: Bool, git: GitAvailability = .available, protocolMajor: Int = HelperProtocolVersion.current.major) {
        guard let hash = ConsentTextHash(hex: String(repeating: "0", count: 64)) else { preconditionFailure("hachage constant invalide") }
        let policy = ConsentPolicy(currentTextVersion: ConsentRules.currentTextVersion, currentTextHash: hash)
        mock = MockProjectHelper(consentPolicy: policy, git: git, version: HelperProtocolVersion(major: protocolMajor, minor: 0))
        stepDelay = fast ? .milliseconds(40) : .milliseconds(900)
    }

    // MARK: Donnees d'exemple et etats forces

    func seed(path: String, inode: UInt64, repository: RepositoryReference?, missing: Bool = false) {
        knownIdentities[path] = (FolderIdentity(device: 1, inode: inode), repository)
        if missing { missingPaths.insert(path) }
    }

    func simulateServiceDown() async { await mock.simulateCrash() }

    /// Nombre de clonages acceptes par le helper (tests : « une seule demande »).
    func mockStartedCloneCount() async -> Int { await mock.startedCloneCount }

    /// « Relancer le service » : le service redevient joignable (les clonages en cours sont perdus, comme apres un vrai redemarrage).
    func restartService() async { await mock.restart() }

    // MARK: Scenarios

    static func scenario(for repository: RepositoryReference) -> Scenario? {
        let name = repository.name.lowercased()
        return Scenario.allCases.first { name.contains($0.rawValue) }
    }

    private func script(for scenario: Scenario?) -> MockProjectHelper.CloneScript {
        let percentages: [CloneProgress] = stride(from: 0, through: 100, by: 10).map { .downloading($0) }
        let full = [CloneProgress.connecting] + percentages + [.preparing]
        switch scenario {
        case .introuvable?, .prive?: return .init(steps: [.connecting], ending: .failure(.notFoundOrPrivate))
        case .jeton?: return .init(steps: [.connecting], ending: .failure(.tokenRejected))
        case .reseau?: return .init(steps: [.connecting, .downloading(20), .downloading(35)], ending: .failure(.network))
        case .disque?: return .init(steps: [.connecting, .downloading(60)], ending: .failure(.insufficientSpace))
        case .destination?: return .init(steps: [.connecting], ending: .failure(.destinationExists))
        case .autre?: return .init(steps: [.connecting, .downloading(10)], ending: .failure(.other))
        case .crash?: return .init(steps: [.connecting, .downloading(20), .downloading(40)], ending: .crash)
        case .annule?: return .init(steps: full, ending: .success, lateCancel: .honor, cleanedOnCancel: true)
        case .nettoyage?: return .init(steps: full, ending: .success, lateCancel: .honor, cleanedOnCancel: false)
        case .tardif?: return .init(steps: full, ending: .success, lateCancel: .tooLate)
        case .lent?: return .init(steps: full, ending: .success)
        case .outils?, .service?, nil: return .init(steps: full, ending: .success)
        }
    }

    /// Delai entre deux etapes : lent pour les scenarios d'annulation (il faut le temps d'annuler), meme en mode rapide.
    private func delay(for scenario: Scenario?) -> Duration {
        switch scenario {
        case .annule?, .nettoyage?, .tardif?, .lent?: max(stepDelay * 3, .milliseconds(450))
        default: stepDelay
        }
    }

    // MARK: ProjectHelper

    func handshake(app: HelperProtocolVersion) async throws(HelperError) -> HelperInfo { try await mock.handshake(app: app) }
    func gitAvailability() async throws(HelperError) -> GitAvailability { try await mock.gitAvailability() }

    func registerProject(_ registration: ProjectRegistration) async throws(HelperError) -> RegisteredProject {
        let path = registration.location.path
        if missingPaths.contains(path) { throw .folderUnavailable }
        let known: (identity: FolderIdentity, repository: RepositoryReference?)
        if let existing = knownIdentities[path] {
            known = existing
        } else {
            let name = (path as NSString).lastPathComponent.lowercased()
            if name.contains("refuse") { throw .folderUnavailable }
            let repository: RepositoryReference? = name.contains("pasgit") ? nil
                : (try? RepositoryReference(owner: name.contains("autre") ? "demo" : "mon-compte", name: Self.repositoryName(from: name)))
            known = (FolderIdentity(device: 1, inode: Self.stableInode(path)), repository)
            knownIdentities[path] = known
        }
        await mock.addFolder(path, .init(identity: known.identity, repository: known.repository))
        return try await mock.registerProject(registration)
    }

    func startClone(_ request: CloneRequest) async throws(HelperError) {
        var scenario = Self.scenario(for: request.repository)
        // `crash` : le service meurt a la PREMIERE tentative seulement (la reprise via « Recommencer » doit pouvoir aboutir).
        if scenario == .crash, !crashedRepositories.insert(request.repository.repoKey).inserted { scenario = nil }
        if scenario == .outils { throw .gitUnavailable }
        if scenario == .service { throw .connectionLost }
        await mock.setCloneScript(script(for: scenario))
        try await mock.startClone(request)
        clonePaths[request.id] = request.parent.path + "/" + request.folderName.rawValue
        let pause = delay(for: scenario)
        let mock = self.mock
        if scenario == .crash {
            // Le service se « relance » tout seul quelques secondes apres (« Reessayer la connexion », puis « Recommencer »).
            let recovery = max(stepDelay * 6, .milliseconds(240))
            Task.detached {
                try? await Task.sleep(for: recovery)
                await mock.restart()
            }
        }
        // Pilote : fait avancer le clonage tout seul jusqu'a son issue (jamais d'attente active : une pause entre deux etapes).
        Task.detached {
            while !Task.isCancelled {
                try? await Task.sleep(for: pause)
                if await mock.step() != .progressed { break }
            }
        }
    }

    func cancelClone(_ id: CloneID) async throws(HelperError) { try await mock.cancelClone(id) }

    func observeClone(_ id: CloneID) async throws(HelperError) -> AsyncStream<CloneEvent> {
        let inner = try await mock.observeClone(id)
        guard let path = clonePaths[id] else { return inner }
        return AsyncStream { continuation in
            let task = Task {
                for await event in inner {
                    // Le dossier clone devient « connu » (verification ulterieure : meme identite, meme depot).
                    if case .finished(.completed(let cloned)) = event { self.remember(path, cloned.project) }
                    continuation.yield(event)
                }
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    private func remember(_ path: String, _ project: RegisteredProject) {
        knownIdentities[path] = (project.folder, project.repository)
    }

    func configuration() async throws(HelperError) -> HelperConfiguration { try await mock.configuration() }
    func tightenConfiguration(_ proposed: HelperConfiguration) async throws(HelperError) { try await mock.tightenConfiguration(proposed) }
    func requestWeakeningConfirmation(for proposed: HelperConfiguration) async throws(HelperError) -> ConfirmationToken { try await mock.requestWeakeningConfirmation(for: proposed) }
    func weakenConfiguration(_ proposed: HelperConfiguration, confirmation: ConfirmationToken) async throws(HelperError) { try await mock.weakenConfiguration(proposed, confirmation: confirmation) }
    func startAgent(_ request: AgentLaunchRequest) async throws(HelperError) -> AgentLaunchReceipt { try await mock.startAgent(request) }

    // MARK: Utilitaires

    /// Nom de depot valide (caracteres autorises, ni `-` en tete ni `.git` final), derive du nom du dossier.
    static func repositoryName(from folderName: String) -> String {
        var name = String(folderName.map { $0.isASCII && ($0.isLetter || $0.isNumber || "-._".contains($0)) ? $0 : "-" }.prefix(100))
        while name.hasPrefix("-") || name.hasPrefix(".") { name.removeFirst() }
        if name.hasSuffix(".git") { name.removeLast(4) }
        return name.isEmpty ? "dossier" : name
    }

    /// Identite deterministe d'un chemin (djb2) : la meme valeur a chaque lancement.
    static func stableInode(_ path: String) -> UInt64 {
        path.utf8.reduce(UInt64(5381)) { ($0 &* 33) &+ UInt64($1) } & 0x00FF_FFFF_FFFF
    }
}
#endif
