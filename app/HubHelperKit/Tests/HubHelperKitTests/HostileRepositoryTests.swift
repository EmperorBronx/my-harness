import Foundation
import Darwin
import Testing
@testable import HubHelperKit
import HubShared

/// Depots hostiles : hooks, configuration et filtres pieges. Aucun ne doit s'executer ; chaque test a un TEMOIN (controle) qui prouve
/// que le piege fonctionnerait sans la protection testee.
@Suite("Depots hostiles : rien du depot ni de l'utilisateur ne s'execute")
struct HostileRepositoryTests {
    /// Cree un dossier avec un script `touch <marqueur>` et rend (script, marqueur).
    private func trap(_ root: TestRoot, name: String) throws -> (script: String, marker: String) {
        let marker = root.path + "/MARQUEUR-\(name)"
        let script = root.path + "/piege-\(name).sh"
        try "#!/bin/sh\ntouch '\(marker)'\n".write(toFile: script, atomically: true, encoding: .utf8)
        chmod(script, 0o755)
        return (script, marker)
    }

    @Test("Depot SOURCE piege (hooks, core.fsmonitor, filtre smudge, packObjectsHook, .gitattributes) : rien ne s'execute, aucun hook n'est copie")
    func hostileSourceDoesNotExecute() async throws {
        let root = try TestRoot(); defer { root.remove() }
        let (script, marker) = try trap(root, name: "source")
        let source = try makeSourceRepository(in: root, files: ["README.md": "x\n", ".gitattributes": "* filter=evil\n"])
        for hook in ["post-checkout", "post-merge", "post-commit", "pre-push", "reference-transaction"] {
            let path = source + "/.git/hooks/" + hook
            try "#!/bin/sh\ntouch '\(marker)'\n".write(toFile: path, atomically: true, encoding: .utf8)
            chmod(path, 0o755)
        }
        let config = source + "/.git/config"
        let existing = try String(contentsOfFile: config, encoding: .utf8)
        try (existing + "[core]\n\tfsmonitor = \(script)\n\thooksPath = \(root.path)\n[filter \"evil\"]\n\tsmudge = \(script)\n\tclean = \(script)\n[uploadpack]\n\tpackObjectsHook = \(script)\n[alias]\n\tclone = !\(script)\n")
            .write(toFile: config, atomically: true, encoding: .utf8)
        try runGit(["checkout", "-q", "--", "."], in: source, environment: [:])   // prepare l'arbre ; le piege n'est pas encore actif pour cet appel : on nettoie le marqueur
        try? FileManager.default.removeItem(atPath: marker)

        let parent = try root.directory("projets")
        let service = try makeService(root: root, git: localPolicy(source: source))
        let run = try await runClone(service, parent: parent, name: "hello")
        guard case .completed = run.outcome else { Issue.record("issue : \(String(describing: run.outcome))"); return }
        #expect(!FileManager.default.fileExists(atPath: marker), "un piege du depot s'est execute")
        let hooks = (try? FileManager.default.contentsOfDirectory(atPath: parent + "/hello/.git/hooks")) ?? []
        #expect(hooks.isEmpty, "aucun hook ne doit etre copie : \(hooks)")
        let cloneConfig = try String(contentsOfFile: parent + "/hello/.git/config", encoding: .utf8)
        #expect(!cloneConfig.contains(script) && !cloneConfig.contains("fsmonitor") && !cloneConfig.contains("smudge"), "la configuration du depot source n'est pas reprise")
    }

    @Test("Configuration utilisateur piegee (core.hooksPath, modele, variables GIT_*) : ignoree par le helper ; TEMOIN : sans durcissement le piege s'execute")
    func hostileUserEnvironment() async throws {
        let root = try TestRoot(); defer { root.remove() }
        let (script, marker) = try trap(root, name: "user")
        let hooksDir = try root.directory("hostile-hooks")
        try "#!/bin/sh\ntouch '\(marker)'\n".write(toFile: hooksDir + "/post-checkout", atomically: true, encoding: .utf8)
        chmod(hooksDir + "/post-checkout", 0o755)
        let templateDir = try root.directory("hostile-template/hooks")
        try "#!/bin/sh\ntouch '\(marker)'\n".write(toFile: templateDir + "/post-checkout", atomically: true, encoding: .utf8)
        chmod(templateDir + "/post-checkout", 0o755)
        let hostileHome = try root.directory("hostile-home")
        try "[core]\n\thooksPath = \(hooksDir)\n\tfsmonitor = \(script)\n[init]\n\ttemplateDir = \(root.path)/hostile-template\n"
            .write(toFile: hostileHome + "/.gitconfig", atomically: true, encoding: .utf8)
        let source = try makeSourceRepository(in: root)
        let hostileEnv: [String: String] = [
            "HOME": hostileHome, "GIT_CONFIG_GLOBAL": hostileHome + "/.gitconfig", "GIT_TEMPLATE_DIR": root.path + "/hostile-template",
            "GIT_CONFIG_COUNT": "1", "GIT_CONFIG_KEY_0": "core.hooksPath", "GIT_CONFIG_VALUE_0": hooksDir, "GIT_EXEC_PATH": "/nonexistent",
            "GIT_SSH_COMMAND": script, "PATH": "/tmp"
        ]

        // TEMOIN : un clonage ordinaire avec cet environnement execute le piege (le test est donc sensible).
        let witness = Process()
        witness.executableURL = URL(fileURLWithPath: "/usr/bin/git")
        var env = hostileEnv
        env["PATH"] = "/usr/bin:/bin"
        env.removeValue(forKey: "GIT_EXEC_PATH")
        witness.environment = env
        witness.arguments = ["-c", "protocol.file.allow=always", "clone", "-q", "file://" + source, root.path + "/temoin"]
        witness.standardError = Pipe(); witness.standardOutput = Pipe()
        try witness.run(); witness.waitUntilExit()
        #expect(FileManager.default.fileExists(atPath: marker), "TEMOIN : sans durcissement le piege doit s'executer (sinon ce test ne prouve rien)")
        try FileManager.default.removeItem(atPath: marker)

        // Helper : meme environnement hostile « herite », durcissement actif.
        let parent = try root.directory("projets")
        let service = try makeService(root: root, git: localPolicy(source: source), inherited: hostileEnv)
        let run = try await runClone(service, parent: parent, name: "hello")
        guard case .completed = run.outcome else { Issue.record("issue : \(String(describing: run.outcome))"); return }
        #expect(!FileManager.default.fileExists(atPath: marker), "le piege utilisateur s'est execute malgre le durcissement")
    }

    @Test("Enregistrer un dossier existant PIEGE ne lance jamais git : config lue comme un fichier ; l'origine GitHub est reconnue")
    func registeringHostileFolderNeverRunsGit() async throws {
        let root = try TestRoot(); defer { root.remove() }
        let (script, marker) = try trap(root, name: "register")
        let folder = try makeSourceRepository(in: root, name: "piege")
        let config = folder + "/.git/config"
        try (try String(contentsOfFile: config, encoding: .utf8)
             + "[remote \"origin\"]\n\turl = https://github.com/octo/hello.git\n\tfetch = +refs/heads/*:refs/remotes/origin/*\n"
             + "[core]\n\tfsmonitor = \(script)\n\tsshCommand = \(script)\n\tpager = \(script)\n[alias]\n\tstatus = !\(script)\n[filter \"x\"]\n\tclean = \(script)\n")
            .write(toFile: config, atomically: true, encoding: .utf8)
        for hook in ["post-checkout", "pre-commit", "fsmonitor-watchman"] {
            try "#!/bin/sh\ntouch '\(marker)'\n".write(toFile: folder + "/.git/hooks/" + hook, atomically: true, encoding: .utf8)
            chmod(folder + "/.git/hooks/" + hook, 0o755)
        }
        try? FileManager.default.removeItem(atPath: marker)
        let service = try makeService(root: root, git: localPolicy(source: folder))
        let registered = try await service.registerProject(ProjectRegistration(location: ProjectLocation(path: folder)!))
        #expect(registered.repository == sampleRepository)
        #expect(!FileManager.default.fileExists(atPath: marker), "git a ete execute dans un dossier non fiable")
    }

    @Test("Origine avec identifiants integres ou hors GitHub : repository = nil (jamais recopie ni transmis)")
    func unusableOrigins() async throws {
        let root = try TestRoot(); defer { root.remove() }
        let service = try makeService(root: root, git: localPolicy(source: "/x"))
        for (index, url) in ["https://user:secret@github.com/octo/hello.git", "https://gitlab.com/octo/hello.git", "git@github.com:octo/hello.git",
                             "file:///etc", "ext::sh -c touch% /tmp/x"].enumerated() {
            let folder = try makeSourceRepository(in: root, name: "d\(index)")
            let config = folder + "/.git/config"
            try (try String(contentsOfFile: config, encoding: .utf8) + "[remote \"origin\"]\n\turl = \(url)\n").write(toFile: config, atomically: true, encoding: .utf8)
            let registered = try await service.registerProject(ProjectRegistration(location: ProjectLocation(path: folder)!))
            #expect(registered.repository == nil, "« \(url) » ne doit pas etre accepte")
        }
    }
}

@Suite("Registre de projets : idempotence de registerProject")
struct RegistryTests {
    @Test("Meme dossier = meme ProjectID, le registre ne grossit pas ; deplacement = meme identifiant ; remplacement = nouvel identifiant")
    func idempotence() async throws {
        let root = try TestRoot(); defer { root.remove() }
        let folder = try makeSourceRepository(in: root, name: "depot")
        let config = folder + "/.git/config"
        try (try String(contentsOfFile: config, encoding: .utf8) + "[remote \"origin\"]\n\turl = https://github.com/octo/hello\n").write(toFile: config, atomically: true, encoding: .utf8)
        let supportPath = try root.directory("support")
        let service = try makeService(root: root, support: supportPath, git: localPolicy(source: "/x"))
        let registration = ProjectRegistration(location: ProjectLocation(path: folder)!)
        let first = try await service.registerProject(registration)
        let second = try await service.registerProject(registration)
        let third = try await service.registerProject(registration)
        #expect(first == second && second == third)
        let registry = ProjectRegistry(file: URL(fileURLWithPath: supportPath + "/registry.json"))
        #expect(await registry.count == 1)

        // Une NOUVELLE instance du helper retrouve le meme identifiant (registre persiste, 0600).
        var info = stat(); #expect(stat(supportPath + "/registry.json", &info) == 0)
        #expect(info.st_mode & 0o777 == 0o600)
        let restarted = try makeService(root: root, support: supportPath, git: localPolicy(source: "/x"))
        #expect(try await restarted.registerProject(registration) == first)

        // Meme dossier deplace : meme identite, meme identifiant.
        try FileManager.default.moveItem(atPath: folder, toPath: root.path + "/deplace")
        let moved = try await service.registerProject(ProjectRegistration(location: ProjectLocation(path: root.path + "/deplace")!))
        #expect(moved.id == first.id && moved.folder == first.folder)
        // Un autre dossier au chemin d'origine : autre identite, autre identifiant.
        let replacement = try makeSourceRepository(in: root, name: "depot")
        let cfg2 = replacement + "/.git/config"
        try (try String(contentsOfFile: cfg2, encoding: .utf8) + "[remote \"origin\"]\n\turl = https://github.com/octo/hello\n").write(toFile: cfg2, atomically: true, encoding: .utf8)
        let other = try await service.registerProject(ProjectRegistration(location: ProjectLocation(path: replacement)!))
        #expect(other.id != first.id && other.folder != first.folder)
    }

    @Test("Dossier sans depot GitHub lisible : inspection seulement, rien n'est stocke ; chemin refuse : folderUnavailable")
    func nonRepositoryIsNotStored() async throws {
        let root = try TestRoot(); defer { root.remove() }
        let plain = try root.directory("simple")
        let supportPath = try root.directory("support")
        let service = try makeService(root: root, support: supportPath, git: localPolicy(source: "/x"))
        for _ in 0..<5 {
            let result = try await service.registerProject(ProjectRegistration(location: ProjectLocation(path: plain)!))
            #expect(result.repository == nil)
        }
        let registry = ProjectRegistry(file: URL(fileURLWithPath: supportPath + "/registry.json"))
        #expect(await registry.count == 0)
        let link = root.path + "/lien"; #expect(symlink(plain, link) == 0)
        for path in [link, "/usr/bin", root.path + "/absent", root.path + "/Library"] {
            await #expect(throws: HelperError.folderUnavailable) { try await service.registerProject(ProjectRegistration(location: ProjectLocation(path: path)!)) }
        }
    }
}
