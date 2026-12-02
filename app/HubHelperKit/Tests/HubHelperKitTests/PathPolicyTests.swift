import Foundation
import Darwin
import Testing
@testable import HubHelperKit
import HubShared

@Suite("PathPolicy : chemins canoniques, symlinks, racines, volumes")
struct PathPolicyTests {
    private func open(_ policy: PathPolicy, _ path: String, writable: Bool = false) -> Result<DirectoryHandle, PathRejection> {
        guard let location = ProjectLocation(path: path) else { return .failure(.notCanonical) }
        do throws(PathRejection) { return .success(try policy.open(location, requireWritable: writable)) } catch { return .failure(error) }
    }

    @Test("Dossier canonique sous la racine : accepte, identite lue sur le descripteur")
    func acceptsCanonical() throws {
        let root = try TestRoot(); defer { root.remove() }
        let dir = try root.directory("projets")
        let handle = try open(root.policy, dir, writable: true).get()
        var info = stat()
        #expect(stat(dir, &info) == 0)
        #expect(handle.identity == FolderIdentity(device: Int64(info.st_dev), inode: UInt64(info.st_ino)))
    }

    @Test("`..` est refuse des la construction de ProjectLocation ; `//`, `/.` et un chemin non canonique le sont par la politique")
    func rejectsNonCanonical() throws {
        let root = try TestRoot(); defer { root.remove() }
        let dir = try root.directory("projets")
        #expect(ProjectLocation(path: dir + "/../projets") == nil)
        #expect(open(root.policy, dir + "//").isFailure(.notCanonical))
        #expect(open(root.policy, dir + "/./").isFailure(.notCanonical))
        #expect(open(root.policy, dir + "/").isFailure(.notCanonical))
    }

    @Test("Un lien symbolique est refuse : dernier composant, composant intermediaire, cible exterieure")
    func rejectsSymlinks() throws {
        let root = try TestRoot(); defer { root.remove() }
        let real = try root.directory("reel")
        let outside = try root.directory("dehors")
        let link = root.path + "/lien"
        #expect(symlink(real, link) == 0)
        #expect(open(root.policy, link).isFailure(.symlink))
        // composant intermediaire
        _ = try root.directory("reel/sous")
        #expect(open(root.policy, link + "/sous").isFailure(.symlink))
        // lien vers l'exterieur de la racine autorisee
        let policy = PathPolicy(userID: getuid(), home: real, allowedRoots: [real], deniedPrefixes: [])
        #expect(symlink(outside, real + "/evasion") == 0)
        #expect(open(policy, real + "/evasion").isFailure(.symlink))
        // le fichier n'est pas un dossier
        try "x".write(toFile: real + "/fichier", atomically: true, encoding: .utf8)
        #expect(open(policy, real + "/fichier").isFailure(.notDirectory))
        #expect(open(policy, real + "/absent").isFailure(.notFound))
    }

    @Test("Hors des racines autorisees, dossier personnel lui-meme, `/`, dossiers sensibles : refuses")
    func rejectsOutsideAndDenied() throws {
        let root = try TestRoot(); defer { root.remove() }
        let allowed = try root.directory("home")
        _ = try root.directory("home/Library/Caches")
        _ = try root.directory("home/.ssh")
        _ = try root.directory("home/ok")
        let policy = PathPolicy(userID: getuid(), home: allowed, allowedRoots: [allowed],
                                deniedPrefixes: [allowed + "/Library", allowed + "/.ssh", "/System", "/usr"])
        #expect(open(policy, allowed + "/ok").isSuccess)
        #expect(open(policy, allowed).isFailure(.outsideAllowedRoots))
        #expect(open(policy, root.path).isFailure(.outsideAllowedRoots))
        #expect(open(policy, allowed + "/Library/Caches").isFailure(.denied))
        #expect(open(policy, allowed + "/.ssh").isFailure(.denied))
        #expect(open(policy, "/usr/bin").isFailure(.denied))
        #expect(open(policy, "/System/Library").isFailure(.denied))
        #expect(ProjectLocation(path: "/") == nil, "la racine n'est meme pas un ProjectLocation")
    }

    @Test("Production : ~/Library, ~/.ssh, ~/.claude, le dossier personnel lui-meme et /Volumes seul sont refuses")
    func productionDenyList() {
        let policy = PathPolicy.production()
        for sub in ["Library", "Library/Application Support", ".ssh", ".claude", ".gnupg", ".config"] {
            #expect(open(policy, policy.home + "/" + sub).isFailure(.denied), "\(sub) doit etre refuse (liste de refus, avant tout acces disque)")
        }
        #expect(!open(policy, policy.home).isSuccess)
        #expect(!open(policy, "/Volumes").isSuccess)
        #expect(!open(policy, "/etc").isSuccess)
    }

    @Test("Racine d'un volume (point de montage) : refusee")
    func rejectsMountPoint() throws {
        // `/System/Volumes/Data` est un point de montage ; la politique d'essai l'autorise comme racine et accepte tout proprietaire.
        let policy = PathPolicy(userID: 0, home: "/System/Volumes", allowedRoots: ["/System/Volumes"], deniedPrefixes: [])
        #expect(open(policy, "/System/Volumes/Data").isFailure(.mountPoint))
    }

    @Test("Dossier appartenant a un autre utilisateur : refuse")
    func rejectsForeignOwner() throws {
        let root = try TestRoot(); defer { root.remove() }
        let dir = try root.directory("projets")
        let foreign = PathPolicy(userID: getuid() &+ 1, home: root.path, allowedRoots: [root.path], deniedPrefixes: [])
        #expect(open(foreign, dir).isFailure(.notOwnedByUser))
    }

    @Test("Dossier non inscriptible refuse comme PARENT de clonage")
    func rejectsNonWritableParent() throws {
        let root = try TestRoot(); defer { root.remove() }
        let dir = try root.directory("lecture")
        chmod(dir, 0o500)
        defer { chmod(dir, 0o700) }
        #expect(open(root.policy, dir, writable: true).isFailure(.notWritable))
        #expect(open(root.policy, dir, writable: false).isSuccess)
    }

    @Test(".git doit etre un repertoire reel : fichier `gitdir:`, lien, absence refuses")
    func gitDirectory() throws {
        let root = try TestRoot(); defer { root.remove() }
        let policy = root.policy
        let withGit = try root.directory("a"); _ = try root.directory("a/.git")
        let gitFile = try root.directory("b"); try "gitdir: ../ailleurs".write(toFile: gitFile + "/.git", atomically: true, encoding: .utf8)
        let gitLink = try root.directory("c"); let elsewhere = try root.directory("ailleurs"); #expect(symlink(elsewhere, gitLink + "/.git") == 0)
        let none = try root.directory("d")
        try policy.requireGitDirectory(in: open(policy, withGit).get())
        for dir in [gitFile, gitLink, none] {
            let handle = try open(policy, dir).get()
            #expect(throws: PathRejection.notGitRepository) { try policy.requireGitDirectory(in: handle) }
        }
    }

    @Test("Le lancement se place dans le dossier par DESCRIPTEUR : remplacer le chemin par un lien apres validation ne redirige rien")
    func spawnUsesDescriptorNotPath() async throws {
        let root = try TestRoot(); defer { root.remove() }
        let parent = try root.directory("parent")
        let evil = try root.directory("evil")
        let handle = try open(root.policy, parent, writable: true).get()
        // Substitution apres validation : le dossier valide est deplace, un lien vers `evil` prend sa place.
        try FileManager.default.moveItem(atPath: parent, toPath: root.path + "/parent-deplace")
        #expect(symlink(evil, parent) == 0)
        let process = try ProcessLauncher.spawn(SpawnSpec(executable: "/usr/bin/touch", arguments: ["marqueur"],
                                                          environment: ["PATH": "/usr/bin"], workingDirectoryFD: handle.fd))
        _ = await withCheckedContinuation { c in DispatchQueue.global().async { c.resume(returning: process.waitBlocking()) } }
        #expect(FileManager.default.fileExists(atPath: root.path + "/parent-deplace/marqueur"), "ecrit dans le dossier VALIDE")
        #expect(!FileManager.default.fileExists(atPath: evil + "/marqueur"), "rien dans la cible du lien substitue")
        close(process.stdoutFD); close(process.stderrFD)
    }
}

@Suite("SafeFileSystem : suppression sans suivre de lien, renommage exclusif, noms de dossiers partiels")
struct SafeFileSystemTests {
    @Test("removeTree ne suit pas les liens : la cible d'un lien reste intacte")
    func removeTreeDoesNotFollowSymlinks() throws {
        let root = try TestRoot(); defer { root.remove() }
        let parent = try root.directory("parent")
        let outside = try root.directory("dehors")
        try "precieux".write(toFile: outside + "/garde.txt", atomically: true, encoding: .utf8)
        let victim = try root.directory("parent/.hub-partial-X/sous")
        #expect(symlink(outside, victim + "/lien") == 0)
        try "a".write(toFile: victim + "/a.txt", atomically: true, encoding: .utf8)
        chmod(victim + "/a.txt", 0o444)      // fichier en lecture seule (comme les paquets git)
        let handle = try PathPolicy(userID: getuid(), home: root.path, allowedRoots: [root.path], deniedPrefixes: []).open(ProjectLocation(path: parent)!)
        #expect(SafeFileSystem.removeTree(".hub-partial-X", in: handle))
        #expect(!FileManager.default.fileExists(atPath: parent + "/.hub-partial-X"))
        #expect(FileManager.default.fileExists(atPath: outside + "/garde.txt"), "la cible du lien n'a pas ete touchee")
    }

    @Test("Renommage exclusif : n'ecrase jamais une destination existante")
    func renameNeverOverwrites() throws {
        let root = try TestRoot(); defer { root.remove() }
        let parent = try root.directory("parent")
        _ = try root.directory("parent/a"); _ = try root.directory("parent/b")
        try "b".write(toFile: parent + "/b/marqueur", atomically: true, encoding: .utf8)
        let handle = try root.policy.open(ProjectLocation(path: parent)!)
        #expect(throws: SafeFileSystem.Failure.exists) { try SafeFileSystem.renameExclusive("a", to: "b", in: handle) }
        #expect(FileManager.default.fileExists(atPath: parent + "/b/marqueur"))
        try SafeFileSystem.renameExclusive("a", to: "c", in: handle)
        #expect(FileManager.default.fileExists(atPath: parent + "/c"))
    }

    @Test("Seule la forme exacte `.hub-partial-<UUID>` est reconnue")
    func partialNames() {
        let id = CloneID()
        let name = SafeFileSystem.partialName(for: id)
        #expect(SafeFileSystem.cloneID(fromPartialName: name) == id)
        for bad in ["", ".hub-partial-", ".hub-partial-X", "hub-partial-" + id.rawValue.uuidString, name + "x", name.lowercased(),
                    ".hub-partial-../" + id.rawValue.uuidString, "Documents", ".hub-partial-" + id.rawValue.uuidString + "/.."] {
            #expect(SafeFileSystem.cloneID(fromPartialName: bad) == nil, "« \(bad) » ne doit pas etre reconnu")
        }
    }
}

@Suite("PathPolicy : logique restrictive (F-34) et octets UTF-8 (F-33)")
struct PathPolicyRestrictiveTests {
    private func open(_ policy: PathPolicy, _ path: String) -> Result<DirectoryHandle, PathRejection> {
        guard let location = ProjectLocation(path: path) else { return .failure(.notCanonical) }
        do throws(PathRejection) { return .success(try policy.open(location)) } catch { return .failure(error) }
    }

    /// Politique d'essai SANS liste de refus explicite : seule la logique structurelle (composants `.`, `Applications`, `bin`, `.app`) agit.
    private func bare(_ root: TestRoot) -> PathPolicy {
        PathPolicy(userID: getuid(), home: root.path, allowedRoots: [root.path], deniedPrefixes: [])
    }

    @Test("F-34 : tout composant commencant par `.` sous le dossier personnel est refuse, a tout niveau (.vim, .oh-my-zsh, .zshrc.d, sous-dossier)")
    func dotComponentsDenied() throws {
        let root = try TestRoot(); defer { root.remove() }
        for sub in [".vim", ".oh-my-zsh/custom", ".zshrc.d", "Documents/.cache", ".Trash"] { _ = try root.directory(sub) }
        for sub in [".vim", ".oh-my-zsh/custom", ".zshrc.d", "Documents/.cache", ".Trash"] {
            #expect(open(bare(root), root.path + "/" + sub).isFailure(.denied), "\(sub) doit etre refuse")
        }
    }

    @Test("F-34 : Applications, bin et Library (premier niveau du dossier personnel, casse ignoree) sont refuses")
    func homeTopLevelDenied() throws {
        let root = try TestRoot(); defer { root.remove() }
        for sub in ["Applications/x", "bin/x", "Library/x", "Applications"] { _ = try root.directory(sub) }
        for sub in ["Applications/x", "bin/x", "Library/x", "applications/x"] {
            #expect(open(bare(root), root.path + "/" + sub).isFailure(.denied), "\(sub)")
        }
    }

    @Test("F-34 : les racines usuelles (Documents, Desktop, Developer, un dossier quelconque) restent acceptees ; Applications dans un sous-dossier aussi")
    func usualRootsAllowed() throws {
        let root = try TestRoot(); defer { root.remove() }
        for sub in ["Documents/projets", "Desktop/x", "Developer/depot", "Projets/un", "Documents/Applications"] { _ = try root.directory(sub) }
        for sub in ["Documents/projets", "Desktop/x", "Developer/depot", "Projets/un", "Documents/Applications"] {
            #expect(open(bare(root), root.path + "/" + sub).isSuccess, "\(sub) doit etre accepte")
        }
    }

    @Test("F-34 : volumes externes (racine `/Volumes`) : un composant cache y est refuse aussi ; la politique de production liste les racines")
    func volumesAndProduction() throws {
        let production = PathPolicy.production()
        #expect(production.allowedRoots.contains("/Volumes"))
        #expect(open(production, "/Volumes/Externe/.Spotlight-V100").isFailure(.denied))
        for hidden in [".vim", ".oh-my-zsh", ".zshrc.d", ".gitconfig.d", ".ssh/x", "Applications/x", "bin/x"] {
            #expect(open(production, production.home + "/" + hidden).isFailure(.denied), "\(hidden) : refus AVANT tout acces disque")
        }
    }

    @Test("F-34 : un composant se terminant par `.app` (paquet applicatif) est refuse, majuscules comprises")
    func appBundleDenied() throws {
        let root = try TestRoot(); defer { root.remove() }
        _ = try root.directory("Documents/Outil.app/Contents"); _ = try root.directory("Documents/Autre.APP")
        #expect(open(bare(root), root.path + "/Documents/Outil.app").isFailure(.denied))
        #expect(open(bare(root), root.path + "/Documents/Outil.app/Contents").isFailure(.denied))
        #expect(open(bare(root), root.path + "/Documents/Autre.APP").isFailure(.denied))
    }

    @Test("F-33 : `~/.ssh/\u{301}x` (marque combinante apres `/`) est refuse (le prefixe se comparait par Character)")
    func combiningMarkAfterSlash() throws {
        let root = try TestRoot(); defer { root.remove() }
        _ = try root.directory(".ssh/\u{301}x")
        let policy = PathPolicy(userID: getuid(), home: root.path, allowedRoots: [root.path], deniedPrefixes: [root.path + "/.ssh"])
        #expect(open(policy, root.path + "/.ssh/\u{301}x").isFailure(.denied))
        // Meme sans liste de refus, les marques combinantes sont refusees.
        #expect(open(bare(root), root.path + "/.ssh/\u{301}x").isFailure(.denied))
    }

    @Test("F-33 : marques combinantes, caracteres de formatage et bidi dans un composant sont refuses (hors dossier cache)")
    func suspiciousScalars() throws {
        let root = try TestRoot(); defer { root.remove() }
        let names = ["a\u{301}", "e\u{200B}x", "doc\u{202E}fdp", "x\u{2066}y", "\u{FEFF}z", "p\u{200D}q"]
        for name in names { _ = try root.directory("Documents/" + name) }
        for name in names { #expect(open(bare(root), root.path + "/Documents/" + name).isFailure(.denied), "\(name.unicodeScalars.map { $0.value })") }
    }

    @Test("F-33 : FolderName refuse marques, formatage, bidi, nom cache (`.x`, collision avec `.hub-partial-`) et suffixe `.app`")
    func folderNameRules() {
        for bad in ["a\u{301}", "e\u{200B}x", "doc\u{202E}fdp", ".cache", ".hub-partial-X", "Outil.app", "Outil.APP", "\u{301}x"] {
            #expect(FolderName(bad) == nil, "\(bad.unicodeScalars.map { $0.value })")
        }
        for good in ["hello", "mon-depot", "Cafe", "caf\u{E9}", "a.b", "depot.git", "app", "my.application"] { #expect(FolderName(good) != nil, "\(good)") }
    }
}

extension Result where Failure == PathRejection {
    var isSuccess: Bool { if case .success = self { true } else { false } }
    func isFailure(_ expected: PathRejection) -> Bool { if case .failure(let e) = self { e == expected } else { false } }
}
