import Foundation
import Darwin
import Synchronization
import Testing
@testable import HubHelperKit
import HubShared

/// Executeur de commandes simule : enregistre les appels (le test prouve que `git` n'est JAMAIS lance sans Outils).
final class RecordingRunner: CommandRunning {
    private let calls = Mutex<[String]>([])
    let responses: @Sendable (String, [String]) -> CommandResult?
    init(_ responses: @escaping @Sendable (String, [String]) -> CommandResult?) { self.responses = responses }
    var recorded: [String] { calls.withLock { $0 } }
    func run(executable: String, arguments: [String]) async -> CommandResult? {
        calls.withLock { $0.append(executable + " " + arguments.joined(separator: " ")) }
        return responses(executable, arguments)
    }
}

@Suite("Outils en ligne de commande : detection injectable")
struct CommandLineToolsTests {
    @Test("xcode-select en echec : outils absents, et git n'est JAMAIS lance (le shim proposerait l'installation)")
    func missingToolsNeverRunsGit() async {
        let runner = RecordingRunner { exe, _ in exe == "/usr/bin/xcode-select" ? CommandResult(exitCode: 2, output: "xcode-select: error: unable to get active developer directory") : nil }
        let state = await CommandLineToolsDetector(runner: runner).availability()
        #expect(state == .commandLineToolsMissing)
        #expect(runner.recorded == ["/usr/bin/xcode-select -p"], "aucun autre appel : \(runner.recorded)")
    }

    @Test("Dossier des outils sans git, git trop ancien ou version illisible : outils absents")
    func incompleteTools() async {
        let noGit = RecordingRunner { exe, _ in exe == "/usr/bin/xcode-select" ? CommandResult(exitCode: 0, output: "/Library/Developer/FauxCLT\n") : nil }
        #expect(await CommandLineToolsDetector(runner: noGit).availability() == .commandLineToolsMissing)
        #expect(!noGit.recorded.contains { $0.hasPrefix("/usr/bin/git") })
        for (version, expected) in [("git version 2.30.0\n", GitAvailability.commandLineToolsMissing), ("n'importe quoi", .commandLineToolsMissing)] {
            let runner = RecordingRunner { exe, _ in
                exe == "/usr/bin/xcode-select" ? CommandResult(exitCode: 0, output: "/Applications/Xcode.app/Contents/Developer\n") : CommandResult(exitCode: 0, output: version)
            }
            #expect(await CommandLineToolsDetector(runner: runner, verifyAppleSignature: false).availability() == expected, "« \(version) »")
        }
    }

    @Test("Outils presents (simule) : disponible ; la signature Apple de git est verifiee")
    func availableAndSignature() async throws {
        let developer = "/Applications/Xcode.app/Contents/Developer"
        try #require(FileManager.default.isExecutableFile(atPath: developer + "/usr/bin/git") || FileManager.default.isExecutableFile(atPath: "/Library/Developer/CommandLineTools/usr/bin/git"))
        let directory = FileManager.default.isExecutableFile(atPath: developer + "/usr/bin/git") ? developer : "/Library/Developer/CommandLineTools"
        let runner = RecordingRunner { exe, _ in
            exe == "/usr/bin/xcode-select" ? CommandResult(exitCode: 0, output: directory + "\n") : CommandResult(exitCode: 0, output: "git version 2.54.0 (Apple Git-157)\n")
        }
        #expect(await CommandLineToolsDetector(runner: runner).availability() == .available)
        #expect(CommandLineToolsDetector.isAppleSigned(path: "/usr/bin/git"))
        #expect(!CommandLineToolsDetector.isAppleSigned(path: CommandLine.arguments[0]), "un binaire non Apple n'est pas accepte comme git")
        #expect(!CommandLineToolsDetector.isAppleSigned(path: "/n/existe/pas"))
    }

    @Test("Sur ce Mac, avec le vrai systeme : les outils sont detectes")
    func realSystem() async {
        #expect(await CommandLineToolsDetector().availability() == .available)
    }
}

@Suite("Configuration validee cote helper, handshake, agent")
struct ConfigurationTests {
    struct AcceptingPrompter: ConfirmationPrompting {
        func confirm(change: HelperConfiguration, from current: HelperConfiguration) async -> Bool { true }
    }

    private func weaker() -> HelperConfiguration {
        var c = HelperConfiguration.default
        c.webAccess = .enabled
        return c
    }

    @Test("Resserrer : accepte ; affaiblir sans jeton : confirmationRequired ; hors bornes : invalidRequest")
    func tightenAndBounds() async throws {
        let root = try TestRoot(); defer { root.remove() }
        let service = try makeService(root: root, git: localPolicy(source: "/x"))
        var tighter = HelperConfiguration.default
        tighter.maxConcurrentRuns = 2
        try await service.tightenConfiguration(tighter)
        #expect(try await service.configuration() == tighter)
        await #expect(throws: HelperError.confirmationRequired) { try await service.tightenConfiguration(.default) }
        var out = tighter; out.maxConcurrentRuns = 9
        await #expect(throws: HelperError.invalidRequest) { try await service.tightenConfiguration(out) }
        out = tighter; out.maxRunDurationSeconds = 5
        await #expect(throws: HelperError.invalidRequest) { try await service.tightenConfiguration(out) }
        // Persistance : une nouvelle instance relit la configuration (revalidee).
        let again = try makeService(root: root, support: root.path + "/support", git: localPolicy(source: "/x"))
        #expect(try await again.configuration() == tighter)
    }

    @Test("Affaiblir : jeton emis par le helper apres SA confirmation, lie au changement exact, a usage unique ; refus de l'utilisateur = pas de jeton")
    func weakening() async throws {
        let root = try TestRoot(); defer { root.remove() }
        let service = try makeService(root: root, git: localPolicy(source: "/x"), prompter: AcceptingPrompter())
        let change = weaker()
        let token = try await service.requestWeakeningConfirmation(for: change)
        var other = change; other.nativeSandbox = false
        await #expect(throws: HelperError.confirmationInvalid) { try await service.weakenConfiguration(other, confirmation: token) }
        // Le jeton lie a un autre changement est consomme par la tentative ? Non : il reste valide pour SON changement.
        try await service.weakenConfiguration(change, confirmation: token)
        #expect(try await service.configuration() == change)
        await #expect(throws: HelperError.confirmationInvalid) { try await service.weakenConfiguration(change, confirmation: token) }      // rejoue
        let forged = ConfirmationToken(rawValue: Data(repeating: 7, count: 32))!
        await #expect(throws: HelperError.confirmationInvalid) { try await service.weakenConfiguration(weaker(), confirmation: forged) }

        let refusing = try makeService(root: root, support: root.path + "/s2", git: localPolicy(source: "/x"))   // DenyingPrompter par defaut
        await #expect(throws: HelperError.confirmationInvalid) { try await refusing.requestWeakeningConfirmation(for: change) }
    }

    @Test("Poignee de main : version compatible repond avec la version du helper")
    func handshake() async throws {
        let root = try TestRoot(); defer { root.remove() }
        let service = try makeService(root: root, git: localPolicy(source: "/x"))
        let info = try await service.handshake(app: .current)
        #expect(info.protocolVersion == .current)
    }

    @Test("startAgent : projet inconnu, preuve de consentement invalide ; un lancement valide est refuse (4b non livre) et ne lance rien")
    func startAgentValidations() async throws {
        let root = try TestRoot(); defer { root.remove() }
        let service = try makeService(root: root, git: localPolicy(source: "/x"))
        let folder = try makeSourceRepository(in: root, name: "depot")
        let cfg = folder + "/.git/config"
        try (try String(contentsOfFile: cfg, encoding: .utf8) + "[remote \"origin\"]\n\turl = https://github.com/octo/hello\n").write(toFile: cfg, atomically: true, encoding: .utf8)
        let project = try await service.registerProject(ProjectRegistration(location: ProjectLocation(path: folder)!))
        let prompt = AgentPrompt("fais quelque chose")!
        func proof(version: Int = 1, hash: String = String(repeating: "a", count: 64), folder: FolderIdentity? = nil, repo: String = "octo/hello") -> ConsentProof {
            ConsentProof(textVersion: version, textHash: ConsentTextHash(hex: hash)!, folder: folder ?? project.folder, repoKey: RepositoryKey(owner: repo.split(separator: "/")[0].description, name: repo.split(separator: "/")[1].description)!)
        }
        await #expect(throws: HelperError.unknownProject) { try await service.startAgent(AgentLaunchRequest(projectID: ProjectID(), prompt: prompt, consent: proof())) }
        await #expect(throws: HelperError.consentInvalid(.outdatedTextVersion)) { try await service.startAgent(AgentLaunchRequest(projectID: project.id, prompt: prompt, consent: proof(version: 3))) }
        await #expect(throws: HelperError.consentInvalid(.textHashMismatch)) { try await service.startAgent(AgentLaunchRequest(projectID: project.id, prompt: prompt, consent: proof(hash: String(repeating: "b", count: 64)))) }
        await #expect(throws: HelperError.consentInvalid(.folderMismatch)) { try await service.startAgent(AgentLaunchRequest(projectID: project.id, prompt: prompt, consent: proof(folder: FolderIdentity(device: 1, inode: 1)))) }
        await #expect(throws: HelperError.consentInvalid(.repositoryMismatch)) { try await service.startAgent(AgentLaunchRequest(projectID: project.id, prompt: prompt, consent: proof(repo: "autre/depot"))) }
        await #expect(throws: HelperError.unavailable) { try await service.startAgent(AgentLaunchRequest(projectID: project.id, prompt: prompt, consent: proof())) }
    }
}
