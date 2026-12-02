import Foundation
import Darwin
import Synchronization
import HubShared

/// Confirmation HUMAINE d'un affaiblissement de configuration, recueillie PAR LE HELPER hors de l'app (F-01, F-07).
public protocol ConfirmationPrompting: Sendable {
    /// `true` seulement si l'utilisateur a explicitement accepte ce changement.
    func confirm(change: HelperConfiguration, from current: HelperConfiguration) async -> Bool
}

/// Refuse tout (valeur par defaut sure).
public struct DenyingPrompter: ConfirmationPrompting {
    public init() {}
    public func confirm(change: HelperConfiguration, from current: HelperConfiguration) async -> Bool { false }
}

/// Transaction ouverte tant qu'un clonage tourne : un service avec une transaction ouverte n'est pas arrete comme « inactif »
/// (architecture §3.7).
public protocol ActivityTracking: Sendable {
    func begin()
    func end()
}

public struct NoActivityTracker: ActivityTracking {
    public init() {}
    public func begin() {}
    public func end() {}
}

/// Limites des confirmations d'affaiblissement (F-32). Valeurs d'usage ; les tests injectent une horloge.
public struct ConfirmationLimits: Sendable, Hashable {
    /// Duree de vie d'un jeton emis (usage unique, lie au changement exact).
    public var tokenLifetime: Duration = .seconds(60)
    /// Delai minimal entre la FIN d'un dialogue et le suivant.
    public var minimumInterval: Duration = .seconds(5)
    /// Refus (ou delais depasses) consecutifs avant verrouillage.
    public var maxConsecutiveRefusals = 3
    public var lockoutDuration: Duration = .seconds(15 * 60)
    /// Taille maximale de la table des jetons en attente (le plus ancien est ecarte).
    public var maxPendingTokens = 4
    public init() {}
}

public struct HelperServiceConfiguration: Sendable {
    public var supportDirectory: URL
    public var policy: PathPolicy
    public var git: GitPolicy
    public var tools: any ToolsChecking
    public var protocolVersion: HelperProtocolVersion
    public var build: Int
    public var consent: ConsentPolicy
    public var prompter: any ConfirmationPrompting
    public var inspector: any ProcessInspecting
    public var activity: any ActivityTracking
    public var inheritedEnvironment: [String: String]
    public var instance: ProcessIdentity
    public var confirmationLimits: ConfirmationLimits
    /// Mesure de la taille du dossier partiel (F-39) : executee HORS de l'acteur, interruptible. Injectable (les tests la ralentissent).
    public var partialSizer: @Sendable (_ path: String, _ limit: Int64, _ isCancelled: @Sendable () -> Bool) -> Int64
    /// Horloge monotone (injectable : les tests avancent le temps sans attendre).
    public var now: @Sendable () -> ContinuousClock.Instant

    public init(supportDirectory: URL, policy: PathPolicy, git: GitPolicy, tools: any ToolsChecking, consent: ConsentPolicy,
                protocolVersion: HelperProtocolVersion = .current, build: Int = 1,
                prompter: any ConfirmationPrompting = DenyingPrompter(), inspector: any ProcessInspecting = SystemProcessInspector(),
                activity: any ActivityTracking = NoActivityTracker(),
                inheritedEnvironment: [String: String] = ProcessInfo.processInfo.environment,
                instance: ProcessIdentity? = nil,
                confirmationLimits: ConfirmationLimits = ConfirmationLimits(), now: @escaping @Sendable () -> ContinuousClock.Instant = { .now },
                partialSizer: @escaping @Sendable (String, Int64, @Sendable () -> Bool) -> Int64 = PartialSize.measure) throws(SystemProcessInspector.IdentityUnavailable) {
        self.supportDirectory = supportDirectory
        self.policy = policy
        self.git = git
        self.tools = tools
        self.consent = consent
        self.protocolVersion = protocolVersion
        self.build = build
        self.prompter = prompter
        self.inspector = inspector
        self.activity = activity
        self.inheritedEnvironment = inheritedEnvironment
        if let instance { self.instance = instance } else { self.instance = try SystemProcessInspector.currentIdentity() }
        self.confirmationLimits = confirmationLimits
        self.now = now
        self.partialSizer = partialSizer
    }
}

/// Implementation du contrat `ProjectHelper` (HubShared) : tout ce que l'app peut demander, rien d'autre. Un seul clonage a la fois.
public actor HelperService: ProjectHelper {
    private struct ActiveClone {
        let id: CloneID
        var cancelRequested = false
        var processPID: Int32?
    }

    private struct History {
        var progress: CloneProgress?
        var cleanup: CloneCleanup?
        var outcome: CloneOutcome?
    }

    private let configuration: HelperServiceConfiguration
    private let journal: CloneJournal
    private let registry: ProjectRegistry
    private let runDirectory: URL
    private let homeDirectory: URL
    private let configFile: URL
    private let reaper: Reaper

    private var current: HelperConfiguration
    private struct PendingConfirmation {
        let change: HelperConfiguration
        let expires: ContinuousClock.Instant
    }
    private var tokens: [ConfirmationToken: PendingConfirmation] = [:]
    private var tokenOrder: [ConfirmationToken] = []
    private var promptInFlight = false
    private var lastPromptEnd: ContinuousClock.Instant?
    private var consecutiveRefusals = 0
    private var lockedUntil: ContinuousClock.Instant?
    private var active: ActiveClone?
    /// Machine a etats du contrat (`CloneStateMachine`, HubShared), une par clonage : progression monotone, UNE seule issue (terminee OU
    /// annulee, jamais les deux), tout evenement apres l'issue est ecarte.
    private var machines: [CloneID: CloneStateMachine] = [:]
    private var histories: [CloneID: History] = [:]
    private var historyOrder: [CloneID] = []
    private var observers: [CloneID: [UUID: AsyncStream<CloneEvent>.Continuation]] = [:]
    private var cloneTask: Task<Void, Never>?

    public init(configuration: HelperServiceConfiguration) throws {
        self.configuration = configuration
        let support = configuration.supportDirectory
        try CloneJournal.createPrivateDirectory(support)
        runDirectory = support.appending(path: "run", directoryHint: .isDirectory)
        homeDirectory = support.appending(path: "home", directoryHint: .isDirectory)
        try CloneJournal.createPrivateDirectory(runDirectory)
        try CloneJournal.createPrivateDirectory(homeDirectory)
        configFile = support.appending(path: "config.json")
        journal = try CloneJournal(directory: support)
        registry = ProjectRegistry(file: support.appending(path: "registry.json"))
        reaper = Reaper(journal: journal, policy: configuration.policy, inspector: configuration.inspector, grace: configuration.git.grace)
        // `config.json` est modifiable par tout processus du meme utilisateur (F-30) : il n'est relu que s'il est SAIN, dans les bornes et
        // JAMAIS plus faible que le defaut (un fichier plus faible est ignore EN ENTIER). Seul un resserrement persiste.
        if case .data(let data) = SafeFileSystem.readRegularFile(atPath: configFile.path),
           let stored = try? JSONDecoder().decode(HelperConfiguration.self, from: data),
           stored.isWithinBounds, !stored.isWeakening(from: .default) {
            current = stored
        } else {
            current = .default
        }
    }

    /// A appeler au demarrage de CHAQUE instance (F-13) : reprend le journal, tue les enfants orphelins (PID + date de demarrage +
    /// executable) et supprime les dossiers partiels. Ne touche jamais aux enfants d'une instance vivante.
    @discardableResult
    public func startUp() async -> ReaperReport {
        await journal.append(JournalRecord(kind: .instanceStarted, instance: configuration.instance))
        return await reaper.run(current: configuration.instance)
    }

    #if DEBUG
    /// Acces au journal pour les TESTS : absent des builds Release (F-44 ; `check-release-binary.sh` verifie que le symbole n'y figure pas).
    public var journalForTesting: CloneJournal { journal }
    #endif

    /// Version de protocole du helper (lue sans `await` par la couche de transport).
    public nonisolated var protocolVersion: HelperProtocolVersion { configuration.protocolVersion }

    // MARK: Poignee de main, Outils en ligne de commande

    public func handshake(app: HelperProtocolVersion) async throws(HelperError) -> HelperInfo {
        guard configuration.protocolVersion.isCompatible(with: app) else {
            throw .incompatibleProtocol(helper: configuration.protocolVersion.major, app: app.major)
        }
        return HelperInfo(protocolVersion: configuration.protocolVersion, helperBuild: configuration.build)
    }

    public func gitAvailability() async throws(HelperError) -> GitAvailability {
        await configuration.tools.availability()
    }

    // MARK: Registre

    public func registerProject(_ registration: ProjectRegistration) async throws(HelperError) -> RegisteredProject {
        let handle: DirectoryHandle
        do throws(PathRejection) { handle = try configuration.policy.open(registration.location) } catch {
            throw .folderUnavailable
        }
        // Lecture de `.git/config` COMME UN FICHIER : git n'est jamais execute dans un dossier non fiable (F-05).
        var repository: RepositoryReference?
        if (try? configuration.policy.requireGitDirectory(in: handle)) != nil {
            // Hors de l'acteur, avec delai ; un `.git/config` non regulier (FIFO...) REFUSE le dossier (F-31).
            switch await GitConfigReader.inspectOffActor(in: handle) {
            case .repository(let found): repository = found
            case .noRepository: repository = nil
            case .unsafe: throw .folderUnavailable
            }
        }
        return await registry.register(handle, repository: repository)
    }

    // MARK: Clonage

    public func startClone(_ request: CloneRequest) async throws(HelperError) {
        guard active == nil else { throw .busy }
        guard histories[request.id] == nil else { throw .invalidRequest }
        active = ActiveClone(id: request.id)        // reservation avant tout `await`
        var machine = CloneStateMachine()
        machine.apply(.begin)
        machine.apply(.started)
        machines[request.id] = machine
        histories[request.id] = History()
        historyOrder.append(request.id)
        trimHistory()

        guard await configuration.tools.availability() == .available else {
            release(request.id)
            throw .gitUnavailable
        }
        let parent: DirectoryHandle
        do throws(PathRejection) { parent = try configuration.policy.open(request.parent, requireWritable: true) } catch {
            release(request.id)
            throw .folderUnavailable
        }
        // Le jeton est copie dans le tube anonyme de l'askpass AVANT le retour (l'appelant l'efface des que `startClone` rend la main).
        var askpass: AskpassSession?
        if let credential = request.credential {
            do { askpass = try AskpassSession(runDirectory: runDirectory.path, scheme: configuration.git.transport.name == "https" ? "https" : "http", host: configuration.git.askpassHost, credential: credential) } catch {
                release(request.id)
                throw .invalidRequest
            }
        }
        let partial = SafeFileSystem.partialName(for: request.id)
        await journal.append(JournalRecord(kind: .cloneStarted, instance: configuration.instance, cloneID: request.id.rawValue,
                                           parentPath: parent.path, partialName: partial))
        configuration.activity.begin()
        let id = request.id
        cloneTask = Task { [self] in
            await self.runClone(request: request, parent: parent, partial: partial, askpass: askpass)
            _ = id
        }
    }

    public func cancelClone(_ id: CloneID) async throws(HelperError) {
        if active?.id == id {
            guard active?.cancelRequested == false else { return }
            active?.cancelRequested = true
            machines[id]?.apply(.cancelRequested)
            if let pid = active?.processPID {
                await GroupSignal.terminateGroup(leader: pid, grace: configuration.git.grace, inspector: configuration.inspector)
            }
            return
        }
        if histories[id] != nil { return }     // deja termine : annulation tardive sans effet (l'issue est unique)
        // Clonage d'une instance PRECEDENTE : nettoyage selon le journal et les controles du Reaper.
        let (found, _) = await reaper.run(cloneID: id.rawValue, current: configuration.instance)
        guard found else { throw .unknownClone }
    }

    public func observeClone(_ id: CloneID) async throws(HelperError) -> AsyncStream<CloneEvent> {
        guard let history = histories[id] else { throw .unknownClone }
        let (stream, continuation) = AsyncStream<CloneEvent>.makeStream(bufferingPolicy: .unbounded)
        if let outcome = history.outcome {
            // Rejeu : un clonage termine avant l'observation donne son issue (jamais un flux vide pris pour « helper mort »).
            if let cleanup = history.cleanup { continuation.yield(.cleanup(cleanup)) }
            continuation.yield(.finished(outcome))
            continuation.finish()
            return stream
        }
        if let progress = history.progress { continuation.yield(.progress(progress)) }
        let token = UUID()
        observers[id, default: [:]][token] = continuation
        continuation.onTermination = { [weak self] _ in
            Task { await self?.removeObserver(id: id, token: token) }
        }
        return stream
    }

    private func removeObserver(id: CloneID, token: UUID) {
        observers[id]?[token] = nil
    }

    private func release(_ id: CloneID) {
        active = nil
        machines[id] = nil
        histories[id] = nil
        historyOrder.removeAll { $0 == id }
    }

    private func trimHistory() {
        while historyOrder.count > 32, let first = historyOrder.first, first != active?.id {
            historyOrder.removeFirst()
            histories[first] = nil
            machines[first] = nil
        }
    }

    private func emit(_ event: CloneEvent, for id: CloneID) {
        // La machine du contrat decide : regression de progression, evenement apres l'issue et seconde issue sont ECARTES.
        guard var machine = machines[id] else { return }
        let transition: CloneTransition
        switch event {
        case .progress(let progress): transition = machine.apply(.progress(progress))
        case .cleanup(let cleanup): transition = machine.apply(.cleanup(cleanup))
        case .finished(let outcome): transition = machine.apply(.outcome(outcome))
        }
        machines[id] = machine
        switch (event, transition) {
        case (.cleanup, _): break
        case (_, .changed): break
        default: return
        }
        switch event {
        case .progress(let progress): histories[id]?.progress = progress
        case .cleanup(let cleanup): histories[id]?.cleanup = cleanup
        case .finished(let outcome): histories[id]?.outcome = outcome
        }
        for continuation in observers[id]?.values ?? [:].values { continuation.yield(event) }
        if case .finished = event {
            for continuation in observers[id]?.values ?? [:].values { continuation.finish() }
            observers[id] = nil
        }
    }

    private func setProcess(_ pid: Int32?) { active?.processPID = pid }
    private var cancelRequested: Bool { active?.cancelRequested ?? false }

    private func runClone(request: CloneRequest, parent: DirectoryHandle, partial: String, askpass: AskpassSession?) async {
        let id = request.id
        let hadToken = askpass != nil
        defer { askpass?.cleanup() }
        let finalName = request.folderName.rawValue

        func finish(_ outcome: CloneOutcome, cleanup: CloneCleanup? = nil, code: String) async {
            askpass?.cleanup()      // le script et le tube disparaissent AVANT l'issue annoncee (idempotent ; le `defer` reste le filet)
            if let cleanup { emit(.cleanup(cleanup), for: id) }
            emit(.finished(outcome), for: id)
            await journal.append(JournalRecord(kind: .cloneEnded, instance: configuration.instance, cloneID: id.rawValue,
                                               parentPath: parent.path, partialName: partial, outcome: code))
            active = nil
            configuration.activity.end()
        }

        // Pre-controles : rien n'est cree si la destination existe ou si l'espace manque.
        if SafeFileSystem.exists(finalName, in: parent) {
            await finish(.failed(.destinationExists), cleanup: .confirmed, code: "failed.destinationExists")
            return
        }
        var fs = statfs()
        if fstatfs(parent.fd, &fs) == 0, Int64(fs.f_bavail) * Int64(fs.f_bsize) < configuration.git.minimumFreeBytes {
            await finish(.failed(.insufficientSpace), cleanup: .confirmed, code: "failed.insufficientSpace")
            return
        }
        if cancelRequested {
            await finish(.failed(.cancelled(cleaned: true)), code: "cancelled")
            return
        }

        emit(.progress(.connecting), for: id)
        let command = GitEngine.cloneCommand(
            policy: configuration.git, repository: request.repository, partialName: partial, home: homeDirectory.path,
            temporaryDirectory: runDirectory.path, askpass: askpass?.scriptPath, inherited: configuration.inheritedEnvironment)
        let process: SpawnedProcess
        do {
            process = try ProcessLauncher.spawn(SpawnSpec(executable: command.executable, arguments: command.arguments,
                                                          environment: command.environment, workingDirectoryFD: parent.fd,
                                                          inheritedDescriptors: askpass.map { [(parent: $0.readDescriptor, child: AskpassSession.childDescriptor)] } ?? []))
        } catch {
            askpass?.closeReadEnd()
            await finish(.failed(.other), cleanup: .confirmed, code: "failed.spawn")
            return
        }
        askpass?.closeReadEnd()      // le jeton ne vit plus que dans le fils (fd 3)
        setProcess(process.pid)
        // F-47 : PID + date de demarrage sont journalises IMMEDIATEMENT (sans chemin, sans attendre l'`exec` du shim), puis le chemin est
        // complete. Le Reaper accepte un chemin absent (date + chef de groupe) : plus de fenetre ou un git vivant n'a aucune trace.
        let identity = configuration.inspector.start(of: process.pid).map { ProcessIdentity(pid: process.pid, start: $0) }
        await journal.append(JournalRecord(kind: .gitSpawned, instance: configuration.instance, cloneID: id.rawValue, parentPath: parent.path,
                                           partialName: partial, git: identity))
        if let path = await settledExecutablePath(of: process.pid) {
            await journal.append(JournalRecord(kind: .gitSpawned, instance: configuration.instance, cloneID: id.rawValue, parentPath: parent.path,
                                               partialName: partial, git: identity, gitExecutable: path))
        }

        let output = ProcessOutput(onProgress: { [weak self] progress in
            Task { await self?.progressFromProcess(progress, id: id) }
        })
        let queue = DispatchQueue(label: "hub.helper.clone.\(id.rawValue.uuidString)", attributes: .concurrent)
        let errReader = PipeReader(fd: process.stderrFD, queue: queue) { output.feed($0) }
        let outReader = PipeReader(fd: process.stdoutFD, queue: queue) { _ in }
        let supervisor = Task { [self] in
            await supervise(process: process, partial: partial, parent: parent, output: output)
        }
        let exit: ProcessExit = await withCheckedContinuation { continuation in
            queue.async { continuation.resume(returning: process.waitBlocking()) }
        }
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            queue.async { errReader.waitUntilClosed(); outReader.waitUntilClosed(); continuation.resume() }
        }
        supervisor.cancel()
        let supervision = await supervisor.value
        setProcess(nil)
        let tail = output.finish()

        if cancelRequested {
            let cleaned = SafeFileSystem.removeTree(partial, in: parent)
            await finish(.failed(.cancelled(cleaned: cleaned)), code: "cancelled.cleaned=\(cleaned)")
            return
        }
        if case .exited(0) = exit, supervision == .none {
            emit(.progress(.preparing), for: id)
            do {
                try SafeFileSystem.renameExclusive(partial, to: finalName, in: parent)
            } catch {
                let cleaned = SafeFileSystem.removeTree(partial, in: parent)
                let kind: CloneFailureKind = (error == .exists) ? .destinationExists : .other
                await finish(.failed(kind), cleanup: cleaned ? .confirmed : .notConfirmed, code: "failed.\(kind)")
                return
            }
            guard let identity = SafeFileSystem.identity(of: finalName, in: parent) else {
                await finish(.failed(.other), cleanup: .notConfirmed, code: "failed.identity")
                return
            }
            // Le dossier cloné est enregistré par le helper lui-meme ; le depot est celui qui a ete demande (git l'a clone).
            let registered = await registry.register(DirectoryHandle(fd: dup(parent.fd), path: parent.childPath(finalName), identity: identity),
                                                     repository: request.repository)
            await finish(.completed(ClonedRepository(project: registered, folderName: request.folderName)), code: "completed")
            return
        }
        let cleaned = SafeFileSystem.removeTree(partial, in: parent)
        let kind: CloneFailureKind
        switch supervision {
        case .diskFull: kind = .insufficientSpace
        case .timedOut: kind = .network
        case .tooLarge: kind = .other
        case .none: kind = GitEngine.classify(stderrTail: tail, hadToken: hadToken)
        }
        await finish(.failed(kind), cleanup: cleaned ? .confirmed : .notConfirmed, code: "failed.\(kind)")
    }

    private func progressFromProcess(_ progress: CloneProgress, id: CloneID) {
        guard active?.id == id else { return }
        if histories[id]?.outcome == nil { emit(.progress(progress), for: id) }
    }

    /// Chemin de l'executable une fois stabilise. `/usr/bin/git` est un shim qui se remplace (`exec`) par le vrai git : on attend que le
    /// chemin ne soit plus celui du shim (au plus ~1 s). Le shim est reconnu par IDENTITE DE FICHIER (hard links : `proc_pidpath` peut
    /// renvoyer un autre nom du meme fichier) et non par chaine.
    private func settledExecutablePath(of pid: Int32) async -> String? {
        let inspector = configuration.inspector
        let shim = Reaper.FileIdentity(path: configuration.git.executable)
        func isShim(_ path: String?) -> Bool {
            guard let path else { return false }
            if path == configuration.git.executable { return true }
            return shim != nil && Reaper.FileIdentity(path: path) == shim
        }
        var path = inspector.executablePath(of: pid)
        for _ in 0..<20 where isShim(path) {
            try? await Task.sleep(for: .milliseconds(50))
            path = inspector.executablePath(of: pid)
        }
        return path
    }

    private enum Supervision: Sendable { case none, timedOut, diskFull, tooLarge }

    /// Surveille delai, taille et espace libre pendant le clonage ; tue le groupe en cas de depassement.
    /// HORS DE L'ACTEUR (`@concurrent`, F-39) : le parcours du dossier partiel (des centaines de milliers d'entrees) ne retarde ni
    /// `cancelClone`, ni l'observation, ni aucun autre appel ; il est interruptible (annulation de la tache) et espace d'au moins 1 s.
    @concurrent
    private func supervise(process: SpawnedProcess, partial: String, parent: DirectoryHandle, output: ProcessOutput) async -> Supervision {
        let start = ContinuousClock.now
        let policy = configuration.git
        let sizer = configuration.partialSizer
        let path = parent.childPath(partial)
        var lastMeasure: ContinuousClock.Instant?
        while !Task.isCancelled {
            try? await Task.sleep(for: .milliseconds(250))
            if Task.isCancelled { break }
            if ContinuousClock.now - start > policy.timeout {
                await GroupSignal.terminateGroup(leader: process.pid, grace: policy.grace, inspector: configuration.inspector)
                return .timedOut
            }
            if output.sawDiskFull {
                await GroupSignal.terminateGroup(leader: process.pid, grace: policy.grace, inspector: configuration.inspector)
                return .diskFull
            }
            if lastMeasure.map({ ContinuousClock.now - $0 >= .seconds(1) }) ?? true {
                let size = await Self.measure(sizer, path: path, limit: policy.maxPartialBytes)
                lastMeasure = ContinuousClock.now
                if !Task.isCancelled, size > policy.maxPartialBytes {
                    await GroupSignal.terminateGroup(leader: process.pid, grace: policy.grace, inspector: configuration.inspector)
                    return .tooLarge
                }
            }
        }
        return .none
    }

    private static let sizeQueue = DispatchQueue(label: "hub.helper.partial-size", qos: .utility)

    /// Execute le mesureur sur une file dediee ; l'annulation de la tache l'interrompt (drapeau consulte pendant le parcours).
    private static func measure(_ sizer: @escaping @Sendable (String, Int64, @Sendable () -> Bool) -> Int64, path: String, limit: Int64) async -> Int64 {
        let cancelled = Mutex(false)
        return await withTaskCancellationHandler {
            await withCheckedContinuation { (continuation: CheckedContinuation<Int64, Never>) in
                sizeQueue.async { continuation.resume(returning: sizer(path, limit) { cancelled.withLock { $0 } }) }
            }
        } onCancel: {
            cancelled.withLock { $0 = true }
        }
    }

    // MARK: Configuration

    public func configuration() async throws(HelperError) -> HelperConfiguration { current }

    public func tightenConfiguration(_ proposed: HelperConfiguration) async throws(HelperError) {
        guard proposed.isWithinBounds else { throw .invalidRequest }
        guard !proposed.isWeakening(from: current) else { throw .confirmationRequired }
        apply(proposed)
    }

    public func requestWeakeningConfirmation(for proposed: HelperConfiguration) async throws(HelperError) -> ConfirmationToken {
        guard proposed.isWithinBounds else { throw .invalidRequest }
        let limits = configuration.confirmationLimits
        purgeExpiredTokens()
        // Anti-harcelement : un seul dialogue a la fois, delai minimal entre deux, verrou apres plusieurs refus (aucun dialogue affiche).
        let start = configuration.now()
        if let until = lockedUntil, start < until { throw .limitReached }
        if let last = lastPromptEnd, start - last < limits.minimumInterval { throw .limitReached }
        guard !promptInFlight else { throw .limitReached }
        promptInFlight = true
        let approved = await configuration.prompter.confirm(change: proposed, from: current)
        promptInFlight = false
        let end = configuration.now()
        lastPromptEnd = end
        guard approved else {
            consecutiveRefusals += 1
            if consecutiveRefusals >= limits.maxConsecutiveRefusals {
                lockedUntil = end + limits.lockoutDuration
                consecutiveRefusals = 0
            }
            throw .confirmationInvalid
        }
        consecutiveRefusals = 0
        var bytes = [UInt8](repeating: 0, count: 32)
        guard SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes) == errSecSuccess,
              let token = ConfirmationToken(rawValue: Data(bytes)) else { throw .unavailable }
        tokens[token] = PendingConfirmation(change: proposed, expires: end + limits.tokenLifetime)
        tokenOrder.append(token)
        while tokenOrder.count > limits.maxPendingTokens { tokens[tokenOrder.removeFirst()] = nil }   // table BORNEE
        return token
    }

    public func weakenConfiguration(_ proposed: HelperConfiguration, confirmation: ConfirmationToken) async throws(HelperError) {
        guard proposed.isWithinBounds else { throw .invalidRequest }
        purgeExpiredTokens()
        guard let pending = tokens[confirmation], pending.change == proposed else { throw .confirmationInvalid }   // lie au changement exact, non expire
        tokens[confirmation] = nil      // usage unique
        tokenOrder.removeAll { $0 == confirmation }
        apply(proposed)
    }

    private func purgeExpiredTokens() {
        let now = configuration.now()
        for (token, pending) in tokens where pending.expires <= now { tokens[token] = nil }
        tokenOrder.removeAll { tokens[$0] == nil }
    }

    /// Applique la configuration dans l'instance. Seul un etat NON PLUS FAIBLE que le defaut est ecrit sur disque : un affaiblissement
    /// confirme vaut pour la vie de l'instance (F-30, decision : pas de persistance de l'affaiblissement) ; la nouvelle instance repart
    /// du defaut (ou du dernier resserrement persiste).
    private func apply(_ proposed: HelperConfiguration) {
        current = proposed
        guard !proposed.isWeakening(from: .default) else { return }
        if let data = try? JSONEncoder().encode(proposed) {
            let temporary = configFile.deletingLastPathComponent().appending(path: ".config-\(UUID().uuidString).tmp")
            let fd = open(temporary.path, O_WRONLY | O_CREAT | O_EXCL | O_CLOEXEC, 0o600)
            if fd >= 0 {
                let ok = data.withUnsafeBytes { write(fd, $0.baseAddress, $0.count) == $0.count }
                close(fd)
                if ok { rename(temporary.path, configFile.path) } else { unlink(temporary.path) }
            }
        }
    }

    // MARK: Agent (4b)

    /// Les validations du contrat sont reelles ; la logique d'agent n'existe pas (lot 4b) : un lancement valide est refuse (`unavailable`).
    public func startAgent(_ request: AgentLaunchRequest) async throws(HelperError) -> AgentLaunchReceipt {
        // Le registre est une AIDE (identifiants stables), pas une autorite : chemin rouvert, identite de dossier comparee, origine relue.
        guard let project = await registry.verifiedProject(request.projectID, policy: configuration.policy) else { throw .unknownProject }
        if let rejection = configuration.consent.rejection(for: request.consent, project: project) { throw .consentInvalid(rejection) }
        throw .unavailable
    }
}

/// Sortie de git : progression lue sur les lignes brutes (seuls des entiers et une etape en sortent), queue d'erreur conservee APRES
/// nettoyage des secrets (`SecretStreamScrubber`) et bornee ; jamais renvoyee a l'app.
final class ProcessOutput: Sendable {
    private struct State {
        var scrubber = SecretStreamScrubber()
        var lineBuffer = ""
        var tail = ""
        var diskFull = false
        var lastProgress: CloneProgress?
    }

    private let state = Mutex(State())
    private let onProgress: @Sendable (CloneProgress) -> Void
    static let tailLimit = 8 * 1024

    init(onProgress: @escaping @Sendable (CloneProgress) -> Void) { self.onProgress = onProgress }

    var sawDiskFull: Bool { state.withLock { $0.diskFull } }

    func feed(_ chunk: Data) {
        let text = String(decoding: chunk, as: UTF8.self)
        var found: [CloneProgress] = []
        state.withLock { state in
            let safe = state.scrubber.push(text)
            appendTail(safe, to: &state)
            // Progression : lignes brutes, separees par `\r` ou `\n` ; seuls l'etape et un pourcentage sont extraits.
            state.lineBuffer += text
            let parts = state.lineBuffer.split(omittingEmptySubsequences: false, whereSeparator: { $0 == "\r" || $0 == "\n" })
            state.lineBuffer = parts.last.map(String.init) ?? ""
            if state.lineBuffer.count > 4096 { state.lineBuffer = "" }
            for line in parts.dropLast() {
                let value = String(line)
                if value.lowercased().contains("no space left on device") { state.diskFull = true }
                if let progress = GitEngine.progress(fromLine: value), progress != state.lastProgress {
                    state.lastProgress = progress
                    found.append(progress)
                }
            }
        }
        for progress in found { onProgress(progress) }
    }

    /// Fin du flux : retourne la queue (nettoyee).
    func finish() -> String {
        state.withLock { state in
            let rest = state.scrubber.finish()
            appendTail(rest, to: &state)
            return state.tail
        }
    }

    private func appendTail(_ text: String, to state: inout State) {
        state.tail += text
        if state.tail.utf8.count > Self.tailLimit { state.tail = String(state.tail.suffix(Self.tailLimit)) }
    }
}

/// Mesure de la taille allouee d'un dossier (sans suivre de liens), arretee des que `limit` est depassee ou que l'annulation est demandee.
public enum PartialSize {
    public static func measure(path: String, limit: Int64, isCancelled: @Sendable () -> Bool) -> Int64 {
        let url = URL(fileURLWithPath: path, isDirectory: true)
        guard let enumerator = FileManager.default.enumerator(at: url, includingPropertiesForKeys: [.totalFileAllocatedSizeKey], options: []) else { return 0 }
        var total: Int64 = 0
        var visited = 0
        for case let file as URL in enumerator {
            total += Int64((try? file.resourceValues(forKeys: [.totalFileAllocatedSizeKey]).totalFileAllocatedSize) ?? 0)
            visited += 1
            if total > limit { break }
            if visited % 128 == 0, isCancelled() { break }
        }
        return total
    }
}
