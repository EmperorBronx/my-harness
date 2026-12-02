import Foundation
import Darwin
import Testing
@testable import HubHelperKit
import HubShared

/// Inspecteur dont l'executable et la date de demarrage sont truques (anti-reutilisation de PID).
struct SpoofingInspector: ProcessInspecting {
    var startOverride: [Int32: ProcessStart] = [:]
    var pathOverride: [Int32: String] = [:]
    var groupOverride: [Int32: Int32] = [:]
    /// PID qui « survivent » a tout signal (isRunning reste vrai).
    var immortal: Set<Int32> = []
    let real = SystemProcessInspector()
    func start(of pid: Int32) -> ProcessStart? { real.start(of: pid).map { startOverride[pid] ?? $0 } }
    func executablePath(of pid: Int32) -> String? { pathOverride[pid] ?? real.executablePath(of: pid) }
    func isRunning(pid: Int32) -> Bool { immortal.contains(pid) || real.isRunning(pid: pid) }
    func processGroup(of pid: Int32) -> Int32? { groupOverride[pid] ?? real.processGroup(of: pid) }
}

private let deadOwner = ProcessIdentity(pid: 2_000_000, start: ProcessStart(seconds: 1, microseconds: 1))
private let reaperInstance = ProcessIdentity(pid: getpid(), start: SystemProcessInspector().start(of: getpid())!)

/// Lance `sleep 300` dans son propre groupe (comme git) et rend son identite.
private func launchOrphanCandidate() throws -> (process: SpawnedProcess, identity: ProcessIdentity, path: String) {
    let process = try ProcessLauncher.spawn(SpawnSpec(executable: "/bin/sleep", arguments: ["300"], environment: ["PATH": "/usr/bin:/bin"]))
    let inspector = SystemProcessInspector()
    var path = inspector.executablePath(of: process.pid)
    var spins = 0
    while path == nil && spins < 100 { usleep(10_000); path = inspector.executablePath(of: process.pid); spins += 1 }
    let identity = ProcessIdentity(pid: process.pid, start: inspector.start(of: process.pid)!)
    return (process, identity, path ?? "/bin/sleep")
}

private func reap(_ pid: Int32) { killpg(pid, SIGKILL); var s: Int32 = 0; waitpid(pid, &s, 0) }

private func setUp(_ root: TestRoot, inspector: any ProcessInspecting = SystemProcessInspector()) throws -> (journal: CloneJournal, reaper: Reaper, parent: String) {
    let journal = try CloneJournal(directory: URL(fileURLWithPath: try root.directory("support")))
    let reaper = Reaper(journal: journal, policy: root.policy, inspector: inspector, grace: .milliseconds(300))
    return (journal, reaper, try root.directory("projets"))
}

private func openClone(journal: CloneJournal, id: CloneID, parent: String, owner: ProcessIdentity, git: (ProcessIdentity, String?)? = nil, partial: String? = nil) async {
    let name = partial ?? SafeFileSystem.partialName(for: id)
    await journal.append(JournalRecord(kind: .cloneStarted, instance: owner, cloneID: id.rawValue, parentPath: parent, partialName: name))
    if let git {
        await journal.append(JournalRecord(kind: .gitSpawned, instance: owner, cloneID: id.rawValue, parentPath: parent, partialName: name, git: git.0, gitExecutable: git.1))
    }
}

@Suite("Reaper : orphelins, PID reutilise, journal forge, instances vivantes")
struct ReaperTests {
    @Test("Instance proprietaire morte : l'enfant orphelin (PID + date + executable concordants) est tue et le dossier partiel supprime")
    func killsOrphanAndRemovesPartial() async throws {
        let root = try TestRoot(); defer { root.remove() }
        let (journal, reaper, parent) = try setUp(root)
        let candidate = try launchOrphanCandidate()
        defer { reap(candidate.process.pid) }
        let id = CloneID()
        _ = try root.directory("projets/" + SafeFileSystem.partialName(for: id) + "/objects")
        await openClone(journal: journal, id: id, parent: parent, owner: deadOwner, git: (candidate.identity, candidate.path))

        let report = await reaper.run(current: reaperInstance)
        #expect(report.signaledProcesses == [candidate.process.pid])
        #expect(await waitUntil { !processIsAlive(candidate.process.pid) || { var s: Int32 = 0; return waitpid(candidate.process.pid, &s, WNOHANG) != 0 }() })
        #expect(!FileManager.default.fileExists(atPath: parent + "/" + SafeFileSystem.partialName(for: id)))
        #expect(report.reapedClones == [id.rawValue])
        #expect(await journal.openClones().isEmpty, "le clonage est clos au journal")
        // Idempotent : un second passage ne fait plus rien.
        let again = await reaper.run(current: reaperInstance)
        #expect(again.signaledProcesses.isEmpty && again.reapedClones.isEmpty)
    }

    @Test("PID reutilise (date de demarrage differente) : AUCUN signal, le dossier partiel est tout de meme nettoye")
    func neverSignalsReusedPID() async throws {
        let root = try TestRoot(); defer { root.remove() }
        let candidate = try launchOrphanCandidate()
        defer { reap(candidate.process.pid) }
        var inspector = SpoofingInspector()
        inspector.startOverride[candidate.process.pid] = ProcessStart(seconds: candidate.identity.start.seconds + 5, microseconds: 0)   // « autre processus »
        let (journal, reaper, parent) = try setUp(root, inspector: inspector)
        let id = CloneID()
        _ = try root.directory("projets/" + SafeFileSystem.partialName(for: id))
        await openClone(journal: journal, id: id, parent: parent, owner: deadOwner, git: (candidate.identity, candidate.path))
        let report = await reaper.run(current: reaperInstance)
        #expect(report.signaledProcesses.isEmpty)
        #expect(report.skippedMismatchedProcesses == [candidate.process.pid])
        #expect(processIsAlive(candidate.process.pid), "le processus n'a pas ete touche")
        #expect(kill(candidate.process.pid, 0) == 0)
        #expect(!FileManager.default.fileExists(atPath: parent + "/" + SafeFileSystem.partialName(for: id)))
    }

    @Test("Executable different de celui du journal : aucun signal")
    func neverSignalsDifferentExecutable() async throws {
        let root = try TestRoot(); defer { root.remove() }
        let candidate = try launchOrphanCandidate()
        defer { reap(candidate.process.pid) }
        let (journal, reaper, parent) = try setUp(root)
        let id = CloneID()
        await openClone(journal: journal, id: id, parent: parent, owner: deadOwner, git: (candidate.identity, "/usr/bin/git"))
        let report = await reaper.run(current: reaperInstance)
        #expect(report.signaledProcesses.isEmpty && report.skippedMismatchedProcesses == [candidate.process.pid])
        #expect(kill(candidate.process.pid, 0) == 0)
    }

    @Test("Shim /usr/bin/git : un journal ecrit avant l'exec (chemin du shim) reste valable pour le vrai git ; aucun autre executable n'est tolere")
    func shimTolerance() {
        #expect(Reaper.executableMatches(journaled: "/usr/bin/git", current: "/Applications/Xcode.app/Contents/Developer/usr/bin/git"))
        #expect(Reaper.executableMatches(journaled: "/usr/bin/git", current: "/Library/Developer/CommandLineTools/usr/bin/git"))
        #expect(Reaper.executableMatches(journaled: "/bin/sleep", current: "/bin/sleep"))
        #expect(!Reaper.executableMatches(journaled: "/usr/bin/git", current: "/bin/sleep"))
        #expect(!Reaper.executableMatches(journaled: "/usr/bin/git", current: "/tmp/evil/gitx"))
        // F-45 : seul le git des Outils (CLT ou Xcode sous /Applications) est tolere apres l'`exec` du shim, pas tout chemin finissant par `git`.
        for impostor in ["/tmp/evil/git", "/tmp/evil/usr/bin/git", "/Users/x/git", "/Applications/Evil/git", "/opt/homebrew/bin/git",
                         "/tmp/Evil.app/Contents/Developer/usr/bin/git", "/Applications/Xcode.app/Contents/Developer/usr/bin/../../../../tmp/git",
                         "/Library/Developer/CommandLineTools/usr/bin/git/../../evil/git", "git"] {
            #expect(!Reaper.executableMatches(journaled: "/usr/bin/git", current: impostor), "\(impostor)")
        }
        #expect(!Reaper.executableMatches(journaled: "/bin/sleep", current: "/Library/Developer/CommandLineTools/usr/bin/git"))
        #expect(!Reaper.executableMatches(journaled: "/bin/sleep", current: "/usr/bin/git"))
        #expect(!Reaper.executableMatches(journaled: nil, current: "/usr/bin/git"))
        #expect(!Reaper.executableMatches(journaled: "/usr/bin/git", current: nil))
    }

    @Test("Instance proprietaire VIVANTE : ni signal ni suppression (pas de mort d'agents vivants a la reconnexion)")
    func leavesLiveOwnersAlone() async throws {
        let root = try TestRoot(); defer { root.remove() }
        let owner = try launchOrphanCandidate()      // un autre processus bien vivant joue l'instance proprietaire
        defer { reap(owner.process.pid) }
        let child = try launchOrphanCandidate()
        defer { reap(child.process.pid) }
        let (journal, reaper, parent) = try setUp(root)
        let id = CloneID()
        _ = try root.directory("projets/" + SafeFileSystem.partialName(for: id))
        await openClone(journal: journal, id: id, parent: parent, owner: owner.identity, git: (child.identity, child.path))
        let report = await reaper.run(current: reaperInstance)
        #expect(report.skippedLiveOwners == [id.rawValue])
        #expect(report.signaledProcesses.isEmpty && report.removedPartials.isEmpty)
        #expect(kill(child.process.pid, 0) == 0)
        #expect(FileManager.default.fileExists(atPath: parent + "/" + SafeFileSystem.partialName(for: id)))
    }

    @Test("Journal FORGE : jamais de suppression hors `.hub-partial-<UUID>` sous un parent valide ; liens et autres noms refuses")
    func forgedJournalCannotDeleteAnythingElse() async throws {
        let root = try TestRoot(); defer { root.remove() }
        let (journal, reaper, parent) = try setUp(root)
        let precious = try root.directory("projets/Documents")
        try "precieux".write(toFile: precious + "/a.txt", atomically: true, encoding: .utf8)
        let outside = try root.directory("dehors")
        try "precieux".write(toFile: outside + "/b.txt", atomically: true, encoding: .utf8)

        // 1. nom quelconque
        await openClone(journal: journal, id: CloneID(), parent: parent, owner: deadOwner, partial: "Documents")
        // 2. forme correcte mais UUID different de celui du clonage
        await openClone(journal: journal, id: CloneID(), parent: parent, owner: deadOwner, partial: SafeFileSystem.partialName(for: CloneID()))
        // 3. traversee
        await openClone(journal: journal, id: CloneID(), parent: parent + "/..", owner: deadOwner)
        await openClone(journal: journal, id: CloneID(), parent: parent, owner: deadOwner, partial: "../dehors")
        // 4. parent hors racine autorisee / sensible
        let sensitive = try root.directory("Library/Caches")
        let sensitiveID = CloneID()
        _ = try root.directory("Library/Caches/" + SafeFileSystem.partialName(for: sensitiveID))
        await openClone(journal: journal, id: sensitiveID, parent: sensitive, owner: deadOwner)
        let outsideID = CloneID()
        await openClone(journal: journal, id: outsideID, parent: "/usr/local", owner: deadOwner)
        // 5. le dossier partiel est un LIEN vers un dossier a conserver
        let linkID = CloneID()
        #expect(symlink(outside, parent + "/" + SafeFileSystem.partialName(for: linkID)) == 0)
        await openClone(journal: journal, id: linkID, parent: parent, owner: deadOwner)

        let report = await reaper.run(current: reaperInstance)
        #expect(report.removedPartials.isEmpty, "rien ne doit etre supprime : \(report.removedPartials)")
        #expect(FileManager.default.fileExists(atPath: precious + "/a.txt"))
        #expect(FileManager.default.fileExists(atPath: outside + "/b.txt"))
        #expect(FileManager.default.fileExists(atPath: sensitive + "/" + SafeFileSystem.partialName(for: sensitiveID)))
        #expect(FileManager.default.fileExists(atPath: parent + "/" + SafeFileSystem.partialName(for: linkID)), "le lien lui-meme n'est pas supprime non plus")
        #expect(report.refusedPartials.count >= 6)
    }

    @Test("Journal : droits 0700/0600, aucun jeton, entrees illisibles ignorees, rotation")
    func journalHygiene() async throws {
        let root = try TestRoot(); defer { root.remove() }
        let dir = root.path + "/support/sous"
        let journal = try CloneJournal(directory: URL(fileURLWithPath: dir))
        await journal.append(JournalRecord(kind: .instanceStarted, instance: reaperInstance))
        var info = stat()
        #expect(stat(dir, &info) == 0 && info.st_mode & 0o777 == 0o700)
        #expect(stat(dir + "/journal.jsonl", &info) == 0 && info.st_mode & 0o777 == 0o600)
        // ligne corrompue + rotation
        let handle = try FileHandle(forWritingTo: URL(fileURLWithPath: dir + "/journal.jsonl"))
        handle.seekToEndOfFile(); handle.write(Data("pas du json\n".utf8)); try handle.close()
        #expect(await journal.records().count == 1)
        let big = String(repeating: "x", count: CloneJournal.maxFileBytes)
        try big.write(toFile: dir + "/journal.jsonl", atomically: false, encoding: .utf8)
        await journal.append(JournalRecord(kind: .instanceStarted, instance: reaperInstance))
        #expect(FileManager.default.fileExists(atPath: dir + "/journal.jsonl.1"))
    }
}


/// `/usr/bin/git` est un shim multi-appel (hard links) : `proc_pidpath` peut en renvoyer un autre nom de lien (F-47).
private func sameFile(_ a: String, _ b: String) -> Bool {
    var x = stat(), y = stat()
    return stat(a, &x) == 0 && stat(b, &y) == 0 && x.st_dev == y.st_dev && x.st_ino == y.st_ino
}

/// Inspecteur dont `proc_pidpath` renvoie TOUJOURS le shim (le git des Outils n'est jamais atteint) : la fenetre spawn -> journal.
struct ShimForeverInspector: ProcessInspecting {
    let real = SystemProcessInspector()
    func start(of pid: Int32) -> ProcessStart? { real.start(of: pid) }
    func executablePath(of pid: Int32) -> String? { "/usr/bin/git" }
    func processGroup(of pid: Int32) -> Int32? { real.processGroup(of: pid) }
}

@Suite("F-47 : executable journalise instable (hard links du shim), fenetre spawn -> journal, survivants")
struct ShimIdentityTests {
    private let toolsGit = "/Library/Developer/CommandLineTools/usr/bin/git"

    @Test("Journal = autre nom de lien du shim (python3, xcrun) pour un git des Outils VIVANT : le Reaper le tue et clot le clonage",
          arguments: ["/usr/bin/python3", "/usr/bin/xcrun"])
    func aliasOfShimIsKilled(alias: String) async throws {
        // python3 est un hard link du shim (meme inode) ; xcrun est l'etape intermediaire observee (regle explicite, pas un lien).
        if alias == "/usr/bin/python3" { try #require(sameFile(alias, "/usr/bin/git"), "\(alias) n'est plus un lien du shim /usr/bin/git sur cette machine") }
        try #require(FileManager.default.isExecutableFile(atPath: alias))
        let root = try TestRoot(); defer { root.remove() }
        let candidate = try launchOrphanCandidate()
        defer { reap(candidate.process.pid) }
        var inspector = SpoofingInspector()
        inspector.pathOverride[candidate.process.pid] = toolsGit      // le processus vivant est le vrai git apres l'exec
        let (journal, reaper, parent) = try setUp(root, inspector: inspector)
        let id = CloneID()
        let partial = try root.directory("projets/" + SafeFileSystem.partialName(for: id) + "/objects")
        await openClone(journal: journal, id: id, parent: parent, owner: deadOwner, git: (candidate.identity, alias))
        let report = await reaper.run(current: reaperInstance)
        #expect(report.signaledProcesses == [candidate.process.pid], "git orphelin non signale : \(report)")
        #expect(await waitUntil { !processIsAlive(candidate.process.pid) || { var s: Int32 = 0; return waitpid(candidate.process.pid, &s, WNOHANG) != 0 }() })
        #expect(report.reapedClones == [id.rawValue])
        #expect(!FileManager.default.fileExists(atPath: partial))
    }

    @Test("Fenetre spawn -> journal : PID + date journalises SANS chemin (gitSpawned incomplet) : le Reaper tue quand meme (date + chef de groupe)")
    func pidWithoutPathIsKilled() async throws {
        let root = try TestRoot(); defer { root.remove() }
        let candidate = try launchOrphanCandidate()
        defer { reap(candidate.process.pid) }
        let (journal, reaper, parent) = try setUp(root)
        let id = CloneID()
        _ = try root.directory("projets/" + SafeFileSystem.partialName(for: id))
        await openClone(journal: journal, id: id, parent: parent, owner: deadOwner, git: (candidate.identity, nil))
        let report = await reaper.run(current: reaperInstance)
        #expect(report.signaledProcesses == [candidate.process.pid], "\(report)")
        #expect(report.reapedClones == [id.rawValue])
    }

    @Test("Chemin absent ET processus qui n'est pas chef de son groupe : aucun signal, clonage laisse ouvert")
    func pidWithoutPathButNotGroupLeaderIsNotKilled() async throws {
        let root = try TestRoot(); defer { root.remove() }
        let candidate = try launchOrphanCandidate()
        defer { reap(candidate.process.pid) }
        var inspector = SpoofingInspector()
        inspector.groupOverride[candidate.process.pid] = 1
        let (journal, reaper, parent) = try setUp(root, inspector: inspector)
        let id = CloneID()
        _ = try root.directory("projets/" + SafeFileSystem.partialName(for: id))
        await openClone(journal: journal, id: id, parent: parent, owner: deadOwner, git: (candidate.identity, nil))
        let report = await reaper.run(current: reaperInstance)
        #expect(report.signaledProcesses.isEmpty)
        #expect(kill(candidate.process.pid, 0) == 0)
        #expect(report.reapedClones.isEmpty)
        #expect(await journal.openClones().count == 1)
    }

    @Test("Processus journalise IGNORE (executable different) : pas de cloneReaped, entree et dossier conserves, etat explicite ; nouveau passage identique")
    func ignoredProcessKeepsEntryOpen() async throws {
        let root = try TestRoot(); defer { root.remove() }
        let candidate = try launchOrphanCandidate()
        defer { reap(candidate.process.pid) }
        let (journal, reaper, parent) = try setUp(root)
        let id = CloneID()
        let partial = try root.directory("projets/" + SafeFileSystem.partialName(for: id) + "/objects")
        await openClone(journal: journal, id: id, parent: parent, owner: deadOwner, git: (candidate.identity, "/bin/ls"))
        for _ in 0..<2 {
            let report = await reaper.run(current: reaperInstance)
            #expect(report.signaledProcesses.isEmpty && report.skippedMismatchedProcesses == [candidate.process.pid])
            #expect(report.reapedClones.isEmpty, "clonage clos alors que le processus journalise vit encore")
            #expect(report.pendingClones == [id.rawValue])
            #expect(await journal.openClones().count == 1)
            #expect(FileManager.default.fileExists(atPath: partial))
            #expect(!(await journal.records()).contains { $0.kind == .cloneReaped })
        }
        #expect(kill(candidate.process.pid, 0) == 0)
    }

    @Test("Processus qui SURVIT au signal : pas de cloneReaped, dossier conserve, etat « survivor » journalise")
    func survivorKeepsEntryOpen() async throws {
        let root = try TestRoot(); defer { root.remove() }
        let candidate = try launchOrphanCandidate()
        defer { reap(candidate.process.pid) }
        var inspector = SpoofingInspector()
        inspector.immortal.insert(candidate.process.pid)
        let (journal, reaper, parent) = try setUp(root, inspector: inspector)
        let id = CloneID()
        let partial = try root.directory("projets/" + SafeFileSystem.partialName(for: id))
        await openClone(journal: journal, id: id, parent: parent, owner: deadOwner, git: (candidate.identity, candidate.path))
        let report = await reaper.run(current: reaperInstance)
        #expect(report.signaledProcesses == [candidate.process.pid])
        #expect(report.reapedClones.isEmpty && report.pendingClones == [id.rawValue])
        #expect(await journal.openClones().count == 1)
        #expect(FileManager.default.fileExists(atPath: partial))
        #expect(await journal.records().contains { $0.kind == .reapPending && $0.outcome == "survivor" })
    }

    @Test("Identite de fichier : un autre nom (hard link) du shim est le shim ; un autre fichier ne l'est pas")
    func fileIdentityNotString() throws {
        let root = try TestRoot(); defer { root.remove() }
        let dir = try root.directory("liens")
        try "x".write(toFile: dir + "/shim", atomically: true, encoding: .utf8)
        try "y".write(toFile: dir + "/autre", atomically: true, encoding: .utf8)
        #expect(link(dir + "/shim", dir + "/alias") == 0)
        #expect(symlink(dir + "/autre", dir + "/lien-symbolique") == 0)
        #expect(Reaper.executableMatches(journaled: dir + "/alias", current: toolsGit, preExec: [dir + "/shim"]))
        #expect(Reaper.executableMatches(journaled: dir + "/alias", current: dir + "/shim"))
        #expect(!Reaper.executableMatches(journaled: dir + "/autre", current: toolsGit, preExec: [dir + "/shim"]))
        #expect(!Reaper.executableMatches(journaled: dir + "/alias", current: "/tmp/evil/git", preExec: [dir + "/shim"]))
        #expect(!Reaper.executableMatches(journaled: dir + "/inexistant", current: toolsGit, preExec: [dir + "/shim"]))
    }

    @Test("Fenetre spawn -> journal du SERVICE : PID + date journalises des l'apparition de git, sans attendre la stabilisation du chemin")
    func serviceJournalsPIDImmediately() async throws {
        let root = try TestRoot(); defer { root.remove() }
        let server = try LocalHTTPServer(mode: .stall); defer { server.stop() }
        let service = try makeService(root: root, git: httpPolicy(port: server.port), inspector: ShimForeverInspector())
        let parent = try root.directory("projets")
        let id = CloneID()
        try await service.startClone(CloneRequest(id: id, repository: sampleRepository, parent: ProjectLocation(path: parent)!, folderName: FolderName("hello")!))
        let journal = await service.journalForTesting
        #expect(await waitUntil(timeout: .seconds(5)) { await journal.openClones().first?.git != nil })
        guard let open = await journal.openClones().first, let git = open.git else { Issue.record("aucun PID journalise"); return }
        #expect(open.gitExecutable == nil, "PID journalise AVANT la fin de l'attente de l'exec : le chemin est complete APRES, jamais devine")
        #expect(processIsAlive(git.pid))
        try await service.cancelClone(id)
        let stream = try await service.observeClone(id)
        for await _ in stream {}
    }
}

private final class BundleToken {}

@Suite("Reaper : processus reel tue (kill -9) en plein clonage")
struct KilledHelperTests {
    private func driverURL() -> URL? {
        // `swift test` : le produit `HubHelperKitDriver` est dans le dossier du bundle de test.
        let candidates = [Bundle(for: BundleToken.self).bundleURL.deletingLastPathComponent(), Bundle.main.bundleURL.deletingLastPathComponent()]
        for base in candidates {
            let url = base.appending(path: "HubHelperKitDriver")
            if FileManager.default.isExecutableFile(atPath: url.path) { return url }
        }
        return nil
    }

    @Test("Helper tue pendant un clonage : git SURVIT (observe), puis une nouvelle instance le tue et nettoie le dossier partiel")
    func killedHelperThenReaper() async throws {
        let root = try TestRoot(); defer { root.remove() }
        guard let driver = driverURL() else { Issue.record("HubHelperKitDriver introuvable"); return }
        let server = try LocalHTTPServer(mode: .stall); defer { server.stop() }
        let parent = try root.directory("projets")
        let supportPath = try root.directory("support")

        let process = Process()
        process.executableURL = driver
        process.arguments = ["--support", supportPath, "--parent", parent, "--url", "http://127.0.0.1:\(server.port)/octo/hello.git", "--name", "hello"]
        let out = Pipe(); process.standardOutput = out; process.standardError = Pipe()
        try process.run()
        defer { if process.isRunning { kill(process.processIdentifier, SIGKILL) } }
        // Attend « READY » (git a ouvert sa connexion) sans delai fixe.
        let ready = await waitUntil(timeout: .seconds(30)) { server.requestCount >= 1 }
        #expect(ready, "git n'a pas contacte le serveur de test")
        let journal = try CloneJournal(directory: URL(fileURLWithPath: supportPath))
        // Le journal recoit l'identite de git APRES l'`exec` du shim : sondage borne, pas de delai fixe.
        _ = await waitUntil(timeout: .seconds(10)) { await journal.openClones().first?.git != nil }
        guard let open = await journal.openClones().first, let git = open.git else { Issue.record("journal : pas de clonage ouvert avec git"); return }
        #expect(processIsAlive(git.pid))
        let partialPath = parent + "/" + open.partialName
        #expect(FileManager.default.fileExists(atPath: partialPath))

        // kill -9 du « helper » : git NE DOIT PAS mourir avec lui (spike « survie »).
        kill(process.processIdentifier, SIGKILL)
        process.waitUntilExit()
        try await Task.sleep(for: .milliseconds(500))
        #expect(processIsAlive(git.pid), "OBSERVATION : l'enfant survit a la mort de son parent")
        #expect(FileManager.default.fileExists(atPath: partialPath))

        // Nouvelle instance : le Reaper reprend le journal.
        let service = try makeService(root: root, support: supportPath, git: httpPolicy(port: server.port))
        let report = await service.startUp()
        #expect(report.signaledProcesses == [git.pid], "rapport : \(report) ; journal : \(open.gitExecutable ?? "nil") ; maintenant : \(SystemProcessInspector().executablePath(of: git.pid) ?? "nil")")
        #expect(await waitUntil { !processIsAlive(git.pid) }, "l'orphelin a ete tue")
        #expect(!FileManager.default.fileExists(atPath: partialPath), "dossier partiel nettoye")
        #expect(await service.journalForTesting.openClones().isEmpty)
    }
}

@Suite("F-42 : identite du processus courant")
struct CurrentIdentityTests {
    struct Blind: ProcessInspecting {
        var start: ProcessStart?
        func start(of pid: Int32) -> ProcessStart? { start }
        func executablePath(of pid: Int32) -> String? { nil }
        func processGroup(of pid: Int32) -> Int32? { nil }
    }

    @Test("Date de demarrage illisible ou nulle : ERREUR franche, jamais une identite (0, 0)")
    func noZeroFallback() throws {
        #expect(throws: SystemProcessInspector.IdentityUnavailable.self) { try SystemProcessInspector.currentIdentity(using: Blind(start: nil)) }
        #expect(throws: SystemProcessInspector.IdentityUnavailable.self) { try SystemProcessInspector.currentIdentity(using: Blind(start: ProcessStart(seconds: 0, microseconds: 0))) }
        let identity = try SystemProcessInspector.currentIdentity()
        #expect(identity.pid == getpid() && identity.start.seconds > 0)
    }
}
