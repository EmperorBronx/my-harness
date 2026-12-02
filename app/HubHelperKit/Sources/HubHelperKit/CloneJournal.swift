import Foundation
import Darwin
import HubShared

/// Entree du journal d'audit du helper (architecture §6.3). JAMAIS de jeton, de consigne, de sortie de git, ni de variable
/// d'environnement. Les chemins sont ceux du PARENT canonique et le nom du dossier partiel.
public struct JournalRecord: Sendable, Hashable, Codable {
    public enum Kind: String, Sendable, Codable {
        case instanceStarted
        case cloneStarted
        case gitSpawned
        case cloneEnded
        case cloneReaped
        /// Le Reaper n'a pas pu clore le clonage (processus journalise ignore ou survivant) : l'entree RESTE ouverte (F-47). Sans effet sur l'etat.
        case reapPending
    }

    public var time: Date
    public var kind: Kind
    /// Instance du helper qui ecrit (propriétaire des enfants lances).
    public var instance: ProcessIdentity
    public var cloneID: UUID?
    public var parentPath: String?
    public var partialName: String?
    public var git: ProcessIdentity?
    public var gitExecutable: String?
    /// Code court de l'issue (`completed`, `failed.network`, `cancelled`...) : pas de texte de git.
    public var outcome: String?

    public init(kind: Kind, instance: ProcessIdentity, time: Date = Date(), cloneID: UUID? = nil, parentPath: String? = nil,
                partialName: String? = nil, git: ProcessIdentity? = nil, gitExecutable: String? = nil, outcome: String? = nil) {
        self.time = time
        self.kind = kind
        self.instance = instance
        self.cloneID = cloneID
        self.parentPath = parentPath
        self.partialName = partialName
        self.git = git
        self.gitExecutable = gitExecutable
        self.outcome = outcome
    }
}

/// Clonage dont le journal n'a pas la fin : candidat au Reaper.
public struct OpenClone: Sendable, Hashable {
    public let cloneID: UUID
    public let owner: ProcessIdentity
    public let parentPath: String
    public let partialName: String
    public let git: ProcessIdentity?
    public let gitExecutable: String?
}

/// Journal JSONL : dossier 0700, fichier 0600, rotation par taille (1 Mio x 5). Partage entre les instances du service (§3.7) :
/// chaque entree porte l'instance proprietaire. Le journal est un fichier MODIFIABLE par l'utilisateur : il ne pilote jamais seul
/// une suppression ou un signal (le Reaper revalide tout au moment de l'action).
public actor CloneJournal {
    public static let maxFileBytes = 1 << 20
    public static let rotations = 5

    private let directory: URL
    private var file: URL { directory.appending(path: "journal.jsonl") }

    public init(directory: URL) throws {
        self.directory = directory
        try Self.createPrivateDirectory(directory)
    }

    static func createPrivateDirectory(_ url: URL) throws {
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        // `createDirectory` ne corrige pas les droits d'un dossier existant.
        chmod(url.path, 0o700)
    }

    public func append(_ record: JournalRecord) {
        rotateIfNeeded()
        guard var line = try? Self.encoder.encode(record) else { return }
        line.append(0x0A)
        let fd = open(file.path, O_WRONLY | O_APPEND | O_CREAT | O_NOFOLLOW | O_CLOEXEC, 0o600)
        guard fd >= 0 else { return }
        defer { close(fd) }
        fchmod(fd, 0o600)
        line.withUnsafeBytes { raw in _ = write(fd, raw.baseAddress, raw.count) }
    }

    /// Toutes les entrees lisibles, de la plus ancienne a la plus recente (lignes illisibles ignorees).
    public func records() -> [JournalRecord] {
        var all: [JournalRecord] = []
        let names = (1...Self.rotations).reversed().map { "journal.jsonl.\($0)" } + ["journal.jsonl"]
        for name in names {
            let url = directory.appending(path: name)
            guard let data = try? Data(contentsOf: url, options: [.uncached]), data.count <= 8 * Self.maxFileBytes else { continue }
            for line in data.split(separator: 0x0A) {
                if let record = try? Self.decoder.decode(JournalRecord.self, from: Data(line)) { all.append(record) }
            }
        }
        return all
    }

    /// Clonages commences et jamais termines ni nettoyes.
    public func openClones() -> [OpenClone] {
        var open: [UUID: OpenClone] = [:]
        for record in records() {
            guard let id = record.cloneID else { continue }
            switch record.kind {
            case .cloneStarted:
                guard let parent = record.parentPath, let name = record.partialName else { continue }
                open[id] = OpenClone(cloneID: id, owner: record.instance, parentPath: parent, partialName: name, git: nil, gitExecutable: nil)
            case .gitSpawned:
                guard let existing = open[id] else { continue }
                open[id] = OpenClone(cloneID: id, owner: existing.owner, parentPath: existing.parentPath, partialName: existing.partialName,
                                     git: record.git ?? existing.git, gitExecutable: record.gitExecutable ?? existing.gitExecutable)
            case .cloneEnded, .cloneReaped:
                open[id] = nil
            case .instanceStarted, .reapPending:
                break
            }
        }
        return open.values.sorted { $0.cloneID.uuidString < $1.cloneID.uuidString }
    }

    private func rotateIfNeeded() {
        var info = stat()
        guard stat(file.path, &info) == 0, info.st_size >= Self.maxFileBytes else { return }
        let fm = FileManager.default
        try? fm.removeItem(at: directory.appending(path: "journal.jsonl.\(Self.rotations)"))
        for index in stride(from: Self.rotations - 1, through: 1, by: -1) {
            try? fm.moveItem(at: directory.appending(path: "journal.jsonl.\(index)"), to: directory.appending(path: "journal.jsonl.\(index + 1)"))
        }
        try? fm.moveItem(at: file, to: directory.appending(path: "journal.jsonl.1"))
    }

    private static var encoder: JSONEncoder {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .secondsSince1970
        e.outputFormatting = [.sortedKeys]
        return e
    }
    private static var decoder: JSONDecoder {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .secondsSince1970
        return d
    }
}
