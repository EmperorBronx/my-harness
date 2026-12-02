import Foundation

/// Emplacement d'un dossier choisi par l'utilisateur : chemin absolu de DONNEES (jamais un executable).
/// Le helper le revalide (`PathPolicy`, realpath, proprietaire, identite) avant toute action.
public struct ProjectLocation: Sendable, Hashable, Codable {
    public let path: String
    public init?(path: String) {
        guard path.hasPrefix("/"), (2...4096).contains(path.utf8.count),
              !path.utf8.contains(0), !PathComponentRules.components(of: path).contains(where: { PathComponentRules.bytesEqual($0, "..") }) else { return nil }
        self.path = path
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let raw = try c.decode(String.self, forKey: .path)
        guard let l = ProjectLocation(path: raw) else {
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "invalid location"))
        }
        self = l
    }

    private enum CodingKeys: String, CodingKey { case path }
}

/// Nom de dossier valide (architecture §6.2) : 1 a 255 octets, sans `/`, `:`, ni caractere de controle, pas `.`/`..`.
/// Refuse aussi (F-33, F-34) : marques combinantes, caracteres de formatage et bidirectionnels, nom CACHE (commence par `.` : dont
/// l'espace de noms `.hub-partial-`) et suffixe `.app` (paquet applicatif). Cas assume : un depot nomme `.github` ou `outil.app` doit etre
/// clone sous un autre nom (`FolderName` explicite).
public struct FolderName: Sendable, Hashable, Codable {
    public let rawValue: String
    public init?(_ raw: String) {
        guard (1...255).contains(raw.utf8.count), !PathComponentRules.isHidden(raw), !PathComponentRules.hasAppSuffix(raw),
              !PathComponentRules.isSuspicious(raw), !raw.unicodeScalars.contains(where: { $0 == "/" || $0 == ":" })
        else { return nil }
        self.rawValue = raw
    }

    public init(from decoder: any Decoder) throws {
        let raw = try decoder.singleValueContainer().decode(String.self)
        guard let n = FolderName(raw) else {
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "invalid folder name"))
        }
        self = n
    }

    public func encode(to encoder: any Encoder) throws {
        var c = encoder.singleValueContainer()
        try c.encode(rawValue)
    }
}

/// Demande d'enregistrement. Ne doit etre emise qu'apres un choix de dossier par l'utilisateur (panneau systeme).
public struct ProjectRegistration: Sendable, Hashable, Codable {
    public let location: ProjectLocation
    public init(location: ProjectLocation) { self.location = location }
}

/// Projet connu du registre du helper. `repository` est calcule PAR LE HELPER (lecture de `.git/config`), pas declare par l'app.
public struct RegisteredProject: Sendable, Hashable, Codable {
    public let id: ProjectID
    public let folder: FolderIdentity
    public let repository: RepositoryReference?
    public init(id: ProjectID, folder: FolderIdentity, repository: RepositoryReference?) {
        self.id = id
        self.folder = folder
        self.repository = repository
    }
}

/// Consigne d'agent : UTF-8, 1 octet a 64 Kio (architecture §6.2). Transmise par stdin cote helper, jamais en argument.
public struct AgentPrompt: Sendable, Hashable, Codable {
    public static let maxBytes = 64 * 1024
    public let text: String
    public init?(_ text: String) {
        guard (1...Self.maxBytes).contains(text.utf8.count) else { return nil }
        self.text = text
    }

    public init(from decoder: any Decoder) throws {
        let raw = try decoder.singleValueContainer().decode(String.self)
        guard let p = AgentPrompt(raw) else {
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "invalid prompt"))
        }
        self = p
    }

    public func encode(to encoder: any Encoder) throws {
        var c = encoder.singleValueContainer()
        try c.encode(text)
    }
}
