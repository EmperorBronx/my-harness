import Foundation
import Darwin

// Outils processus bas niveau : identite d'un processus (PID + date de demarrage, anti-reutilisation de PID), lancement par
// `posix_spawn` (groupe dedie, descripteurs explicites, environnement fourni EN ENTIER), arret par groupe.

/// Date de demarrage d'un processus (secondes + microsecondes noyau). Avec le PID, elle identifie un processus de facon unique.
public struct ProcessStart: Sendable, Hashable, Codable {
    public let seconds: Int64
    public let microseconds: Int64
    public init(seconds: Int64, microseconds: Int64) {
        self.seconds = seconds
        self.microseconds = microseconds
    }
}

/// Identite d'un processus : PID + date de demarrage.
public struct ProcessIdentity: Sendable, Hashable, Codable {
    public let pid: Int32
    public let start: ProcessStart
    public init(pid: Int32, start: ProcessStart) {
        self.pid = pid
        self.start = start
    }
}

/// Observation des processus du systeme (injectable : les tests simulent la reutilisation d'un PID).
public protocol ProcessInspecting: Sendable {
    func start(of pid: Int32) -> ProcessStart?
    func executablePath(of pid: Int32) -> String?
    func processGroup(of pid: Int32) -> Int32?
    /// Vivant = present dans la table des processus ET pas zombie (un zombie n'est plus un processus a tuer).
    func isRunning(pid: Int32) -> Bool
}

extension ProcessInspecting {
    public func isRunning(pid: Int32) -> Bool { start(of: pid) != nil }
}

public struct SystemProcessInspector: ProcessInspecting {
    public init() {}

    public func start(of pid: Int32) -> ProcessStart? {
        var info = proc_bsdinfo()
        let size = Int32(MemoryLayout<proc_bsdinfo>.size)
        guard proc_pidinfo(pid, PROC_PIDTBSDINFO, 0, &info, size) == size else { return nil }
        return ProcessStart(seconds: Int64(info.pbi_start_tvsec), microseconds: Int64(info.pbi_start_tvusec))
    }

    public func executablePath(of pid: Int32) -> String? {
        var buffer = [CChar](repeating: 0, count: 4 * 1024)
        let n = proc_pidpath(pid, &buffer, UInt32(buffer.count))
        guard n > 0 else { return nil }
        return String(decoding: buffer.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }, as: UTF8.self)
    }

    public func isRunning(pid: Int32) -> Bool {
        var info = proc_bsdinfo()
        let size = Int32(MemoryLayout<proc_bsdinfo>.size)
        guard proc_pidinfo(pid, PROC_PIDTBSDINFO, 0, &info, size) == size else { return false }
        return info.pbi_status != UInt32(SZOMB)
    }

    public func processGroup(of pid: Int32) -> Int32? {
        let group = getpgid(pid)
        return group > 0 ? group : nil
    }

    /// Echec de lecture de l'identite du processus courant (F-42).
    public struct IdentityUnavailable: Error, Sendable, Hashable {}

    /// Identite du processus courant. ERREUR FRANCHE si la date de demarrage est illisible : un repli sur (0, 0) rendrait toutes les
    /// instances indiscernables dans le journal et casserait la detection d'instance vivante (Reaper).
    public static func currentIdentity(using inspector: any ProcessInspecting = SystemProcessInspector()) throws(IdentityUnavailable) -> ProcessIdentity {
        let pid = getpid()
        guard let start = inspector.start(of: pid), start.seconds > 0 else { throw IdentityUnavailable() }
        return ProcessIdentity(pid: pid, start: start)
    }
}

public enum SpawnError: Error, Sendable, Hashable {
    case pipeFailed(Int32)
    case spawnFailed(Int32)
    case invalidArgument
}

/// Specification d'un lancement. L'executable est un chemin ABSOLU decide par le helper ; l'environnement est transmis tel quel
/// (rien n'est herite). `workingDirectory` : descripteur deja valide (`PathPolicy`) ; le fils s'y place par `fchdir` (pas de chemin
/// re-resolu, donc pas de substitution entre la verification et le lancement).
public struct SpawnSpec: Sendable {
    public var executable: String
    public var arguments: [String]
    public var environment: [String: String]
    public var workingDirectoryFD: Int32?
    /// Descripteurs HERITES par le fils : (descripteur du parent, numero dans le fils). Tout autre descripteur est ferme
    /// (`POSIX_SPAWN_CLOEXEC_DEFAULT`). Sert au jeton de l'askpass (tube anonyme sur le fd 3, F-36).
    public var inheritedDescriptors: [(parent: Int32, child: Int32)]

    public init(executable: String, arguments: [String], environment: [String: String], workingDirectoryFD: Int32? = nil,
                inheritedDescriptors: [(parent: Int32, child: Int32)] = []) {
        self.executable = executable
        self.arguments = arguments
        self.environment = environment
        self.workingDirectoryFD = workingDirectoryFD
        self.inheritedDescriptors = inheritedDescriptors
    }
}

/// Processus lance, avec ses deux tubes de sortie (stdout, stderr). Le fils est chef de son propre groupe (`pgid == pid`).
public final class SpawnedProcess: Sendable {
    public let pid: Int32
    let stdoutFD: Int32
    let stderrFD: Int32

    init(pid: Int32, stdoutFD: Int32, stderrFD: Int32) {
        self.pid = pid
        self.stdoutFD = stdoutFD
        self.stderrFD = stderrFD
    }
}

public enum ProcessLauncher {
    /// Lance `spec` : stdin = `/dev/null`, stdout et stderr = tubes, nouveau groupe de processus, tous les autres descripteurs fermes
    /// (`POSIX_SPAWN_CLOEXEC_DEFAULT`), masque de signaux vide, dispositions par defaut.
    public static func spawn(_ spec: SpawnSpec) throws(SpawnError) -> SpawnedProcess {
        guard spec.executable.hasPrefix("/"), !spec.executable.utf8.contains(0) else { throw .invalidArgument }

        var outPipe: [Int32] = [0, 0]
        var errPipe: [Int32] = [0, 0]
        guard pipe(&outPipe) == 0 else { throw .pipeFailed(errno) }
        guard pipe(&errPipe) == 0 else {
            close(outPipe[0]); close(outPipe[1])
            throw .pipeFailed(errno)
        }
        // Les quatre extremites sont marquees CLOEXEC : un autre lancement concurrent ne les herite pas (le `dup2` des actions de fichier
        // efface le drapeau sur les descripteurs 1 et 2 du fils uniquement).
        for fd in [outPipe[0], outPipe[1], errPipe[0], errPipe[1]] { _ = fcntl(fd, F_SETFD, FD_CLOEXEC) }

        var actions: posix_spawn_file_actions_t?
        posix_spawn_file_actions_init(&actions)
        defer { posix_spawn_file_actions_destroy(&actions) }
        posix_spawn_file_actions_addopen(&actions, 0, "/dev/null", O_RDONLY, 0)
        posix_spawn_file_actions_adddup2(&actions, outPipe[1], 1)
        posix_spawn_file_actions_adddup2(&actions, errPipe[1], 2)
        for descriptor in spec.inheritedDescriptors where descriptor.child > 2 {
            if descriptor.parent == descriptor.child {
                posix_spawn_file_actions_addinherit_np(&actions, descriptor.child)     // meme numero : `dup2` serait sans effet, le fd resterait CLOEXEC
            } else {
                posix_spawn_file_actions_adddup2(&actions, descriptor.parent, descriptor.child)
            }
        }
        if let cwd = spec.workingDirectoryFD { posix_spawn_file_actions_addfchdir(&actions, cwd) }

        var attributes: posix_spawnattr_t?
        posix_spawnattr_init(&attributes)
        defer { posix_spawnattr_destroy(&attributes) }
        var allSignals = sigset_t()
        sigfillset(&allSignals)
        var noSignals = sigset_t()
        sigemptyset(&noSignals)
        posix_spawnattr_setsigdefault(&attributes, &allSignals)
        posix_spawnattr_setsigmask(&attributes, &noSignals)
        posix_spawnattr_setpgroup(&attributes, 0)
        posix_spawnattr_setflags(&attributes, Int16(POSIX_SPAWN_SETPGROUP | POSIX_SPAWN_SETSIGDEF | POSIX_SPAWN_SETSIGMASK | POSIX_SPAWN_CLOEXEC_DEFAULT))

        let argv: [UnsafeMutablePointer<CChar>?] = ([spec.executable] + spec.arguments).map { strdup($0) } + [nil]
        let envp: [UnsafeMutablePointer<CChar>?] = spec.environment.sorted { $0.key < $1.key }.map { strdup("\($0.key)=\($0.value)") } + [nil]
        defer {
            argv.forEach { free($0) }
            envp.forEach { free($0) }
        }

        var pid: pid_t = 0
        let status = posix_spawn(&pid, spec.executable, &actions, &attributes, argv, envp)
        close(outPipe[1])
        close(errPipe[1])
        guard status == 0 else {
            close(outPipe[0]); close(errPipe[0])
            throw .spawnFailed(status)
        }
        return SpawnedProcess(pid: pid, stdoutFD: outPipe[0], stderrFD: errPipe[0])
    }
}

public enum ProcessExit: Sendable, Hashable {
    case exited(Int32)
    case signaled(Int32)
}

/// Lecture d'un tube en continu (fil dedie : lecture bloquante) ; les morceaux sont transmis tels quels a `onChunk`.
/// Le descripteur est ferme a la fin du flux.
final class PipeReader: Sendable {
    private let done: DispatchSemaphore

    init(fd: Int32, queue: DispatchQueue, onChunk: @escaping @Sendable (Data) -> Void) {
        let semaphore = DispatchSemaphore(value: 0)
        done = semaphore
        queue.async {
            var buffer = [UInt8](repeating: 0, count: 16 * 1024)
            while true {
                let n = read(fd, &buffer, buffer.count)
                if n > 0 { onChunk(Data(buffer[0..<n])) } else if n == 0 || errno != EINTR { break }
            }
            close(fd)
            semaphore.signal()
        }
    }

    /// Attend la fin du flux (bloquant ; a n'appeler que depuis une file dediee).
    func waitUntilClosed() { done.wait() }
}

extension SpawnedProcess {
    /// Attend la fin du processus (appel bloquant : a faire depuis une file dediee, jamais depuis le pool cooperatif).
    func waitBlocking() -> ProcessExit {
        var status: Int32 = 0
        while waitpid(pid, &status, 0) < 0 {
            if errno != EINTR { return .exited(-1) }
        }
        if (status & 0x7f) == 0 { return .exited((status >> 8) & 0xff) }
        return .signaled(status & 0x7f)
    }
}

public enum GroupSignal {
    /// SIGTERM au groupe, puis SIGKILL au groupe apres `grace`. Retourne quand le chef du groupe a disparu ou apres le SIGKILL.
    /// `leader` doit etre le PID chef du groupe (`pgid == pid`) ; ne fait rien si ce n'est pas le cas (jamais de signal a un groupe tiers).
    public static func terminateGroup(leader pid: Int32, grace: Duration, inspector: any ProcessInspecting = SystemProcessInspector()) async {
        guard pid > 1, inspector.processGroup(of: pid) == pid else { return }
        killpg(pid, SIGTERM)
        let deadline = ContinuousClock.now + grace
        while ContinuousClock.now < deadline {
            if kill(pid, 0) != 0 && errno == ESRCH { break }
            // Un fils zombie (non encore attendu) repond a `kill(pid, 0)` : on teste le groupe entier.
            if killpg(pid, 0) != 0 && errno == ESRCH { break }
            try? await Task.sleep(for: .milliseconds(25))
        }
        killpg(pid, SIGKILL)
    }
}
