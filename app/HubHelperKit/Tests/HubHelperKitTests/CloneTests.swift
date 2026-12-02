import Foundation
import Darwin
import Testing
@testable import HubHelperKit
import HubShared

@Suite("GitEngine : commande, environnement, classification (vrai git, depots locaux)")
struct GitEngineTests {
    private let production = GitPolicy.production
    private func arguments(_ policy: GitPolicy = .production, name: String = ".hub-partial-X") -> [String] {
        GitEngine.cloneArguments(policy: policy, repository: sampleRepository, partialName: name)
    }

    @Test("La commande de clonage porte les protections exigees et `--` AVANT l'URL")
    func commandContainsHardening() {
        let args = arguments()
        for required in ["protocol.allow=never", "protocol.https.allow=always", "core.hooksPath=/dev/null", "core.fsmonitor=false",
                         "http.followRedirects=false", "credential.helper=", "submodule.recurse=false", "transfer.fsckObjects=true",
                         "transfer.bundleURI=false", "core.protectHFS=true", "core.protectNTFS=true", "http.sslVerify=true"] {
            guard let index = args.firstIndex(of: required) else { Issue.record("manque : \(required)"); continue }
            #expect(args[index - 1] == "-c", "\(required) doit etre passe par -c")
        }
        let separator = args.firstIndex(of: "--")
        let url = args.firstIndex(of: "https://github.com/octo/hello.git")
        #expect(separator != nil && url != nil && separator! + 1 == url!, "`--` immediatement avant l'URL")
        #expect(args.contains("--template="))
        #expect(args.contains("--no-recurse-submodules"))
        #expect(args.last == ".hub-partial-X", "destination relative")
        #expect(!args.contains { $0.contains("ghp_") || $0.contains("x-access-token") }, "aucun jeton dans argv")
        #expect(args.filter { $0.hasPrefix("protocol.") && $0.hasSuffix("allow=always") } == ["protocol.https.allow=always"])
    }

    @Test("Environnement = liste blanche exacte ; seules les variables de proxy sont recopiees")
    func environmentIsAllowList() {
        let hostile: [String: String] = [
            "GITHUB_TOKEN": "ghp_secret", "GH_TOKEN": "x", "SSH_AUTH_SOCK": "/tmp/agent", "AWS_SECRET_ACCESS_KEY": "x", "DYLD_INSERT_LIBRARIES": "/tmp/x.dylib",
            "ANTHROPIC_API_KEY": "sk-ant-x", "GIT_SSH_COMMAND": "evil", "GIT_EXEC_PATH": "/tmp", "GIT_CONFIG_COUNT": "1", "PATH": "/tmp/bin:/usr/bin",
            "HTTPS_PROXY": "http://proxy:3128", "no_proxy": "localhost"
        ]
        let env = GitEngine.environment(policy: production, home: "/h", temporaryDirectory: "/t", askpass: nil, inherited: hostile)
        #expect(Set(env.keys) == ["PATH", "HOME", "TMPDIR", "LC_ALL", "LANG", "GIT_TERMINAL_PROMPT", "GIT_ALLOW_PROTOCOL", "GIT_CONFIG_NOSYSTEM",
                                  "GIT_CONFIG_GLOBAL", "GIT_CONFIG_SYSTEM", "HTTPS_PROXY", "no_proxy"])
        #expect(env["PATH"] == "/usr/bin:/bin")
        #expect(env["GIT_ALLOW_PROTOCOL"] == "https" && env["GIT_TERMINAL_PROMPT"] == "0" && env["GIT_CONFIG_GLOBAL"] == "/dev/null")
        let withAskpass = GitEngine.environment(policy: production, home: "/h", temporaryDirectory: "/t", askpass: "/run/askpass.sh", inherited: [:])
        #expect(withAskpass["GIT_ASKPASS"] == "/run/askpass.sh")
    }

    @Test("La configuration de l'utilisateur et du systeme n'est PAS chargee : aucun credential helper, aucun alias")
    func userConfigurationIsNeutralized() throws {
        let root = try TestRoot(); defer { root.remove() }
        let home = try root.directory("home")
        try "[credential]\n\thelper = evil-helper\n[alias]\n\tst = !touch \(root.path)/PWNED\n[core]\n\tfsmonitor = touch \(root.path)/PWNED2\n"
            .write(toFile: home + "/.gitconfig", atomically: true, encoding: .utf8)
        let env = GitEngine.environment(policy: production, home: home, temporaryDirectory: home, askpass: nil, inherited: [:])
        let probe = try runGitRaw(["config", "--list", "--show-origin"], env: env, directory: home)
        #expect(!probe.contains("evil-helper"), "le credential helper de l'utilisateur ne doit pas etre vu")
        #expect(!probe.contains("osxkeychain"), "ni celui du systeme (Xcode)")
        #expect(!probe.contains("alias.st"))
        // Avec les `-c` du clonage, la liste des credential helpers est reinitialisee (valeur vide).
        let withFlags = try runGitRaw(Array(arguments().prefix { $0 != "clone" }) + ["config", "--get-all", "credential.helper"], env: env, directory: home)
        #expect(withFlags.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
    }

    @Test("Classification sur de VRAIES sorties de git (depot absent, connexion refusee sur loopback) et sur les messages connus")
    func classifiesRealOutputs() throws {
        let root = try TestRoot(); defer { root.remove() }
        let env = GitEngine.environment(policy: localPolicy(source: "/x"), home: root.path, temporaryDirectory: root.path, askpass: nil, inherited: [:])
        let missing = try runGitRaw(["-c", "protocol.file.allow=always", "clone", "--", "file://" + root.path + "/absent", root.path + "/dest1"], env: env, directory: root.path)
        #expect(GitEngine.classify(stderrTail: missing, hadToken: false) == .notFoundOrPrivate, "sortie reelle : \(missing)")
        let refused = try runGitRaw(["-c", "protocol.http.allow=always", "clone", "--", "http://127.0.0.1:1/x.git", root.path + "/dest2"],
                                    env: GitEngine.environment(policy: httpPolicy(port: 1), home: root.path, temporaryDirectory: root.path, askpass: nil, inherited: [:]),
                                    directory: root.path)
        #expect(GitEngine.classify(stderrTail: refused, hadToken: false) == .network, "sortie reelle : \(refused)")
        // Messages documentes de git/GitHub (le helper ne les voit qu'ici ; l'app ne recoit que la cause typee).
        #expect(GitEngine.classify(stderrTail: "fatal: could not read Username for 'https://github.com': terminal prompts disabled", hadToken: false) == .notFoundOrPrivate)
        #expect(GitEngine.classify(stderrTail: "remote: Invalid username or password.\nfatal: Authentication failed for 'https://github.com/o/r.git/'", hadToken: true) == .tokenRejected)
        #expect(GitEngine.classify(stderrTail: "fatal: unable to access 'https://github.com/o/r.git/': Could not resolve host: github.com", hadToken: false) == .network)
        #expect(GitEngine.classify(stderrTail: "fatal: write error: No space left on device", hadToken: false) == .insufficientSpace)
        #expect(GitEngine.classify(stderrTail: "fatal: something odd", hadToken: false) == .other)
    }

    @Test("Progression : lignes reelles de `git clone --progress`")
    func parsesProgress() {
        #expect(GitEngine.progress(fromLine: "Cloning into '.hub-partial-X'...") == .connecting)
        #expect(GitEngine.progress(fromLine: "Receiving objects:  40% (4/10)") == .downloading(40))
        #expect(GitEngine.progress(fromLine: "Receiving objects: 100% (10/10), 1.2 MiB | 3 MiB/s, done.") == .downloading(100))
        #expect(GitEngine.progress(fromLine: "Resolving deltas:  50% (1/2)") == .preparing)
        #expect(GitEngine.progress(fromLine: "Updating files: 100% (3/3), done.") == .preparing)
        #expect(GitEngine.progress(fromLine: "warning: you appear to have cloned an empty repository.") == nil)
        #expect(GitEngine.parseVersion("git version 2.54.0 (Apple Git-157)\n") == [2, 54, 0])
        #expect(GitEngine.isAtLeast([2, 54, 0], [2, 39]) && !GitEngine.isAtLeast([2, 38, 9], [2, 39]))
    }

    private func runGitRaw(_ arguments: [String], env: [String: String], directory: String) throws -> String {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/git")
        process.arguments = arguments
        process.environment = env
        process.currentDirectoryURL = URL(fileURLWithPath: directory)
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = pipe
        try process.run()
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return String(decoding: data, as: UTF8.self)
    }
}

@Suite("Clonage reel (HelperService + git, depot source local)")
struct CloneTests {
    @Test("Clonage nominal : dossier final, depot enregistre par le helper, aucun dossier partiel, journal complet, progression croissante")
    func nominal() async throws {
        let root = try TestRoot(); defer { root.remove() }
        let source = try makeSourceRepository(in: root)
        let parent = try root.directory("projets")
        let service = try makeService(root: root, git: localPolicy(source: source))
        let run = try await runClone(service, parent: parent, name: "hello")
        guard case .completed(let cloned) = run.outcome else { Issue.record("issue : \(String(describing: run.outcome))"); return }
        #expect(cloned.folderName.rawValue == "hello")
        #expect(cloned.project.repository == sampleRepository, "le depot enregistre est celui qui a ete demande")
        #expect(run.cleanup == nil, "pas de nettoyage a confirmer pour une reussite")
        #expect(run.events.filter { if case .finished = $0 { true } else { false } }.count == 1, "une seule issue")
        #expect(FileManager.default.fileExists(atPath: parent + "/hello/.git"))
        #expect(FileManager.default.fileExists(atPath: parent + "/hello/README.md"))
        let leftovers = try FileManager.default.contentsOfDirectory(atPath: parent).filter { $0.hasPrefix(".hub-partial-") }
        #expect(leftovers.isEmpty)
        var info = stat(); #expect(stat(parent + "/hello", &info) == 0)
        #expect(cloned.project.folder == FolderIdentity(device: Int64(info.st_dev), inode: UInt64(info.st_ino)))
        // Aucun hook ni modele copie dans le depot (`--template=` vide).
        let hooks = (try? FileManager.default.contentsOfDirectory(atPath: parent + "/hello/.git/hooks")) ?? []
        #expect(hooks.isEmpty, "hooks presents : \(hooks)")
        // Progression : etapes monotones.
        let ranks = run.events.compactMap { event -> Int? in
            guard case .progress(let p) = event else { return nil }
            switch p.stage { case .connecting: return 0; case .downloading: return 1; case .preparing: return 2 }
        }
        #expect(!ranks.isEmpty && ranks == ranks.sorted())
        // Journal : debut + fin, aucune entree ouverte.
        let journal = await service.journalForTesting
        let kinds = await journal.records().map(\.kind)
        #expect(kinds.contains(.cloneStarted) && kinds.contains(.gitSpawned) && kinds.contains(.cloneEnded))
        #expect(await journal.openClones().isEmpty)
        // Le depot cloné est reconnu comme projet existant (idempotence avec registerProject).
        let again = try await service.registerProject(ProjectRegistration(location: ProjectLocation(path: parent + "/hello")!))
        #expect(again.folder == cloned.project.folder)
    }

    @Test("Dossier de destination existant : jamais ecrase, cause destinationExists, nettoyage confirme, rien de modifie")
    func destinationExists() async throws {
        let root = try TestRoot(); defer { root.remove() }
        let source = try makeSourceRepository(in: root)
        let parent = try root.directory("projets")
        _ = try root.directory("projets/hello")
        try "intact".write(toFile: parent + "/hello/important.txt", atomically: true, encoding: .utf8)
        let service = try makeService(root: root, git: localPolicy(source: source))
        let run = try await runClone(service, parent: parent, name: "hello")
        #expect(run.outcome == .failed(.destinationExists))
        #expect(run.cleanup == .confirmed)
        #expect(try String(contentsOfFile: parent + "/hello/important.txt", encoding: .utf8) == "intact")
        #expect(try FileManager.default.contentsOfDirectory(atPath: parent).sorted() == ["hello"])
    }

    @Test("Source introuvable : cause notFoundOrPrivate, dossier partiel supprime ET confirme avant l'issue")
    func missingSourceIsCleaned() async throws {
        let root = try TestRoot(); defer { root.remove() }
        let parent = try root.directory("projets")
        let service = try makeService(root: root, git: localPolicy(source: root.path + "/n-existe-pas"))
        let run = try await runClone(service, parent: parent, name: "hello")
        #expect(run.outcome == .failed(.notFoundOrPrivate))
        #expect(run.cleanup == .confirmed)
        #expect(try FileManager.default.contentsOfDirectory(atPath: parent).isEmpty)
        // L'ordre du contrat : la confirmation de nettoyage precede l'issue.
        guard let cleanupIndex = run.events.firstIndex(of: .cleanup(.confirmed)), let finishedIndex = run.events.firstIndex(where: { if case .finished = $0 { true } else { false } }) else {
            Issue.record("evenements : \(run.events)"); return
        }
        #expect(cleanupIndex < finishedIndex)
    }

    @Test("Annulation en cours de clonage : git tue, dossier partiel supprime, cleaned = true, une seule issue")
    func cancelInFlight() async throws {
        let root = try TestRoot(); defer { root.remove() }
        let server = try LocalHTTPServer(mode: .stall); defer { server.stop() }
        let parent = try root.directory("projets")
        let service = try makeService(root: root, git: httpPolicy(port: server.port))
        let id = CloneID()
        try await service.startClone(CloneRequest(id: id, repository: sampleRepository, parent: ProjectLocation(path: parent)!, folderName: FolderName("hello")!))
        let stream = try await service.observeClone(id)
        // Deterministe : on attend que git ait ouvert une connexion (le serveur la retient), pas un delai.
        #expect(await waitUntil { server.requestCount >= 1 })
        let gitPID = await service.journalForTesting.records().compactMap(\.git?.pid).first
        #expect(gitPID != nil && processIsAlive(gitPID!))
        try await service.cancelClone(id)
        var outcome: CloneOutcome?
        var finishedCount = 0
        for await event in stream { if case .finished(let o) = event { outcome = o; finishedCount += 1 } }
        #expect(outcome == .failed(.cancelled(cleaned: true)))
        #expect(finishedCount == 1, "une seule issue : annulee, jamais aussi terminee (machine du contrat)")
        #expect(try FileManager.default.contentsOfDirectory(atPath: parent).isEmpty)
        #expect(await waitUntil { !processIsAlive(gitPID!) }, "le processus git a ete arrete")
        // Annulation tardive : sans effet ; identifiant inconnu : refuse.
        try await service.cancelClone(id)
        await #expect(throws: HelperError.unknownClone) { try await service.cancelClone(CloneID()) }
    }

    @Test("Un seul clonage a la fois : le second est refuse (`busy`) sans creer de tache ni de dossier")
    func oneAtATime() async throws {
        let root = try TestRoot(); defer { root.remove() }
        let server = try LocalHTTPServer(mode: .stall); defer { server.stop() }
        let parent = try root.directory("projets")
        let service = try makeService(root: root, git: httpPolicy(port: server.port))
        let first = CloneID()
        try await service.startClone(CloneRequest(id: first, repository: sampleRepository, parent: ProjectLocation(path: parent)!, folderName: FolderName("un")!))
        await #expect(throws: HelperError.busy) {
            try await service.startClone(CloneRequest(repository: sampleRepository, parent: ProjectLocation(path: parent)!, folderName: FolderName("deux")!))
        }
        let before = try FileManager.default.contentsOfDirectory(atPath: parent).filter { !$0.hasPrefix(".hub-partial-") }
        #expect(before.isEmpty)
        try await service.cancelClone(first)
        let stream = try await service.observeClone(first)
        for await _ in stream {}
        #expect(try FileManager.default.contentsOfDirectory(atPath: parent).isEmpty)
    }

    @Test("Observation tardive : un clonage termine rejoue son issue (jamais un flux vide pris pour un helper mort)")
    func lateObservationReplaysOutcome() async throws {
        let root = try TestRoot(); defer { root.remove() }
        let source = try makeSourceRepository(in: root)
        let parent = try root.directory("projets")
        let service = try makeService(root: root, git: localPolicy(source: source))
        let id = CloneID()
        try await service.startClone(CloneRequest(id: id, repository: sampleRepository, parent: ProjectLocation(path: parent)!, folderName: FolderName("hello")!))
        #expect(await waitUntil { FileManager.default.fileExists(atPath: parent + "/hello/.git") })
        #expect(await waitUntil { (try? await service.observeClone(id)) != nil })
        var finished = false
        let stream = try await service.observeClone(id)
        for await event in stream { if case .finished(.completed) = event { finished = true } }
        #expect(finished)
    }

    @Test("Parent refuse par PathPolicy (lien symbolique, hors racine) : folderUnavailable, aucun processus")
    func refusedParent() async throws {
        let root = try TestRoot(); defer { root.remove() }
        let source = try makeSourceRepository(in: root)
        let real = try root.directory("reel")
        let link = root.path + "/lien"
        #expect(symlink(real, link) == 0)
        let service = try makeService(root: root, git: localPolicy(source: source))
        for path in [link, "/usr/bin", root.path + "/absent"] {
            await #expect(throws: HelperError.folderUnavailable) {
                try await service.startClone(CloneRequest(repository: sampleRepository, parent: ProjectLocation(path: path)!, folderName: FolderName("x")!))
            }
        }
        #expect(try FileManager.default.contentsOfDirectory(atPath: real).isEmpty)
        // Le service reste utilisable (la reservation a ete liberee).
        let ok = try await runClone(service, parent: real, name: "hello")
        if case .completed = ok.outcome {} else { Issue.record("le service est reste bloque : \(String(describing: ok.outcome))") }
    }

    @Test("Outils en ligne de commande absents : gitUnavailable, aucun dossier cree")
    func toolsMissing() async throws {
        let root = try TestRoot(); defer { root.remove() }
        let parent = try root.directory("projets")
        let service = try makeService(root: root, git: localPolicy(source: "/x"), tools: FixedTools(state: .commandLineToolsMissing))
        #expect(try await service.gitAvailability() == .commandLineToolsMissing)
        await #expect(throws: HelperError.gitUnavailable) {
            try await service.startClone(CloneRequest(repository: sampleRepository, parent: ProjectLocation(path: parent)!, folderName: FolderName("x")!))
        }
        #expect(try FileManager.default.contentsOfDirectory(atPath: parent).isEmpty)
    }

    @Test("Espace disque insuffisant (seuil minimal) : cause insufficientSpace avant tout git")
    func insufficientSpace() async throws {
        let root = try TestRoot(); defer { root.remove() }
        let parent = try root.directory("projets")
        let service = try makeService(root: root, git: GitPolicy.testing(transport: .file, minimumFreeBytes: Int64.max) { _ in "file:///x" })
        let run = try await runClone(service, parent: parent, name: "hello")
        #expect(run.outcome == .failed(.insufficientSpace))
        #expect(try FileManager.default.contentsOfDirectory(atPath: parent).isEmpty)
    }

    @Test("Delai depasse : git est arrete, cause network, dossier nettoye")
    func timeout() async throws {
        let root = try TestRoot(); defer { root.remove() }
        let server = try LocalHTTPServer(mode: .stall); defer { server.stop() }
        let parent = try root.directory("projets")
        let service = try makeService(root: root, git: httpPolicy(port: server.port, timeout: .seconds(1)))
        let run = try await runClone(service, parent: parent, name: "hello")
        #expect(run.outcome == .failed(.network))
        #expect(run.cleanup == .confirmed)
        #expect(try FileManager.default.contentsOfDirectory(atPath: parent).isEmpty)
    }
}
