import Foundation

/// Identifiant d'un projet, attribue par le helper a l'enregistrement. Le helper identifie un projet par cet
/// identifiant, jamais par un chemin libre fourni a chaque appel (F-07).
public struct ProjectID: Sendable, Hashable, Codable {
    public let rawValue: UUID
    public init(rawValue: UUID = UUID()) { self.rawValue = rawValue }
}

public struct CloneID: Sendable, Hashable, Codable {
    public let rawValue: UUID
    public init(rawValue: UUID = UUID()) { self.rawValue = rawValue }
}

public struct AgentRunID: Sendable, Hashable, Codable {
    public let rawValue: UUID
    public init(rawValue: UUID = UUID()) { self.rawValue = rawValue }
}

/// Identite d'un dossier au sens du systeme de fichiers (`st_dev`, `st_ino`) : anti-substitution (TOCTOU).
public struct FolderIdentity: Sendable, Hashable, Codable {
    public let device: Int64
    public let inode: UInt64
    public init(device: Int64, inode: UInt64) {
        self.device = device
        self.inode = inode
    }
}
