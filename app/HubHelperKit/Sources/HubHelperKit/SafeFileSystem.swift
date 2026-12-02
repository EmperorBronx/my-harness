import Foundation
import Darwin
import Synchronization
import HubShared

/// Operations de fichiers relatives a un descripteur de dossier (`openat`, `unlinkat`, `renameatx_np`) : aucun chemin n'est
/// re-resolu, aucun lien symbolique n'est suivi (F-13, F-14).
public enum SafeFileSystem {
    public enum Failure: Error, Sendable, Hashable {
        case exists
        case notFound
        case unsupported
        case io(Int32)
    }

    /// Nom du dossier partiel d'un clonage : `.hub-partial-<UUID>` (architecture §4.3, F-13).
    public static func partialName(for id: CloneID) -> String { ".hub-partial-" + id.rawValue.uuidString }

    /// Reconnait EXACTEMENT la forme `.hub-partial-<UUID>` (majuscules, tirets) et rend l'identifiant.
    public static func cloneID(fromPartialName name: String) -> CloneID? {
        let prefix = ".hub-partial-"
        guard name.hasPrefix(prefix), name.utf8.count == prefix.utf8.count + 36 else { return nil }
        let raw = String(name.dropFirst(prefix.count))
        guard let uuid = UUID(uuidString: raw), uuid.uuidString == raw else { return nil }
        return CloneID(rawValue: uuid)
    }

    /// Existe-t-il quelque chose sous ce nom (lien symbolique compris, sans le suivre) ?
    public static func exists(_ name: String, in directory: DirectoryHandle) -> Bool {
        var info = stat()
        return fstatat(directory.fd, name, &info, AT_SYMLINK_NOFOLLOW) == 0
    }

    public static func identity(of name: String, in directory: DirectoryHandle) -> FolderIdentity? {
        var info = stat()
        guard fstatat(directory.fd, name, &info, AT_SYMLINK_NOFOLLOW) == 0, (info.st_mode & S_IFMT) == S_IFDIR else { return nil }
        return FolderIdentity(device: Int64(info.st_dev), inode: UInt64(info.st_ino))
    }

    /// Renomme `from` en `to` dans le MEME dossier, sans jamais ecraser (`RENAME_EXCL`, spike S7).
    public static func renameExclusive(_ from: String, to: String, in directory: DirectoryHandle) throws(Failure) {
        if renameatx_np(directory.fd, from, directory.fd, to, UInt32(RENAME_EXCL)) == 0 { return }
        switch errno {
        case EEXIST: throw .exists
        case ENOENT: throw .notFound
        case ENOTSUP, EINVAL:
            // Systeme de fichiers sans RENAME_EXCL : controle d'absence + `renameat` (fenetre residuelle documentee).
            if exists(to, in: directory) { throw .exists }
            if renameat(directory.fd, from, directory.fd, to) == 0 { return }
            throw .io(errno)
        default: throw .io(errno)
        }
    }

    /// Supprime `name` (dossier ou fichier) sous `directory`, recursivement, sans suivre de lien et sans changer de volume.
    /// Retourne `true` si plus rien n'existe sous ce nom. N'agit QUE sur `name` : l'appelant a deja verifie la forme du nom.
    @discardableResult
    public static func removeTree(_ name: String, in directory: DirectoryHandle) -> Bool {
        var info = stat()
        guard fstatat(directory.fd, name, &info, AT_SYMLINK_NOFOLLOW) == 0 else { return true }
        guard (info.st_mode & S_IFMT) == S_IFDIR else {
            return unlinkat(directory.fd, name, 0) == 0
        }
        let device = info.st_dev
        let child = openat(directory.fd, name, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
        guard child >= 0 else { return false }
        let clean = emptyDirectory(child, device: device)
        close(child)
        guard clean else { return false }
        return unlinkat(directory.fd, name, AT_REMOVEDIR) == 0
    }

    /// Vide le dossier ouvert `fd` (consomme un descripteur duplique pour `fdopendir`).
    private static func emptyDirectory(_ fd: Int32, device: dev_t) -> Bool {
        _ = fchmod(fd, 0o700)    // un dossier sans droit d'ecriture bloquerait la suppression de son contenu
        let dup = Darwin.dup(fd)
        guard dup >= 0, let stream = fdopendir(dup) else { if dup >= 0 { close(dup) }; return false }
        defer { closedir(stream) }
        var names: [String] = []
        while let entry = readdir(stream) {
            let name = withUnsafePointer(to: &entry.pointee.d_name) {
                $0.withMemoryRebound(to: CChar.self, capacity: Int(MAXNAMLEN) + 1) { String(cString: $0) }
            }
            if name != "." && name != ".." { names.append(name) }
        }
        var allGone = true
        for name in names {
            var info = stat()
            guard fstatat(fd, name, &info, AT_SYMLINK_NOFOLLOW) == 0 else { continue }
            if (info.st_mode & S_IFMT) == S_IFDIR {
                guard info.st_dev == device else { allGone = false; continue }   // ne traverse jamais un autre volume
                let sub = openat(fd, name, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
                guard sub >= 0 else { allGone = false; continue }
                let ok = emptyDirectory(sub, device: device)
                close(sub)
                if !ok || unlinkat(fd, name, AT_REMOVEDIR) != 0 { allGone = false }
            } else if unlinkat(fd, name, 0) != 0 {
                allGone = false
            }
        }
        return allGone
    }

    public enum ReadOutcome: Sendable, Equatable {
        case data(Data)
        /// Le fichier (ou un dossier du chemin) n'existe pas.
        case absent
        /// Present mais refuse : pas un fichier regulier (FIFO, peripherique, socket), lien symbolique, autre proprietaire, trop gros, illisible.
        case unsafe
    }

    /// Lit un petit fichier REGULIER relatif a `directory`, sans suivre de lien et SANS JAMAIS BLOQUER (F-31) : tous les `open` portent
    /// `O_NONBLOCK` (l'ouverture d'un FIFO en lecture seule sans ecrivain gelait l'acteur du helper), puis `fstat` sur le descripteur
    /// exige `S_ISREG`, le bon proprietaire (`owner`) et `st_size <= limit`. Un depot hostile ne peut donc ni geler ni leurrer la lecture.
    public static func readRegularFile(_ relativePath: [String], in directory: DirectoryHandle, limit: Int = 256 * 1024,
                                       owner: uid_t = getuid()) -> ReadOutcome {
        guard !relativePath.isEmpty else { return .absent }
        var current = Darwin.dup(directory.fd)
        guard current >= 0 else { return .unsafe }
        for component in relativePath.dropLast() {
            let next = openat(current, component, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC)
            let failure = errno
            close(current)
            guard next >= 0 else { return failure == ENOENT ? .absent : .unsafe }
            current = next
        }
        defer { close(current) }
        let file = openat(current, relativePath[relativePath.count - 1], O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC)
        guard file >= 0 else { return errno == ENOENT ? .absent : .unsafe }
        defer { close(file) }
        var info = stat()
        guard fstat(file, &info) == 0, (info.st_mode & S_IFMT) == S_IFREG, info.st_uid == owner, info.st_size <= limit else { return .unsafe }
        var data = Data()
        var buffer = [UInt8](repeating: 0, count: 16 * 1024)
        while true {
            let n = read(file, &buffer, buffer.count)
            if n < 0 { if errno == EINTR { continue }; return .unsafe }
            if n == 0 { break }
            data.append(contentsOf: buffer[0..<n])
            if data.count > limit { return .unsafe }
        }
        return .data(data)
    }

    /// Lit un fichier regulier designe par un CHEMIN (dossier prive du helper : `config.json`, `registry.json`). Memes garanties que
    /// `readRegularFile` : `O_NOFOLLOW | O_NONBLOCK`, `S_ISREG`, proprietaire, taille bornee. Le contenu reste NON FIABLE (modifiable par
    /// tout processus du meme utilisateur) : l'appelant le revalide.
    public static func readRegularFile(atPath path: String, limit: Int = 1024 * 1024, owner: uid_t = getuid()) -> ReadOutcome {
        let file = Darwin.open(path, O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC)
        guard file >= 0 else { return errno == ENOENT ? .absent : .unsafe }
        defer { close(file) }
        var info = stat()
        guard fstat(file, &info) == 0, (info.st_mode & S_IFMT) == S_IFREG, info.st_uid == owner, info.st_size <= limit else { return .unsafe }
        var data = Data()
        var buffer = [UInt8](repeating: 0, count: 16 * 1024)
        while true {
            let n = read(file, &buffer, buffer.count)
            if n < 0 { if errno == EINTR { continue }; return .unsafe }
            if n == 0 { break }
            data.append(contentsOf: buffer[0..<n])
            if data.count > limit { return .unsafe }
        }
        return .data(data)
    }

    /// Variante historique : `nil` si absent ou refuse.
    public static func readSmallFile(_ relativePath: [String], in directory: DirectoryHandle, limit: Int = 256 * 1024) -> Data? {
        if case .data(let data) = readRegularFile(relativePath, in: directory, limit: limit) { return data }
        return nil
    }
}

/// Analyse MINIMALE de `.git/config` : lue comme un fichier, jamais interpretee par `git` (un depot non fiable peut declencher des
/// commandes via sa configuration : `core.fsmonitor`, `core.sshCommand`, alias, filtres... F-05).
public enum GitConfigReader {
    public enum Result: Sendable, Equatable {
        /// Pas de depot GitHub lisible (configuration absente ou sans `origin` reconnu).
        case noRepository
        case repository(RepositoryReference)
        /// `.git/config` n'est pas un fichier regulier sain (FIFO, lien, autre proprietaire, trop gros) : le dossier est REFUSE (F-31).
        case unsafe
    }

    /// Lecture SYNCHRONE, jamais bloquante (voir `SafeFileSystem.readRegularFile`).
    public static func inspect(in directory: DirectoryHandle, owner: uid_t = getuid()) -> Result {
        switch SafeFileSystem.readRegularFile([".git", "config"], in: directory, owner: owner) {
        case .absent: return .noRepository
        case .unsafe: return .unsafe
        case .data(let data):
            guard let text = String(data: data, encoding: .utf8) else { return .noRepository }
            return origin(in: text).map { .repository($0) } ?? .noRepository
        }
    }

    /// Lecture HORS DE L'ACTEUR avec delai : un systeme de fichiers lent ou gele ne bloque pas le service (au pire, un fil est perdu et
    /// le dossier est refuse).
    public static func inspectOffActor(in directory: DirectoryHandle, timeout: Duration = .seconds(2)) async -> Result {
        await withCheckedContinuation { (continuation: CheckedContinuation<Result, Never>) in
            let once = OneShot(continuation)
            DispatchQueue.global(qos: .userInitiated).async { once.resume(inspect(in: directory)) }
            let seconds = Double(timeout.components.seconds) + Double(timeout.components.attoseconds) / 1e18
            DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + seconds) { once.resume(.unsafe) }
        }
    }

    /// URL de `[remote "origin"]` si elle designe un depot GitHub https sans identifiants ; sinon `nil`.
    public static func originRepository(in directory: DirectoryHandle) -> RepositoryReference? {
        if case .repository(let repository) = inspect(in: directory) { return repository }
        return nil
    }

    private static func origin(in text: String) -> RepositoryReference? {
        var inOrigin = false
        for rawLine in text.split(whereSeparator: \.isNewline) {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            if line.hasPrefix("[") {
                inOrigin = line.replacingOccurrences(of: " ", with: "").lowercased() == "[remote\"origin\"]"
                continue
            }
            guard inOrigin, line.lowercased().hasPrefix("url") else { continue }
            let parts = line.split(separator: "=", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }
            guard parts.count == 2, parts[0].lowercased() == "url" else { continue }
            return try? RepositoryReference.parse(parts[1])
        }
        return nil
    }
}

/// Reprise unique d'une continuation (le premier de la lecture et du delai gagne).
private final class OneShot<T: Sendable>: Sendable {
    private let continuation: Mutex<CheckedContinuation<T, Never>?>
    init(_ continuation: CheckedContinuation<T, Never>) { self.continuation = Mutex(continuation) }
    func resume(_ value: T) {
        let taken = continuation.withLock { c -> CheckedContinuation<T, Never>? in defer { c = nil }; return c }
        taken?.resume(returning: value)
    }
}
