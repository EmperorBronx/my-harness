#if DEBUG
import Foundation

/// Helper factice, scriptable, pour les tests et le mode demo. ABSENT de tout build Release (`#if DEBUG`).
/// Pilotage manuel et deterministe : `step()` / `runToEnd()` font avancer le clonage actif (aucun `sleep`).
public actor MockProjectHelper: ProjectHelper {
    public struct Folder: Sendable {
        public let identity: FolderIdentity
        public let repository: RepositoryReference?
        public init(identity: FolderIdentity, repository: RepositoryReference? = nil) {
            self.identity = identity
            self.repository = repository
        }
    }

    public enum Ending: Sendable {
        case success
        case failure(CloneFailureKind)
        /// Le helper meurt : les flux se terminent sans issue, les appels suivants echouent (`connectionLost`).
        case crash
    }

    public enum LateCancelPolicy: Sendable {
        /// L'annulation est prise en compte au prochain `step()` : issue `cancelled`.
        case honor
        /// L'annulation arrive trop tard : le clonage va au bout (issue `completed` ou `failed`). Jamais les deux.
        case tooLate
    }

    public struct CloneScript: Sendable {
        public var steps: [CloneProgress]
        public var ending: Ending
        public var lateCancel: LateCancelPolicy
        public var cleanedOnCancel: Bool
        /// Confirmation de nettoyage emise AVANT une issue d'echec (comme le helper reel, protocole 1.1) ; `nil` = helper qui n'en emet pas (1.0).
        public var failureCleanup: CloneCleanup?
        public init(steps: [CloneProgress] = [.connecting, .downloading(50), .preparing], ending: Ending = .success,
                    lateCancel: LateCancelPolicy = .honor, cleanedOnCancel: Bool = true, failureCleanup: CloneCleanup? = .confirmed) {
            self.steps = steps
            self.ending = ending
            self.lateCancel = lateCancel
            self.cleanedOnCancel = cleanedOnCancel
            self.failureCleanup = failureCleanup
        }
    }

    public enum StepResult: Sendable, Equatable { case progressed, finished, idle }

    /// Issue d'un clonage termine, gardee pour la rejouer a un observateur tardif.
    private struct EndedClone {
        let cleanup: CloneCleanup?
        let outcome: CloneOutcome
    }

    private struct ActiveClone {
        let request: CloneRequestSummary
        let parent: ProjectLocation
        let script: CloneScript
        var nextStep = 0
        var cancelRequested = false
        let continuation: AsyncStream<CloneEvent>.Continuation
        var stream: AsyncStream<CloneEvent>?
    }

    private let consentPolicy: ConsentPolicy
    private let helperVersion: HelperProtocolVersion
    private var folders: [String: Folder]
    private var gitState: GitAvailability
    private var script: CloneScript
    private var crashed = false
    private var active: ActiveClone?
    private var finishedClones: [CloneID: EndedClone] = [:]
    private var knownClones: Set<CloneID> = []
    private var projects: [ProjectID: RegisteredProject] = [:]
    private var currentConfiguration = HelperConfiguration.default
    private var issuedTokens: [ConfirmationToken: HelperConfiguration] = [:]
    private var launchedAgents = 0
    private var nextInode: UInt64 = 10_000

    // Compteurs observables par les tests.
    public private(set) var startedCloneCount = 0
    public private(set) var terminalEventCount = 0
    public private(set) var cancelRequestCount = 0

    public init(consentPolicy: ConsentPolicy, folders: [String: Folder] = [:], git: GitAvailability = .available,
                script: CloneScript = CloneScript(), version: HelperProtocolVersion = .current) {
        self.consentPolicy = consentPolicy
        self.folders = folders
        self.gitState = git
        self.script = script
        self.helperVersion = version
    }

    // MARK: Scripts

    public func setCloneScript(_ script: CloneScript) { self.script = script }
    public func setGitAvailability(_ git: GitAvailability) { gitState = git }
    public func addFolder(_ path: String, _ folder: Folder) { folders[path] = folder }
    public func restart() { crashed = false }
    public func simulateCrash() { crash() }
    public var isCrashed: Bool { crashed }

    /// Avance d'un cran le clonage actif.
    @discardableResult
    public func step() -> StepResult {
        guard var current = active else { return .idle }
        let honorCancel = current.cancelRequested && current.script.lateCancel == .honor
        if !honorCancel, current.nextStep < current.script.steps.count {
            current.continuation.yield(.progress(current.script.steps[current.nextStep]))
            current.nextStep += 1
            active = current
            return .progressed
        }
        if honorCancel {
            finish(current, .failed(.cancelled(cleaned: current.script.cleanedOnCancel)))
            return .finished
        }
        switch current.script.ending {
        case .success:
            guard let folderName = FolderName(current.request.folderName.rawValue) else {
                finish(current, .failed(.other)); return .finished
            }
            let identity = FolderIdentity(device: 1, inode: nextInode)
            nextInode += 1
            let project = RegisteredProject(id: ProjectID(), folder: identity, repository: current.request.repository)
            projects[project.id] = project
            finish(current, .completed(ClonedRepository(project: project, folderName: folderName)))
        case .failure(let kind):
            finish(current, .failed(kind), cleanup: current.script.failureCleanup)
        case .crash:
            crash()
        }
        return .finished
    }

    public func runToEnd() {
        while step() != .idle && active != nil {}
    }

    // MARK: ProjectHelper

    public func handshake(app: HelperProtocolVersion) async throws(HelperError) -> HelperInfo {
        try ensureAlive()
        guard helperVersion.isCompatible(with: app) else {
            throw .incompatibleProtocol(helper: helperVersion.major, app: app.major)
        }
        return HelperInfo(protocolVersion: helperVersion, helperBuild: 1)
    }

    public func gitAvailability() async throws(HelperError) -> GitAvailability {
        try ensureAlive()
        return gitState
    }

    public func registerProject(_ registration: ProjectRegistration) async throws(HelperError) -> RegisteredProject {
        try ensureAlive()
        guard let folder = folders[registration.location.path] else { throw .folderUnavailable }
        if let existing = projects.values.first(where: { $0.folder == folder.identity }) { return existing }
        let project = RegisteredProject(id: ProjectID(), folder: folder.identity, repository: folder.repository)
        projects[project.id] = project
        return project
    }

    public func startClone(_ request: CloneRequest) async throws(HelperError) {
        try ensureAlive()
        guard gitState == .available else { throw .gitUnavailable }
        guard active == nil else { throw .busy }
        let (stream, continuation) = AsyncStream<CloneEvent>.makeStream(bufferingPolicy: .unbounded)
        active = ActiveClone(request: request.summary, parent: request.parent, script: script,
                             continuation: continuation, stream: stream)
        knownClones.insert(request.id)
        startedCloneCount += 1
        // Le jeton n'est ni conserve ni recopie par le mock.
    }

    public func cancelClone(_ id: CloneID) async throws(HelperError) {
        try ensureAlive()
        guard knownClones.contains(id) else { throw .unknownClone }
        if finishedClones[id] != nil { return }
        guard var current = active, current.request.id == id else { return }
        cancelRequestCount += 1
        current.cancelRequested = true
        active = current
    }

    /// Clonage actif : un seul consommateur. Clonage termine : chaque observateur recoit la confirmation de nettoyage eventuelle puis
    /// l'issue, sans la progression (rejeu, comme `HelperService`). Arret brutal : pas d'issue, flux vide (« helper mort »).
    public func observeClone(_ id: CloneID) async throws(HelperError) -> AsyncStream<CloneEvent> {
        try ensureAlive()
        guard knownClones.contains(id) else { throw .unknownClone }
        guard var current = active, current.request.id == id else { return replay(of: id) }
        guard let stream = current.stream else { return AsyncStream { $0.finish() } }     // deja observe
        current.stream = nil
        active = current
        return stream
    }

    public func configuration() async throws(HelperError) -> HelperConfiguration {
        try ensureAlive()
        return currentConfiguration
    }

    public func tightenConfiguration(_ proposed: HelperConfiguration) async throws(HelperError) {
        try ensureAlive()
        guard proposed.isWithinBounds else { throw .invalidRequest }
        guard !proposed.isWeakening(from: currentConfiguration) else { throw .confirmationRequired }
        currentConfiguration = proposed
    }

    public func requestWeakeningConfirmation(for proposed: HelperConfiguration) async throws(HelperError) -> ConfirmationToken {
        try ensureAlive()
        guard proposed.isWithinBounds, proposed.isWeakening(from: currentConfiguration) else { throw .invalidRequest }
        var bytes = [UInt8](repeating: 0, count: 32)
        for i in bytes.indices { bytes[i] = UInt8.random(in: .min ... .max) }
        guard let token = ConfirmationToken(rawValue: Data(bytes)) else { throw .invalidRequest }
        issuedTokens[token] = proposed
        return token
    }

    public func weakenConfiguration(_ proposed: HelperConfiguration, confirmation: ConfirmationToken) async throws(HelperError) {
        try ensureAlive()
        guard proposed.isWithinBounds else { throw .invalidRequest }
        guard let bound = issuedTokens[confirmation], bound == proposed,
              proposed.isWeakening(from: currentConfiguration) else { throw .confirmationInvalid }
        issuedTokens[confirmation] = nil      // usage unique
        currentConfiguration = proposed
    }

    public func startAgent(_ request: AgentLaunchRequest) async throws(HelperError) -> AgentLaunchReceipt {
        try ensureAlive()
        guard let project = projects[request.projectID] else { throw .unknownProject }
        if let rejection = consentPolicy.rejection(for: request.consent, project: project) {
            throw .consentInvalid(rejection)
        }
        guard launchedAgents < currentConfiguration.maxConcurrentRuns else { throw .limitReached }
        launchedAgents += 1
        return AgentLaunchReceipt(runID: AgentRunID(), state: .pending)
    }

    // MARK: Interne

    private func ensureAlive() throws(HelperError) {
        if crashed { throw .connectionLost }
    }

    private func finish(_ current: ActiveClone, _ outcome: CloneOutcome, cleanup: CloneCleanup? = nil) {
        guard finishedClones[current.request.id] == nil else { return }   // une seule issue
        finishedClones[current.request.id] = EndedClone(cleanup: cleanup, outcome: outcome)
        terminalEventCount += 1
        if let cleanup { current.continuation.yield(.cleanup(cleanup)) }
        current.continuation.yield(.finished(outcome))
        current.continuation.finish()
        active = nil
    }

    private func replay(of id: CloneID) -> AsyncStream<CloneEvent> {
        let (stream, continuation) = AsyncStream<CloneEvent>.makeStream(bufferingPolicy: .unbounded)
        if let ended = finishedClones[id] {
            if let cleanup = ended.cleanup { continuation.yield(.cleanup(cleanup)) }
            continuation.yield(.finished(ended.outcome))
        }
        continuation.finish()
        return stream
    }

    private func crash() {
        crashed = true
        if let current = active {
            current.continuation.finish()      // fin du flux SANS issue
        }
        active = nil
    }
}
#endif
