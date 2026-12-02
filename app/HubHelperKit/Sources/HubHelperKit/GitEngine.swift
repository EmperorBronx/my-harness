import Foundation
import Darwin
import HubShared

/// Politique de `git` du helper. Aucune valeur ne vient de l'app (F-07) : executable, protocoles, hote de l'askpass et URL sont
/// decides ici. La production n'accepte que `https://github.com` (`GitPolicy.production`) ; les variantes `file`/`http` n'existent
/// que dans les builds DEBUG (tests) et ne sont donc pas livrees.
public struct GitPolicy: Sendable {
    public enum Transport: Sendable, Hashable {
        case https
        #if DEBUG
        case file
        case http
        #endif

        var name: String {
            switch self {
            case .https: "https"
            #if DEBUG
            case .file: "file"
            case .http: "http"
            #endif
            }
        }
    }

    public static let productionExecutable = "/usr/bin/git"
    public static let productionHost = "github.com"

    public var executable: String
    public var transport: Transport
    /// Hote auquel l'askpass peut repondre (anti-redirection).
    public var askpassHost: String
    /// Construit l'URL a partir de la reference VALIDEE (proprietaire, depot).
    public var resolveURL: @Sendable (RepositoryReference) -> String
    /// Delai maximal d'un clonage.
    public var timeout: Duration
    /// Plafond de taille du dossier partiel (octets) ; au-dela, le clonage est interrompu.
    public var maxPartialBytes: Int64
    /// Espace libre minimal requis sur le volume cible avant de cloner (octets).
    public var minimumFreeBytes: Int64
    /// Delai de grace entre SIGTERM et SIGKILL.
    public var grace: Duration

    public static let production = GitPolicy(
        executable: productionExecutable, transport: .https, askpassHost: productionHost,
        resolveURL: { "https://github.com/\($0.owner)/\($0.name).git" },
        timeout: .seconds(30 * 60), maxPartialBytes: 20 * 1024 * 1024 * 1024, minimumFreeBytes: 500 * 1024 * 1024, grace: .seconds(5))

    #if DEBUG
    /// Variante de TEST : transport et URL imposes par le test (depot local `file://`, serveur `http://127.0.0.1`).
    public static func testing(transport: Transport, askpassHost: String = productionHost, timeout: Duration = .seconds(60),
                               minimumFreeBytes: Int64 = 0, maxPartialBytes: Int64 = 1 << 40,
                               resolveURL: @escaping @Sendable (RepositoryReference) -> String) -> GitPolicy {
        GitPolicy(executable: productionExecutable, transport: transport, askpassHost: askpassHost, resolveURL: resolveURL,
                  timeout: timeout, maxPartialBytes: maxPartialBytes, minimumFreeBytes: minimumFreeBytes, grace: .seconds(2))
    }
    #endif
}

/// Commande git complete, construite par le helper.
public struct GitCommand: Sendable, Hashable {
    public let executable: String
    public let arguments: [String]
    public let environment: [String: String]
}

public enum GitEngine {
    /// Variables de proxy recopiees telles quelles si presentes (architecture §4.3). Rien d'autre n'est herite.
    static let proxyVariables = ["HTTPS_PROXY", "https_proxy", "HTTP_PROXY", "http_proxy", "NO_PROXY", "no_proxy", "ALL_PROXY", "all_proxy"]

    /// Arguments de `git clone` (architecture §4.3 + F-10) :
    /// `-c` DURCISSANT avant la sous-commande, `--` AVANT l'URL, destination relative (le fils est place dans le dossier parent
    /// par `fchdir`). `--template=` vide : aucun hook ni modele n'est copie dans le nouveau depot.
    public static func cloneArguments(policy: GitPolicy, repository: RepositoryReference, partialName: String) -> [String] {
        var config = [
            "protocol.allow=never",
            "protocol.\(policy.transport.name).allow=always",
            "core.hooksPath=/dev/null",
            "core.fsmonitor=false",
            "http.followRedirects=false",
            "credential.helper=",
            "submodule.recurse=false",
            "transfer.fsckObjects=true",
            // F-40 : un depot hostile ne peut pas faire telecharger de « bundle » via une URI annoncee par le serveur ; protections des noms
            // de fichiers HFS+/NTFS (chemins piegeux dans `.git`) forcees quel que soit le systeme ; verification TLS jamais desactivee.
            "transfer.bundleURI=false",
            "core.protectHFS=true",
            "core.protectNTFS=true",
            "http.sslVerify=true"
        ]
        config.sort()   // ordre deterministe (tests)
        var arguments: [String] = []
        for item in config { arguments += ["-c", item] }
        arguments += ["clone", "--progress", "--no-recurse-submodules", "--template=", "--origin", "origin",
                      "--", policy.resolveURL(repository), partialName]
        return arguments
    }

    /// Environnement MINIMAL (liste blanche). `home` : dossier prive du helper (0700) ; `askpass` : script ephemere (jeton fourni seulement).
    /// Aucune variable n'est heritee, sauf les proxys. Configuration systeme et utilisateur de git NEUTRALISEES : pas de credential
    /// helper (osxkeychain, gh), pas d'alias, pas de `core.*` de l'utilisateur.
    public static func environment(policy: GitPolicy, home: String, temporaryDirectory: String, askpass: String?,
                                   inherited: [String: String] = ProcessInfo.processInfo.environment) -> [String: String] {
        var env: [String: String] = [
            "PATH": "/usr/bin:/bin",
            "HOME": home,
            "TMPDIR": temporaryDirectory,
            "LC_ALL": "C",
            "LANG": "C",
            "GIT_TERMINAL_PROMPT": "0",
            "GIT_ALLOW_PROTOCOL": policy.transport.name,
            "GIT_CONFIG_NOSYSTEM": "1",
            "GIT_CONFIG_GLOBAL": "/dev/null",
            "GIT_CONFIG_SYSTEM": "/dev/null"
        ]
        if let askpass { env["GIT_ASKPASS"] = askpass }
        for name in proxyVariables { if let value = inherited[name] { env[name] = value } }
        return env
    }

    public static func cloneCommand(policy: GitPolicy, repository: RepositoryReference, partialName: String, home: String,
                                    temporaryDirectory: String, askpass: String?, inherited: [String: String] = ProcessInfo.processInfo.environment) -> GitCommand {
        GitCommand(executable: policy.executable,
                   arguments: cloneArguments(policy: policy, repository: repository, partialName: partialName),
                   environment: environment(policy: policy, home: home, temporaryDirectory: temporaryDirectory, askpass: askpass, inherited: inherited))
    }

    // MARK: Progression et classification (sur la sortie d'erreur de git, JAMAIS renvoyee a l'app)

    /// Progression lisible depuis une ligne de stderr (`Receiving objects:  40% (4/10)`, `Resolving deltas: ...`, `Updating files`).
    public static func progress(fromLine line: String) -> CloneProgress? {
        if line.hasPrefix("Receiving objects:") || line.hasPrefix("remote: Counting objects") || line.hasPrefix("Receiving") {
            return .downloading(percent(in: line))
        }
        if line.hasPrefix("Resolving deltas:") || line.hasPrefix("Updating files:") || line.hasPrefix("Checking out") || line.hasPrefix("Filtering content:") {
            return .preparing
        }
        if line.hasPrefix("Cloning into") { return .connecting }
        return nil
    }

    private static func percent(in line: String) -> Int? {
        guard let percentSign = line.firstIndex(of: "%") else { return nil }
        let digits = line[..<percentSign].reversed().prefix { $0.isNumber }
        return Int(String(digits.reversed()))
    }

    /// Cause d'echec depuis le code de sortie et la queue de stderr (deja nettoyee). `hadToken` : un jeton a ete fourni a git.
    public static func classify(stderrTail: String, hadToken: Bool, diskFull: Bool = false) -> CloneFailureKind {
        let text = stderrTail.lowercased()
        if diskFull || text.contains("no space left on device") || text.contains("disk quota exceeded") { return .insufficientSpace }
        if hadToken, text.contains("authentication failed") || text.contains("invalid username or password")
            || text.contains("bad credentials") || text.contains("returned error: 401") || text.contains("returned error: 403") {
            return .tokenRejected
        }
        if text.contains("terminal prompts disabled") || text.contains("repository not found") || text.contains("does not exist")
            || text.contains("returned error: 404") || text.contains("could not read username") || text.contains("not found")
            || text.contains("does not appear to be a git repository") || text.contains("could not read from remote repository") {
            return .notFoundOrPrivate
        }
        if text.contains("could not resolve host") || text.contains("failed to connect") || text.contains("connection refused")
            || text.contains("connection timed out") || text.contains("operation timed out") || text.contains("network is unreachable")
            || text.contains("unable to access") || text.contains("early eof") || text.contains("the remote end hung up")
            || text.contains("ssl") || text.contains("tls") || text.contains("curl ") {
            return .network
        }
        return .other
    }

    /// Version de git depuis `git version 2.54.0 (Apple Git-157)`.
    public static func parseVersion(_ output: String) -> [Int]? {
        let words = output.split(whereSeparator: { $0 == " " || $0 == "\n" })
        guard words.count >= 3, words[0] == "git", words[1] == "version" else { return nil }
        let numbers = words[2].split(separator: ".").compactMap { Int($0) }
        return numbers.isEmpty ? nil : numbers
    }

    public static func isAtLeast(_ version: [Int], _ minimum: [Int]) -> Bool {
        for index in 0..<max(version.count, minimum.count) {
            let a = index < version.count ? version[index] : 0
            let b = index < minimum.count ? minimum[index] : 0
            if a != b { return a > b }
        }
        return true
    }
}
