import Foundation
import Darwin
import HubShared

/// Registre de projets du helper (F-07 : les lancements designent un `ProjectID`, jamais un chemin libre).
///
/// IDEMPOTENT par identite de dossier : enregistrer deux fois le meme dossier (meme `st_dev`/`st_ino`) renvoie le MEME `ProjectID` et
/// ne cree pas de seconde entree ; un deplacement du meme dossier met a jour son chemin. Un dossier sans depot GitHub lisible n'est PAS
/// stocke (inspection seulement) : le registre ne grossit donc pas a chaque verification. Persiste dans un fichier 0600 revalide a
/// la lecture (le fichier est modifiable par l'utilisateur : il ne sert qu'a garder des identifiants stables).
public actor ProjectRegistry {
    struct Entry: Codable, Sendable, Hashable {
        var id: ProjectID
        var path: String
        var folder: FolderIdentity
        var repository: RepositoryReference
    }

    public static let maxEntries = 512
    private var entries: [Entry]
    private let file: URL?

    public init(file: URL?) {
        self.file = file
        if let file, case .data(let data) = SafeFileSystem.readRegularFile(atPath: file.path),
           let decoded = try? JSONDecoder().decode([Entry].self, from: data) {
            var seen = Set<ProjectID>()
            entries = Array(decoded.filter { seen.insert($0.id).inserted }.prefix(Self.maxEntries))
        } else {
            entries = []
        }
    }

    public var count: Int { entries.count }

    /// Enregistre (ou retrouve) le dossier ouvert. `repository` est calcule PAR LE HELPER (lecture de `.git/config`).
    public func register(_ handle: DirectoryHandle, repository: RepositoryReference?) -> RegisteredProject {
        guard let repository else {
            return RegisteredProject(id: ProjectID(), folder: handle.identity, repository: nil)
        }
        if let index = entries.firstIndex(where: { $0.folder == handle.identity }) {
            entries[index].path = handle.path
            entries[index].repository = repository
            persist()
            return RegisteredProject(id: entries[index].id, folder: handle.identity, repository: repository)
        }
        // Un autre dossier occupe desormais ce chemin : l'ancienne entree est perimee.
        entries.removeAll { $0.path == handle.path }
        if entries.count >= Self.maxEntries { entries.removeFirst() }
        let entry = Entry(id: ProjectID(), path: handle.path, folder: handle.identity, repository: repository)
        entries.append(entry)
        persist()
        return RegisteredProject(id: entry.id, folder: handle.identity, repository: repository)
    }

    /// Projet VERIFIE (F-30) : `registry.json` est modifiable par tout processus du meme utilisateur, il ne sert donc a aucune decision de
    /// securite sans controle. Le chemin est ROUVERT par la politique, l'identite du dossier (`st_dev`/`st_ino`) doit etre celle du registre
    /// et l'origine est RELUE dans `.git/config` (jamais celle du fichier). Sinon `nil` : le projet n'existe pas.
    /// Limite : un fichier remanie de bout en bout (chemin ET identite d'un AUTRE dossier valide) reste indecelable sans secret ; le
    /// consentement emis par le helper (F-29, avant 4b-2) la ferme.
    public func verifiedProject(_ id: ProjectID, policy: PathPolicy) async -> RegisteredProject? {
        guard let entry = entries.first(where: { $0.id == id }), let location = ProjectLocation(path: entry.path),
              let handle = try? policy.open(location), handle.identity == entry.folder,
              (try? policy.requireGitDirectory(in: handle)) != nil,
              case .repository(let origin) = await GitConfigReader.inspectOffActor(in: handle) else { return nil }
        return RegisteredProject(id: entry.id, folder: handle.identity, repository: origin)
    }

    private func persist() {
        guard let file else { return }
        guard let data = try? JSONEncoder().encode(entries) else { return }
        let temporary = file.deletingLastPathComponent().appending(path: ".registry-\(UUID().uuidString).tmp")
        let fd = open(temporary.path, O_WRONLY | O_CREAT | O_EXCL | O_CLOEXEC, 0o600)
        guard fd >= 0 else { return }
        let ok = data.withUnsafeBytes { write(fd, $0.baseAddress, $0.count) == $0.count }
        close(fd)
        if ok { rename(temporary.path, file.path) } else { unlink(temporary.path) }
    }
}
