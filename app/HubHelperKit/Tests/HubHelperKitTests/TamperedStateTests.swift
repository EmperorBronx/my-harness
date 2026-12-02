import Foundation
import Darwin
import Testing
@testable import HubHelperKit
import HubShared

/// F-30 : `config.json` et `registry.json` sont modifiables par tout processus du meme utilisateur. Ils ne peuvent ni affaiblir la
/// configuration au demarrage, ni servir de base a une decision de securite.
@Suite("F-30 : configuration et registre alteres hors du helper")
struct TamperedStateTests {
    struct AcceptingPrompter: ConfirmationPrompting {
        func confirm(change: HelperConfiguration, from current: HelperConfiguration) async -> Bool { true }
    }

    private func write(_ configuration: HelperConfiguration, to support: String) throws {
        try JSONEncoder().encode(configuration).write(to: URL(fileURLWithPath: support + "/config.json"))
    }

    @Test("Un config.json PLUS FAIBLE que le defaut, ecrit hors du helper, est ignore : la configuration demarre aux valeurs par defaut")
    func weakerFileIgnored() async throws {
        let root = try TestRoot(); defer { root.remove() }
        let support = try root.directory("support")
        var weak = HelperConfiguration.default
        weak.nativeSandbox = false; weak.webAccess = .enabled; weak.maxRunDurationSeconds = 28_800
        try write(weak, to: support)
        let service = try makeService(root: root, support: support, git: localPolicy(source: "/x"))
        #expect(try await service.configuration() == .default)
    }

    @Test("Un fichier a moitie resserre, a moitie affaibli est ignore EN ENTIER (aucun melange)")
    func mixedFileIgnored() async throws {
        let root = try TestRoot(); defer { root.remove() }
        let support = try root.directory("support")
        var mixed = HelperConfiguration.default
        mixed.maxConcurrentRuns = 1; mixed.webAccess = .enabled
        try write(mixed, to: support)
        let service = try makeService(root: root, support: support, git: localPolicy(source: "/x"))
        #expect(try await service.configuration() == .default)
    }

    @Test("Un fichier plus RESTRICTIF que le defaut est conserve (resserrer reste persistant)")
    func tighterFileKept() async throws {
        let root = try TestRoot(); defer { root.remove() }
        let support = try root.directory("support")
        var tighter = HelperConfiguration.default
        tighter.maxConcurrentRuns = 1; tighter.maxRunDurationSeconds = 600
        try write(tighter, to: support)
        let service = try makeService(root: root, support: support, git: localPolicy(source: "/x"))
        #expect(try await service.configuration() == tighter)
    }

    @Test("Un affaiblissement CONFIRME vaut pour la vie de l'instance seulement : il n'est pas persiste, la nouvelle instance repart du defaut")
    func weakeningNotPersisted() async throws {
        let root = try TestRoot(); defer { root.remove() }
        let support = try root.directory("support")
        let service = try makeService(root: root, support: support, git: localPolicy(source: "/x"), prompter: AcceptingPrompter())
        var weak = HelperConfiguration.default
        weak.webAccess = .enabled
        let token = try await service.requestWeakeningConfirmation(for: weak)
        try await service.weakenConfiguration(weak, confirmation: token)
        #expect(try await service.configuration() == weak, "effectif dans l'instance")
        if let data = FileManager.default.contents(atPath: support + "/config.json"), let stored = try? JSONDecoder().decode(HelperConfiguration.self, from: data) {
            #expect(!stored.isWeakening(from: .default), "le fichier ne doit jamais porter l'affaiblissement")
        }
        let restarted = try makeService(root: root, support: support, git: localPolicy(source: "/x"))
        #expect(try await restarted.configuration() == .default)
    }

    @Test("config.json remplace par un FIFO : le demarrage ne gele pas et repart du defaut")
    func configFifo() async throws {
        let root = try TestRoot(); defer { root.remove() }
        let support = try root.directory("support")
        #expect(mkfifo(support + "/config.json", 0o600) == 0)
        let service = finishesWithin(.seconds(2)) { try? makeService(root: root, support: support, git: localPolicy(source: "/x")) }
        let built = try #require(service ?? nil, "le demarrage ne doit pas se bloquer sur un FIFO")
        #expect(try await built.configuration() == .default)
    }

    // MARK: Registre

    private func registerHello(root: TestRoot, support: String) async throws -> (RegisteredProject, String, AgentPrompt) {
        let folder = try makeSourceRepository(in: root, name: "depot")
        try runGit(["remote", "add", "origin", "https://github.com/octo/hello.git"], in: folder)
        let service = try makeService(root: root, support: support, git: localPolicy(source: "/x"))
        let project = try await service.registerProject(ProjectRegistration(location: ProjectLocation(path: folder)!))
        return (project, folder, AgentPrompt("x")!)
    }

    private func proof(_ project: RegisteredProject) -> ConsentProof {
        ConsentProof(textVersion: 1, textHash: testConsent.currentTextHash, folder: project.folder, repoKey: RepositoryKey(owner: "octo", name: "hello")!)
    }

    private func tamperRegistry(_ support: String, _ edit: (inout [String: Any]) -> Void) throws {
        let url = URL(fileURLWithPath: support + "/registry.json")
        var entries = try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [[String: Any]])
        edit(&entries[0])
        try JSONSerialization.data(withJSONObject: entries).write(to: url)
    }

    @Test("registry.json : l'origine alteree n'est PAS crue ; elle est relue dans `.git/config` (consentement valide pour le vrai depot)")
    func registryRepositoryRereadFromDisk() async throws {
        let root = try TestRoot(); defer { root.remove() }
        let support = try root.directory("support")
        let (project, _, prompt) = try await registerHello(root: root, support: support)
        try tamperRegistry(support) { $0["repository"] = ["owner": "evil", "name": "evil"] }
        let service = try makeService(root: root, support: support, git: localPolicy(source: "/x"))
        // Preuve de consentement du VRAI depot : valide (le lancement lui-meme n'est pas livre : `unavailable`).
        await #expect(throws: HelperError.unavailable) { try await service.startAgent(AgentLaunchRequest(projectID: project.id, prompt: prompt, consent: proof(project))) }
    }

    @Test("registry.json : une identite de dossier falsifiee ou un dossier remplace au meme chemin ne designent AUCUN projet")
    func registryIdentityVerified() async throws {
        let root = try TestRoot(); defer { root.remove() }
        let support = try root.directory("support")
        let (project, folder, prompt) = try await registerHello(root: root, support: support)
        try tamperRegistry(support) { $0["folder"] = ["device": 1, "inode": 1] }
        let forged = try makeService(root: root, support: support, git: localPolicy(source: "/x"))
        await #expect(throws: HelperError.unknownProject) { try await forged.startAgent(AgentLaunchRequest(projectID: project.id, prompt: prompt, consent: proof(project))) }

        // Dossier REMPLACE au meme chemin (autre inode) : le registre sain ne le reconnait plus.
        let support2 = try root.directory("support2")
        let (project2, folder2, _) = try await registerHello(root: root, support: support2)
        try FileManager.default.moveItem(atPath: folder2, toPath: root.path + "/ancien")
        _ = try makeSourceRepository(in: root, name: "depot")
        try runGit(["remote", "add", "origin", "https://github.com/octo/hello.git"], in: folder)
        let replaced = try makeService(root: root, support: support2, git: localPolicy(source: "/x"))
        await #expect(throws: HelperError.unknownProject) { try await replaced.startAgent(AgentLaunchRequest(projectID: project2.id, prompt: prompt, consent: proof(project2))) }
    }

    @Test("registry.json remplace par un FIFO : ignore sans geler")
    func registryFifo() async throws {
        let root = try TestRoot(); defer { root.remove() }
        let support = try root.directory("support")
        #expect(mkfifo(support + "/registry.json", 0o600) == 0)
        let service = finishesWithin(.seconds(2)) { try? makeService(root: root, support: support, git: localPolicy(source: "/x")) }
        #expect((service ?? nil) != nil)
    }
}
