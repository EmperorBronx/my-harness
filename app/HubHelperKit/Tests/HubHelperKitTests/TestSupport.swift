import Foundation
import Darwin
import Synchronization
import Testing
@testable import HubHelperKit
import HubShared

/// Equipe FICTIVE bien formee (10 caracteres A-Z0-9) pour les tests d'exigence de signature : aucun identifiant d'equipe reel n'est code en
/// dur (F-38). `HUB_TEST_TEAM_ID` (environnement du test) la remplace si une valeur reelle est voulue ; sinon un placeholder.
let testTeamID: String = {
    if let value = ProcessInfo.processInfo.environment["HUB_TEST_TEAM_ID"], value.utf8.count == 10,
       value.utf8.allSatisfy({ ($0 >= 0x30 && $0 <= 0x39) || ($0 >= 0x41 && $0 <= 0x5A) }) { return value }
    return "TESTTEAM01"
}()

// Outils de test : dossiers temporaires CANONIQUES, vrais depots git (aucun reseau, aucun github.com), serveur HTTP local (127.0.0.1).

struct TestRoot {
    let url: URL
    var path: String { url.path }

    init() throws {
        let base = FileManager.default.temporaryDirectory.appending(path: "hubhelper-tests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        // Chemin canonique (`/var` est un lien vers `/private/var`).
        let canonical = realpath(base.path, nil).map { String(cString: $0) } ?? base.path
        url = URL(fileURLWithPath: canonical)
    }

    func directory(_ name: String) throws -> String {
        let dir = url.appending(path: name)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.path
    }

    func remove() { try? FileManager.default.removeItem(at: url) }

    /// Politique de test : racine = ce dossier ; `Library` et `.ssh` refuses comme en production.
    var policy: PathPolicy {
        PathPolicy(userID: getuid(), home: path, allowedRoots: [path], deniedPrefixes: [path + "/Library", path + "/.ssh"])
    }
}

/// Git de TEST : environnement isole (aucune configuration de l'utilisateur).
@discardableResult
func runGit(_ arguments: [String], in directory: String, environment extra: [String: String] = [:]) throws -> String {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: "/usr/bin/git")
    process.arguments = arguments
    process.currentDirectoryURL = URL(fileURLWithPath: directory)
    var env = ["PATH": "/usr/bin:/bin", "HOME": directory, "GIT_CONFIG_GLOBAL": "/dev/null", "GIT_CONFIG_NOSYSTEM": "1", "LC_ALL": "C",
               "GIT_AUTHOR_NAME": "t", "GIT_AUTHOR_EMAIL": "t@example.com", "GIT_COMMITTER_NAME": "t", "GIT_COMMITTER_EMAIL": "t@example.com"]
    env.merge(extra) { $1 }
    process.environment = env
    let pipe = Pipe()
    process.standardOutput = pipe
    process.standardError = pipe
    try process.run()
    let data = pipe.fileHandleForReading.readDataToEndOfFile()
    process.waitUntilExit()
    return String(decoding: data, as: UTF8.self)
}

/// Depot source local avec un commit.
func makeSourceRepository(in root: TestRoot, name: String = "source", files: [String: String] = ["README.md": "hello\n"]) throws -> String {
    let dir = try root.directory(name)
    try runGit(["init", "-q", "-b", "main"], in: dir)
    for (file, content) in files {
        let url = URL(fileURLWithPath: dir).appending(path: file)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try content.write(to: url, atomically: true, encoding: .utf8)
    }
    try runGit(["add", "-A"], in: dir)
    try runGit(["commit", "-q", "-m", "initial"], in: dir)
    return dir
}

let sampleRepository: RepositoryReference = {
    guard let r = try? RepositoryReference(owner: "octo", name: "hello") else { preconditionFailure() }
    return r
}()

let testConsent = ConsentPolicy(currentTextVersion: 1, currentTextHash: ConsentTextHash(hex: String(repeating: "a", count: 64))!)

/// Detection des outils injectee : les tests de clonage ne dependent pas de l'etat des Outils en ligne de commande.
struct FixedTools: ToolsChecking {
    var state: GitAvailability = .available
    func availability() async -> GitAvailability { state }
}

func makeService(root: TestRoot, support: String? = nil, git: GitPolicy, tools: any ToolsChecking = FixedTools(),
                 prompter: any ConfirmationPrompting = DenyingPrompter(), inspector: any ProcessInspecting = SystemProcessInspector(),
                 instance: ProcessIdentity? = nil, protocolVersion: HelperProtocolVersion = .current,
                 inherited: [String: String] = [:], limits: ConfirmationLimits = ConfirmationLimits(),
                 now: @escaping @Sendable () -> ContinuousClock.Instant = { .now },
                 partialSizer: @escaping @Sendable (String, Int64, @Sendable () -> Bool) -> Int64 = PartialSize.measure) throws -> HelperService {
    let supportPath = try support ?? root.directory("support")
    let supportURL = URL(fileURLWithPath: supportPath)
    return try HelperService(configuration: try HelperServiceConfiguration(
        supportDirectory: supportURL, policy: root.policy, git: git, tools: tools, consent: testConsent, protocolVersion: protocolVersion,
        prompter: prompter, inspector: inspector, inheritedEnvironment: inherited, instance: instance,
        confirmationLimits: limits, now: now, partialSizer: partialSizer))
}

/// Politique de test pour un depot local (`file://`).
func localPolicy(source: String, grace: Duration = .seconds(1)) -> GitPolicy {
    GitPolicy.testing(transport: .file) { _ in "file://" + source }
}

/// Politique de test pour un serveur HTTP local.
func httpPolicy(port: UInt16, timeout: Duration = .seconds(60)) -> GitPolicy {
    GitPolicy.testing(transport: .http, askpassHost: "127.0.0.1:\(port)", timeout: timeout) { _ in "http://127.0.0.1:\(port)/octo/hello.git" }
}

struct CloneRun {
    var events: [CloneEvent] = []
    var outcome: CloneOutcome?
    var cleanup: CloneCleanup?
}

/// Demarre un clonage et collecte ses evenements jusqu'a l'issue.
func runClone(_ service: HelperService, id: CloneID = CloneID(), parent: String, name: String, credential: GitHubCredential? = nil,
              afterStart: (@Sendable () async -> Void)? = nil) async throws -> CloneRun {
    let request = CloneRequest(id: id, repository: sampleRepository, parent: ProjectLocation(path: parent)!, folderName: FolderName(name)!, credential: credential)
    try await service.startClone(request)
    let stream = try await service.observeClone(id)
    if let afterStart { await afterStart() }
    var run = CloneRun()
    for await event in stream {
        run.events.append(event)
        switch event {
        case .cleanup(let c): run.cleanup = c
        case .finished(let o): run.outcome = o
        case .progress: break
        }
    }
    return run
}

// MARK: Serveur HTTP local (loopback uniquement)

/// Serveur minimal sur 127.0.0.1 : mode `stall` (accepte puis ne repond jamais) ou mode `auth` (401 sans identifiants ; avec identifiants,
/// enregistre l'en-tete `Authorization` et repond selon `finalStatus`). Aucun acces a internet.
final class LocalHTTPServer: Sendable {
    enum Mode: Sendable { case stall, auth(finalStatus: Int) }
    struct State {
        var authorizations: [String] = []
        var requests = 0
        var observed: [String] = []
        var held: [Int32] = []
    }

    let port: UInt16
    private let listenFD: Int32
    private let state = Mutex(State())
    private let mode: Mode
    private let onAuthorized: (@Sendable () -> String)?

    init(mode: Mode, onAuthorized: (@Sendable () -> String)? = nil) throws {
        self.mode = mode
        self.onAuthorized = onAuthorized
        let fd = socket(AF_INET, SOCK_STREAM, 0)
        guard fd >= 0 else { throw POSIXError(.EIO) }
        var yes: Int32 = 1
        setsockopt(fd, SOL_SOCKET, SO_REUSEADDR, &yes, socklen_t(MemoryLayout<Int32>.size))
        var address = sockaddr_in()
        address.sin_family = sa_family_t(AF_INET)
        address.sin_addr.s_addr = inet_addr("127.0.0.1")
        address.sin_port = 0
        let bound = withUnsafePointer(to: &address) { $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { bind(fd, $0, socklen_t(MemoryLayout<sockaddr_in>.size)) } }
        guard bound == 0, listen(fd, 16) == 0 else { close(fd); throw POSIXError(.EADDRINUSE) }
        var assigned = sockaddr_in()
        var length = socklen_t(MemoryLayout<sockaddr_in>.size)
        _ = withUnsafeMutablePointer(to: &assigned) { $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { getsockname(fd, $0, &length) } }
        listenFD = fd
        port = UInt16(bigEndian: assigned.sin_port)
        let queue = DispatchQueue(label: "hub.test.http", attributes: .concurrent)
        queue.async { [self] in acceptLoop(queue: queue) }
    }

    var authorizations: [String] { state.withLock { $0.authorizations } }
    var requestCount: Int { state.withLock { $0.requests } }
    var observations: [String] { state.withLock { $0.observed } }

    func stop() {
        shutdown(listenFD, SHUT_RDWR)
        close(listenFD)
        state.withLock { s in s.held.forEach { close($0) }; s.held.removeAll() }
    }

    private func acceptLoop(queue: DispatchQueue) {
        while true {
            let client = accept(listenFD, nil, nil)
            if client < 0 { return }
            queue.async { [self] in handle(client) }
        }
    }

    private func handle(_ client: Int32) {
        if case .stall = mode {
            state.withLock { $0.requests += 1; $0.held.append(client) }
            return    // la connexion reste ouverte, sans reponse
        }
        var request = Data()
        var buffer = [UInt8](repeating: 0, count: 8192)
        while !request.suffix(4).elementsEqual([13, 10, 13, 10]) {
            let n = read(client, &buffer, buffer.count)
            if n <= 0 { close(client); return }
            request.append(contentsOf: buffer[0..<n])
            if request.count > 64 * 1024 { close(client); return }
        }
        let text = String(decoding: request, as: UTF8.self)
        let authorization = text.split(separator: "\r\n").first { $0.lowercased().hasPrefix("authorization:") }.map(String.init)
        state.withLock { $0.requests += 1; if let authorization { $0.authorizations.append(authorization) } }
        var status = 401
        var extra = "WWW-Authenticate: Basic realm=\"test\"\r\n"
        if authorization != nil, case .auth(let finalStatus) = mode {
            status = finalStatus
            extra = ""
            if let onAuthorized { let observation = onAuthorized(); state.withLock { $0.observed.append(observation) } }
        }
        let body = "no\n"
        let response = "HTTP/1.1 \(status) X\r\n\(extra)Content-Length: \(body.utf8.count)\r\nConnection: close\r\n\r\n\(body)"
        _ = response.withCString { write(client, $0, strlen($0)) }
        close(client)
    }
}

/// Sortie de `ps` (argv ou environnement) de tous les processus de l'utilisateur.
func processListing(environment: Bool) -> String {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: "/bin/ps")
    process.arguments = environment ? ["-wwE", "-U", "\(getuid())", "-o", "command="] : ["-wwx", "-o", "command="]
    let pipe = Pipe()
    process.standardOutput = pipe
    process.standardError = Pipe()
    try? process.run()
    let data = pipe.fileHandleForReading.readDataToEndOfFile()
    process.waitUntilExit()
    return String(decoding: data, as: UTF8.self)
}

/// Fait attendre une condition (sondage borne : jamais d'attente fixe pour « laisser le temps »).
func waitUntil(timeout: Duration = .seconds(20), _ condition: @Sendable () async -> Bool) async -> Bool {
    let deadline = ContinuousClock.now + timeout
    while ContinuousClock.now < deadline {
        if await condition() { return true }
        try? await Task.sleep(for: .milliseconds(20))
    }
    return await condition()
}

func processIsAlive(_ pid: Int32) -> Bool {
    // Un zombie repond a kill(0) : on s'appuie sur la table des processus.
    SystemProcessInspector().start(of: pid) != nil
}

func makeToken() -> String { "ghp_" + String((0..<30).map { _ in "abcdefghijklmnopqrstuvwxyz0123456789".randomElement()! }) }
