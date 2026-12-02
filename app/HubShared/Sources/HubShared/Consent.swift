import Foundation

/// Hachage SHA-256 hexadecimal (64 caracteres minuscules) du texte de consentement affiche a l'utilisateur.
public struct ConsentTextHash: Sendable, Hashable, Codable, CustomStringConvertible {
    public let hex: String

    public init?(hex: String) {
        guard hex.utf8.count == 64,
              hex.utf8.allSatisfy({ ($0 >= 0x30 && $0 <= 0x39) || ($0 >= 0x61 && $0 <= 0x66) }) else { return nil }
        self.hex = hex
    }

    public var description: String { hex }

    public init(from decoder: any Decoder) throws {
        let raw = try decoder.singleValueContainer().decode(String.self)
        guard let h = ConsentTextHash(hex: raw) else {
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "invalid consent hash"))
        }
        self = h
    }

    public func encode(to encoder: any Encoder) throws {
        var c = encoder.singleValueContainer()
        try c.encode(hex)
    }
}

/// Preuve du consentement par projet (F-01). Accompagne TOUTE demande de lancement d'agent. Le stockage
/// (`ProjectConsent`) est fait ailleurs (lot 4a-1) ; ici, seulement le contrat et la validation cote helper.
public struct ConsentProof: Sendable, Hashable, Codable {
    public let textVersion: Int
    public let textHash: ConsentTextHash
    public let folder: FolderIdentity
    public let repoKey: RepositoryKey

    public init(textVersion: Int, textHash: ConsentTextHash, folder: FolderIdentity, repoKey: RepositoryKey) {
        self.textVersion = textVersion
        self.textHash = textHash
        self.folder = folder
        self.repoKey = repoKey
    }
}

public enum ConsentRejection: Sendable, Hashable, Codable {
    case malformed
    case outdatedTextVersion
    case textHashMismatch
    case folderMismatch
    case repositoryMismatch
}

/// Politique connue du helper : version et hachage du texte en vigueur. Fournie au helper par sa propre
/// configuration signee, pas par l'app.
public struct ConsentPolicy: Sendable, Hashable {
    public let currentTextVersion: Int
    public let currentTextHash: ConsentTextHash

    public init(currentTextVersion: Int, currentTextHash: ConsentTextHash) {
        self.currentTextVersion = currentTextVersion
        self.currentTextHash = currentTextHash
    }

    /// `nil` = preuve valide pour ce projet. Sinon, la raison (code sur, sans texte libre).
    public func rejection(for proof: ConsentProof, project: RegisteredProject) -> ConsentRejection? {
        guard proof.textVersion >= 1 else { return .malformed }
        guard proof.textVersion == currentTextVersion else { return .outdatedTextVersion }
        guard proof.textHash == currentTextHash else { return .textHashMismatch }
        guard proof.folder == project.folder else { return .folderMismatch }
        guard let repo = project.repository, proof.repoKey == repo.key else { return .repositoryMismatch }
        return nil
    }
}
