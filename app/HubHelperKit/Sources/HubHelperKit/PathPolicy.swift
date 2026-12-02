import Foundation
import Darwin
import HubShared

/// Refus typé d'un chemin (code stable pour le journal ; jamais de chemin ni de texte libre dans l'erreur renvoyee a l'app :
/// elle recoit `HelperError.folderUnavailable`).
public enum PathRejection: Error, Sendable, Hashable {
    case notCanonical        // double `/`, `.` ou `..`, ou realpath different du chemin recu
    case symlink             // un composant est un lien symbolique
    case notFound
    case notDirectory
    case notOwnedByUser
    case outsideAllowedRoots
    case denied              // dossier sensible (Library, .ssh, systeme...)
    case mountPoint          // racine d'un volume
    case notWritable
    case notGitRepository
    case io(Int32)

    public var code: String {
        switch self {
        case .notCanonical: "path.notCanonical"
        case .symlink: "path.symlink"
        case .notFound: "path.notFound"
        case .notDirectory: "path.notDirectory"
        case .notOwnedByUser: "path.notOwned"
        case .outsideAllowedRoots: "path.outsideAllowedRoots"
        case .denied: "path.denied"
        case .mountPoint: "path.mountPoint"
        case .notWritable: "path.notWritable"
        case .notGitRepository: "path.notGitRepository"
        case .io(let e): "path.io.\(e)"
        }
    }
}

/// Dossier ouvert et valide : le descripteur est la SEULE reference fiable (aucun chemin n'est re-resolu apres la validation :
/// creation, renommage et lancement se font relativement a ce descripteur, F-14).
public final class DirectoryHandle: Sendable {
    public let fd: Int32
    public let path: String
    public let identity: FolderIdentity

    init(fd: Int32, path: String, identity: FolderIdentity) {
        self.fd = fd
        self.path = path
        self.identity = identity
    }

    deinit { close(fd) }

    /// Chemin d'un enfant direct (pour l'affichage et le journal ; jamais pour une operation).
    public func childPath(_ name: String) -> String { path == "/" ? "/" + name : path + "/" + name }
}

/// Politique de chemins du helper (architecture §3.6 point 3, §6.2, F-14).
/// - chemin CANONIQUE exigé tel quel (realpath identique, ni `..` ni `//`) ;
/// - ouverture composant par composant avec `O_NOFOLLOW` : un lien symbolique, a n'importe quel niveau, est refuse ;
/// - dossier appartenant a l'utilisateur, sous une racine autorisee (dossier personnel, volumes montes), jamais la racine d'un volume ;
/// - liste de refus : `~/Library`, `~/.ssh`, `~/.gnupg`, `~/.aws`, `~/.config`, `~/.claude`, dossiers systeme ;
/// - logique RESTRICTIVE en plus de la liste (F-34) : tout composant cache (`.x`) sous la racine, tout `.app`, `Applications`/`bin`/`Library`
///   du dossier personnel ; comparaisons par OCTETS UTF-8 et rejet des marques combinantes / formatage / bidi (F-33).
public struct PathPolicy: Sendable {
    public let userID: uid_t
    public let home: String
    public let allowedRoots: [String]
    public let deniedPrefixes: [String]

    public init(userID: uid_t, home: String, allowedRoots: [String], deniedPrefixes: [String]) {
        self.userID = userID
        self.home = home
        self.allowedRoots = allowedRoots
        self.deniedPrefixes = deniedPrefixes
    }

    /// Politique de production : racines = dossier personnel REEL (`getpwuid`), `/Volumes`, `/Users/Shared`.
    public static func production() -> PathPolicy {
        let uid = getuid()
        var home = NSHomeDirectory()
        if let entry = getpwuid(uid), let dir = entry.pointee.pw_dir { home = String(cString: dir) }
        let canonicalHome = Self.canonical(home) ?? home
        let relativeDenied = ["Library", ".ssh", ".gnupg", ".aws", ".config", ".claude", ".local", ".Trash", ".docker", ".kube", ".npm", ".cache", "Applications", "bin"]
        let system = ["/System", "/Library", "/usr", "/bin", "/sbin", "/etc", "/private/etc", "/var/root", "/Applications", "/opt", "/cores"]
        return PathPolicy(
            userID: uid, home: canonicalHome, allowedRoots: [canonicalHome, "/Volumes", "/Users/Shared"],
            deniedPrefixes: system + relativeDenied.map { canonicalHome + "/" + $0 })
    }

    /// Logique RESTRICTIVE sur les composants situes sous la racine autorisee (F-33, F-34), independante de la liste de refus :
    /// refuse tout composant cache (commence par `.`), tout paquet `.app`, tout composant a marques combinantes / formatage / bidi, et
    /// `Applications`, `bin`, `Library` au premier niveau du dossier personnel. Restent autorisees les racines usuelles (Documents, Desktop,
    /// Developer, tout autre dossier non cache) et les volumes externes (`/Volumes/...`).
    static func isRestricted(components relative: [String], underHome: Bool) -> Bool {
        for component in relative {
            if PathComponentRules.isHidden(component) || PathComponentRules.hasAppSuffix(component) || PathComponentRules.isSuspicious(component) { return true }
        }
        if underHome, let first = relative.first {
            let lowered = String(decoding: first.utf8.map { ($0 >= 0x41 && $0 <= 0x5A) ? $0 | 0x20 : $0 }, as: UTF8.self)
            if ["applications", "bin", "library"].contains(where: { PathComponentRules.bytesEqual($0, lowered) }) { return true }
        }
        return false
    }

    static func canonical(_ path: String) -> String? {
        guard let resolved = realpath(path, nil) else { return nil }
        defer { free(resolved) }
        return String(cString: resolved)
    }

    // MARK: Validation

    /// Ouvre un dossier existant apres validation. `requireWritable` : pour le dossier PARENT d'un clonage.
    public func open(_ location: ProjectLocation, requireWritable: Bool = false) throws(PathRejection) -> DirectoryHandle {
        let path = location.path
        let components = PathComponentRules.components(of: path)
        guard !PathComponentRules.bytesEqual(path, "/") else { throw .mountPoint }
        // Canonique : aucun composant vide (`//`, `/` final), `.` ou `..` (comparaison par OCTETS, F-33).
        guard !components.contains(where: { $0.isEmpty || PathComponentRules.bytesEqual($0, ".") || PathComponentRules.bytesEqual($0, "..") })
        else { throw .notCanonical }
        guard !deniedPrefixes.contains(where: { PathComponentRules.isPath(path, equalToOrUnder: $0) }) else { throw .denied }
        guard let root = allowedRoots.filter({ PathComponentRules.isPath(path, equalToOrUnder: $0) && !PathComponentRules.bytesEqual(path, $0) })
            .max(by: { $0.utf8.count < $1.utf8.count }) else { throw .outsideAllowedRoots }
        guard !Self.isRestricted(components: Array(components.dropFirst(PathComponentRules.components(of: root).count)),
                                 underHome: PathComponentRules.bytesEqual(root, home)) else { throw .denied }
        guard let canonicalPath = Self.canonical(path) else { throw errno == ENOENT ? .notFound : .io(errno) }
        guard canonicalPath == path else {
            // Si realpath differe, un lien symbolique est la cause la plus probable : on le distingue pour le journal.
            throw Self.firstSymlink(components: components) ? .symlink : .notCanonical
        }

        var current = Darwin.open("/", O_RDONLY | O_DIRECTORY | O_CLOEXEC)
        guard current >= 0 else { throw .io(errno) }
        var parentDevice: dev_t = 0
        var info = stat()
        _ = fstat(current, &info)
        parentDevice = info.st_dev
        var isMountPoint = false
        for (index, component) in components.enumerated() {
            let next = openat(current, component, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
            let failure = errno
            if next < 0 {
                close(current)
                if failure == ENOENT { throw .notFound }
                if failure == ENOTDIR || failure == ELOOP {
                    // `current` est ferme : la nature du composant refuse est retrouvee par `lstat` (journal seulement).
                    let full = "/" + components[0...index].joined(separator: "/")
                    var link = stat()
                    if lstat(full, &link) == 0, (link.st_mode & S_IFMT) == S_IFLNK { throw .symlink }
                    throw .notDirectory
                }
                if failure == EACCES || failure == EPERM { throw .notWritable }
                throw .io(failure)
            }
            var nextInfo = stat()
            if fstat(next, &nextInfo) == 0, index == components.count - 1 { isMountPoint = nextInfo.st_dev != parentDevice }
            if fstat(next, &nextInfo) == 0 { parentDevice = nextInfo.st_dev }
            close(current)
            current = next
        }
        // `current` : descripteur du dossier final (proprietaire par `fstat`, jamais par un chemin).
        var final = stat()
        guard fstat(current, &final) == 0 else { close(current); throw .io(errno) }
        // Les volumes d'un meme groupe APFS partagent le meme `st_dev` : le point de montage se reconnait aussi a son nom.
        var filesystem = statfs()
        if fstatfs(current, &filesystem) == 0 {
            let mountedOn = withUnsafePointer(to: &filesystem.f_mntonname) {
                $0.withMemoryRebound(to: CChar.self, capacity: Int(MAXPATHLEN)) { String(cString: $0) }
            }
            if mountedOn == path { isMountPoint = true }
        }
        guard (final.st_mode & S_IFMT) == S_IFDIR else { close(current); throw .notDirectory }
        guard final.st_uid == userID else { close(current); throw .notOwnedByUser }
        guard !isMountPoint else { close(current); throw .mountPoint }
        if requireWritable, faccessat(current, ".", W_OK | X_OK, 0) != 0 { close(current); throw .notWritable }
        return DirectoryHandle(fd: current, path: path, identity: FolderIdentity(device: Int64(final.st_dev), inode: UInt64(final.st_ino)))
    }

    private static func firstSymlink(components: [String]) -> Bool {
        var prefix = ""
        for component in components {
            prefix += "/" + component
            var info = stat()
            if lstat(prefix, &info) == 0, (info.st_mode & S_IFMT) == S_IFLNK { return true }
        }
        return false
    }

    /// Dossier de depot : `.git` DOIT etre un repertoire reel (pas un lien, pas un fichier `gitdir:` : refuse, il pourrait designer
    /// un dossier hors du projet).
    public func requireGitDirectory(in handle: DirectoryHandle) throws(PathRejection) {
        let git = openat(handle.fd, ".git", O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
        guard git >= 0 else { throw errno == ENOENT ? .notGitRepository : (errno == ENOTDIR || errno == ELOOP ? .notGitRepository : .io(errno)) }
        close(git)
    }
}
