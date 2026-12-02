import Foundation

/// Version du protocole. Majeure differente = incompatible (le helper refuse).
public struct HelperProtocolVersion: Sendable, Hashable, Codable, Comparable {
    public let major: Int
    public let minor: Int
    public init(major: Int, minor: Int) {
        self.major = major
        self.minor = minor
    }

    /// 1.1 : ajout de `CloneEvent.cleanup` (lot 4a-3). Meme majeure : un helper 1.0 reste compatible (aucun nettoyage confirme).
    public static let current = HelperProtocolVersion(major: 1, minor: 1)

    public func isCompatible(with other: HelperProtocolVersion) -> Bool { major == other.major }

    public static func < (l: Self, r: Self) -> Bool { (l.major, l.minor) < (r.major, r.minor) }
}

public struct HelperInfo: Sendable, Hashable, Codable {
    public let protocolVersion: HelperProtocolVersion
    public let helperBuild: Int
    public init(protocolVersion: HelperProtocolVersion, helperBuild: Int) {
        self.protocolVersion = protocolVersion
        self.helperBuild = helperBuild
    }
}

/// Etat des Outils en ligne de commande d'Apple (git). Precondition du clonage, pas une cause d'echec.
public enum GitAvailability: Sendable, Hashable, Codable { case available, commandLineToolsMissing }

/// Erreurs du helper. Valeurs associees : uniquement des entiers et des enumerations (jamais de texte libre,
/// jamais de texte git, jamais de chemin ni de secret).
public enum HelperError: Error, Sendable, Hashable, Codable {
    case unavailable, connectionLost, unauthorizedClient
    case incompatibleProtocol(helper: Int, app: Int)
    case gitUnavailable
    case invalidRequest
    case limitReached
    /// Un clonage est deja en cours : aucune seconde tache n'est creee.
    case busy
    case unknownProject
    case unknownClone
    case folderUnavailable
    case consentInvalid(ConsentRejection)
    /// Un affaiblissement exige une confirmation emise par le helper.
    case confirmationRequired
    case confirmationInvalid

    /// Code stable et sur (journal, interface).
    public var code: String {
        switch self {
        case .unavailable: "helper.unavailable"
        case .connectionLost: "helper.connectionLost"
        case .unauthorizedClient: "helper.unauthorizedClient"
        case .incompatibleProtocol(let h, let a): "helper.incompatibleProtocol.\(h).\(a)"
        case .gitUnavailable: "helper.gitUnavailable"
        case .invalidRequest: "helper.invalidRequest"
        case .limitReached: "helper.limitReached"
        case .busy: "helper.busy"
        case .unknownProject: "helper.unknownProject"
        case .unknownClone: "helper.unknownClone"
        case .folderUnavailable: "helper.folderUnavailable"
        case .consentInvalid(let r): "helper.consentInvalid.\(r)"
        case .confirmationRequired: "helper.confirmationRequired"
        case .confirmationInvalid: "helper.confirmationInvalid"
        }
    }
}

extension HelperError: CustomStringConvertible {
    public var description: String { code }
}
