import Foundation
import Darwin
import Security
import HubShared

/// Resultat d'une commande courte lancee par le helper (sortie bornee et nettoyee).
public struct CommandResult: Sendable, Hashable {
    public let exitCode: Int32
    public let output: String
}

/// Execution de commandes courtes (injectable : les tests simulent l'absence des Outils en ligne de commande).
public protocol CommandRunning: Sendable {
    func run(executable: String, arguments: [String]) async -> CommandResult?
}

/// Lance `executable` avec un environnement minimal et un delai ; sortie bornee a 16 Kio.
public struct SystemCommandRunner: CommandRunning {
    public let timeout: Duration
    public init(timeout: Duration = .seconds(10)) { self.timeout = timeout }

    public func run(executable: String, arguments: [String]) async -> CommandResult? {
        let spec = SpawnSpec(executable: executable, arguments: arguments,
                             environment: ["PATH": "/usr/bin:/bin", "LC_ALL": "C", "LANG": "C", "HOME": NSTemporaryDirectory()])
        guard let process = try? ProcessLauncher.spawn(spec) else { return nil }
        let collected = Mutex16K()
        let queue = DispatchQueue(label: "hub.helper.command", attributes: .concurrent)
        let outReader = PipeReader(fd: process.stdoutFD, queue: queue) { collected.append($0) }
        let errReader = PipeReader(fd: process.stderrFD, queue: queue) { _ in }
        let timer = Task {
            try? await Task.sleep(for: timeout)
            if !Task.isCancelled { killpg(process.pid, SIGKILL) }
        }
        let exit: ProcessExit = await withCheckedContinuation { continuation in
            queue.async { continuation.resume(returning: process.waitBlocking()) }
        }
        timer.cancel()
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            queue.async { outReader.waitUntilClosed(); errReader.waitUntilClosed(); continuation.resume() }
        }
        guard case .exited(let code) = exit else { return nil }
        return CommandResult(exitCode: code, output: SecretScrubber.scrub(collected.text))
    }
}

import Synchronization

private final class Mutex16K: Sendable {
    private let storage = Mutex<Data>(Data())
    func append(_ chunk: Data) { storage.withLock { if $0.count < 16 * 1024 { $0.append(chunk.prefix(16 * 1024 - $0.count)) } } }
    var text: String { storage.withLock { String(decoding: $0, as: UTF8.self) } }
}

/// Etat des Outils en ligne de commande d'Apple (precondition du clonage).
public protocol ToolsChecking: Sendable {
    func availability() async -> GitAvailability
}

/// Detection (architecture §4.2) : `xcode-select -p` d'abord ; `git` n'est lance (`--version`) QUE si les outils existent, parce que le
/// shim `/usr/bin/git` d'un Mac sans outils affiche une invite d'installation. Puis : `<outils>/usr/bin/git` present, `/usr/bin/git`
/// signe par Apple (F-12), version >= minimum.
///
/// Limite documentee (F-40) : la signature verifiee est celle du SHIM `/usr/bin/git` ; le binaire qui s'execute reellement apres l'`exec`
/// du shim est le git des Outils (`<outils>/usr/bin/git`), dont la signature n'est pas verifiee separement. Le plancher de version
/// (2.39) est conserve : la version minimale corrigee des CVE connues de git n'a PAS pu etre verifiee dans la documentation locale
/// (aucune note de version livree avec les Outils) ; a relever sur la foi des avis de securite publies (ARCHITECTURE-PROJETS §4.2).
public struct CommandLineToolsDetector: ToolsChecking {
    public static let minimumGitVersion = [2, 39]

    private let runner: any CommandRunning
    private let gitPath: String
    private let minimumVersion: [Int]
    private let verifyAppleSignature: Bool

    public init(runner: any CommandRunning = SystemCommandRunner(), gitPath: String = "/usr/bin/git",
                minimumVersion: [Int] = CommandLineToolsDetector.minimumGitVersion, verifyAppleSignature: Bool = true) {
        self.runner = runner
        self.gitPath = gitPath
        self.minimumVersion = minimumVersion
        self.verifyAppleSignature = verifyAppleSignature
    }

    public func availability() async -> GitAvailability {
        guard let selected = await runner.run(executable: "/usr/bin/xcode-select", arguments: ["-p"]), selected.exitCode == 0 else {
            return .commandLineToolsMissing
        }
        let developerDirectory = selected.output.trimmingCharacters(in: .whitespacesAndNewlines)
        guard developerDirectory.hasPrefix("/"),
              FileManager.default.isExecutableFile(atPath: developerDirectory + "/usr/bin/git") else { return .commandLineToolsMissing }
        if verifyAppleSignature, !Self.isAppleSigned(path: gitPath) { return .commandLineToolsMissing }
        guard let version = await runner.run(executable: gitPath, arguments: ["--version"]), version.exitCode == 0,
              let parsed = GitEngine.parseVersion(version.output), GitEngine.isAtLeast(parsed, minimumVersion) else {
            return .commandLineToolsMissing
        }
        return .available
    }

    /// `/usr/bin/git` doit etre signe par Apple (`anchor apple`).
    static func isAppleSigned(path: String) -> Bool {
        var code: SecStaticCode?
        guard SecStaticCodeCreateWithPath(URL(fileURLWithPath: path) as CFURL, SecCSFlags(), &code) == errSecSuccess, let code else { return false }
        var requirement: SecRequirement?
        guard SecRequirementCreateWithString("anchor apple" as CFString, SecCSFlags(), &requirement) == errSecSuccess, let requirement else { return false }
        return SecStaticCodeCheckValidity(code, SecCSFlags(), requirement) == errSecSuccess
    }
}
