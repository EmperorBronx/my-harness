import Foundation
import Darwin
import HubShared

/// Resultat d'un passage du Reaper (compte rendu SANS chemin ni texte de git).
public struct ReaperReport: Sendable, Hashable {
    public var reapedClones: [UUID] = []
    public var signaledProcesses: [Int32] = []
    /// Processus journalises dont l'executable ou la date de demarrage ne correspondent plus : AUCUN signal envoye.
    public var skippedMismatchedProcesses: [Int32] = []
    public var removedPartials: [String] = []
    /// Clonages d'une instance encore vivante : intouches.
    public var skippedLiveOwners: [UUID] = []
    public var refusedPartials: [UUID] = []
    /// Clonages laisses OUVERTS (nouveau passage au prochain demarrage) : un processus journalise est ignore ou a survecu au signal (F-47).
    public var pendingClones: [UUID] = []
    public init() {}
}

/// Nettoyage apres crash (architecture §6.5) : mecanisme PRINCIPAL de non-survie (les enfants survivent a la mort du service et de l'app).
///
/// Regles, revérifiées AU MOMENT DE L'ACTION (le journal est modifiable) :
/// - un clonage n'est traite que si l'instance proprietaire est MORTE (PID absent ou date de demarrage differente) ;
/// - signal (`SIGTERM` puis `SIGKILL` au groupe) seulement si le PID existe, que sa date de demarrage ET son executable correspondent au
///   journal, et qu'il est chef de son groupe ; sinon rien n'est signale (anti-reutilisation de PID) ;
/// - suppression seulement d'un dossier de la forme exacte `.hub-partial-<UUID>` (UUID = identifiant du clonage), directement sous un
///   parent qui passe `PathPolicy` (canonique, sans lien, racine autorisee, proprietaire), jamais un lien, via `unlinkat`.
public struct Reaper: Sendable {
    public let journal: CloneJournal
    public let policy: PathPolicy
    public let inspector: any ProcessInspecting
    public let grace: Duration

    public init(journal: CloneJournal, policy: PathPolicy, inspector: any ProcessInspecting = SystemProcessInspector(), grace: Duration = .seconds(2)) {
        self.journal = journal
        self.policy = policy
        self.inspector = inspector
        self.grace = grace
    }

    /// Traite tous les clonages ouverts du journal (demarrage d'une instance). `current` = l'instance qui appelle (jamais traitee).
    public func run(current: ProcessIdentity) async -> ReaperReport {
        var report = ReaperReport()
        for open in await journal.openClones() {
            await reap(open, current: current, report: &report)
        }
        return report
    }

    /// Traite UN clonage (signal `cancelClone` pour un clonage d'une instance precedente). `false` : le journal n'en a aucune trace.
    public func run(cloneID: UUID, current: ProcessIdentity) async -> (found: Bool, report: ReaperReport) {
        var report = ReaperReport()
        guard let open = await journal.openClones().first(where: { $0.cloneID == cloneID }) else { return (false, report) }
        await reap(open, current: current, report: &report)
        return (true, report)
    }

    private func reap(_ open: OpenClone, current: ProcessIdentity, report: inout ReaperReport) async {
        if isAlive(open.owner), open.owner != current {
            report.skippedLiveOwners.append(open.cloneID)
            return
        }
        if open.owner == current { report.skippedLiveOwners.append(open.cloneID); return }

        // Etat explicite d'un processus journalise qui n'a PAS ete traite : le clonage reste ouvert (nouveau passage au prochain demarrage).
        var unresolved: String?
        if let git = open.git {
            let liveStart = inspector.start(of: git.pid)
            if let liveStart, liveStart == git.start, inspector.isRunning(pid: git.pid) {
                if Self.processMatches(open: open, pid: git.pid, inspector: inspector) {
                    await GroupSignal.terminateGroup(leader: git.pid, grace: grace, inspector: inspector)
                    report.signaledProcesses.append(git.pid)
                    // Un processus qui survit au SIGKILL (ou dont la mort n'est pas observee) ne clot PAS le clonage.
                    if await !Self.waitUntilGone(git.pid, inspector: inspector) { unresolved = "survivor" }
                } else {
                    report.skippedMismatchedProcesses.append(git.pid)
                    unresolved = "mismatchedExecutable"
                }
            } else if let liveStart, liveStart != git.start {
                // Date de demarrage differente : le PID a ete reutilise, le processus journalise n'existe plus. Aucun signal.
                report.skippedMismatchedProcesses.append(git.pid)
            }
        }

        if let unresolved {
            report.pendingClones.append(open.cloneID)
            await journal.append(JournalRecord(kind: .reapPending, instance: current, cloneID: open.cloneID, parentPath: open.parentPath,
                                               partialName: open.partialName, outcome: unresolved))
            return
        }

        var cleaned = false
        if removePartial(open, report: &report) { cleaned = true }
        else { report.refusedPartials.append(open.cloneID) }
        // Si le dossier n'existe plus, ou a ete supprime : le clonage est clos. Sinon l'entree reste ouverte (nouvel essai au prochain demarrage).
        if cleaned {
            await journal.append(JournalRecord(kind: .cloneReaped, instance: current, cloneID: open.cloneID, parentPath: open.parentPath,
                                               partialName: open.partialName, outcome: "reaped"))
            report.reapedClones.append(open.cloneID)
        }
    }

    /// PID + date de demarrage concordent deja (garde principal). Reste l'executable :
    /// - chemin journalise ABSENT (fenetre entre le lancement et la fin de la journalisation) : le processus doit etre chef de son groupe ;
    /// - sinon comparaison par IDENTITE DE FICHIER (`executableMatches`), pas par chaine (F-47).
    static func processMatches(open: OpenClone, pid: Int32, inspector: any ProcessInspecting) -> Bool {
        guard open.gitExecutable != nil else { return inspector.processGroup(of: pid) == pid }
        return executableMatches(journaled: open.gitExecutable, current: inspector.executablePath(of: pid))
    }

    /// Attend (au plus ~2 s) que le processus ne soit plus vivant (un zombie n'est pas vivant).
    private static func waitUntilGone(_ pid: Int32, inspector: any ProcessInspecting) async -> Bool {
        let deadline = ContinuousClock.now + .seconds(2)
        while ContinuousClock.now < deadline {
            if !inspector.isRunning(pid: pid) { return true }
            try? await Task.sleep(for: .milliseconds(25))
        }
        return !inspector.isRunning(pid: pid)
    }

    /// Identite d'un fichier (peripherique + inode, sans suivre un lien final). `/usr/bin/git` est un shim MULTI-APPEL (hard links : meme
    /// inode que `/usr/bin/python3`, `/usr/bin/clang`...) : `proc_pidpath` peut renvoyer n'importe lequel de ces noms.
    struct FileIdentity: Hashable {
        let device: Int32
        let inode: UInt64
        init?(path: String) {
            var info = stat()
            guard lstat(path, &info) == 0 else { return nil }
            device = info.st_dev
            inode = info.st_ino
        }
    }

    /// Executables ADMISSIBLES AVANT l'`exec` vers le git des Outils : le shim (tout nom de lien, par identite de fichier) et `xcrun`
    /// (observe comme etape intermediaire du shim). Le journal peut porter l'un quelconque d'entre eux selon l'instant de la lecture.
    static let preExecPaths = [GitPolicy.productionExecutable, "/usr/bin/xcrun"]

    /// Executable du processus = celui du journal. Comparaison par IDENTITE DE FICHIER (st_dev/st_ino), pas par chaine : le shim
    /// `/usr/bin/git` se remplace par `exec` (meme PID, meme date de demarrage) par le git des outils de developpement, et le chemin lu
    /// pendant cette transition est instable (`/usr/bin/git`, autre nom de lien du shim, `/usr/bin/xcrun`). Un journal qui designe une
    /// etape d'avant l'`exec` reste donc valable pour le git des Outils (`isToolsGit`) ; tout autre executable est refuse (la date de
    /// demarrage reste le garde principal).
    static func executableMatches(journaled: String?, current: String?, preExec: [String] = preExecPaths) -> Bool {
        guard let journaled, let current else { return false }
        if journaled == current { return true }
        guard let journaledID = FileIdentity(path: journaled) else { return false }
        if let currentID = FileIdentity(path: current), currentID == journaledID { return true }
        guard isToolsGit(current) else { return false }
        return preExec.contains { path in path == journaled || FileIdentity(path: path) == journaledID }
    }

    /// Le git REEL des Outils apres l'`exec` du shim : `/Library/Developer/CommandLineTools/usr/bin/git` ou le git d'un Xcode installe sous
    /// `/Applications` (`/Applications/<nom>.app/Contents/Developer/usr/bin/git`). Pas de `..`, pas d'autre racine : un `git` place ailleurs
    /// (`/tmp`, dossier de l'utilisateur, Homebrew) n'est pas tolere. Un Xcode installe ailleurs n'est pas reconnu : le processus est alors
    /// IGNORE (jamais signale), cote sur.
    static func isToolsGit(_ path: String) -> Bool {
        let components = PathComponentRules.components(of: path)
        guard path.utf8.first == 0x2F, !components.contains(where: { $0.isEmpty || PathComponentRules.bytesEqual($0, "..") || PathComponentRules.bytesEqual($0, ".") }) else { return false }
        if PathComponentRules.bytesEqual(path, "/Library/Developer/CommandLineTools/usr/bin/git") { return true }
        let suffix = "/Contents/Developer/usr/bin/git"
        guard components.count == 7, PathComponentRules.bytesEqual(components[0], "Applications"), PathComponentRules.hasAppSuffix(components[1]),
              path.hasSuffix(suffix) else { return false }
        return true
    }

    private func isAlive(_ identity: ProcessIdentity) -> Bool {
        guard let start = inspector.start(of: identity.pid) else { return false }
        return start == identity.start
    }

    /// `true` si le dossier n'existe plus a la fin (supprime ou deja absent) ; `false` si la suppression est refusee ou a echoue.
    private func removePartial(_ open: OpenClone, report: inout ReaperReport) -> Bool {
        // Le nom doit etre EXACTEMENT `.hub-partial-<UUID>` ET porter l'identifiant du clonage du journal.
        guard let id = SafeFileSystem.cloneID(fromPartialName: open.partialName), id.rawValue == open.cloneID else { return false }
        guard let location = ProjectLocation(path: open.parentPath),
              let parent = try? policy.open(location, requireWritable: true) else { return false }
        guard SafeFileSystem.exists(open.partialName, in: parent) else { return true }
        // Un lien ou un fichier ordinaire portant ce nom n'est PAS un dossier de clonage : on ne touche a rien.
        guard SafeFileSystem.identity(of: open.partialName, in: parent) != nil else { return false }
        guard SafeFileSystem.removeTree(open.partialName, in: parent) else { return false }
        report.removedPartials.append(open.partialName)
        return true
    }
}
