import Foundation
import Security

// Transport XPC du contrat `ProjectHelper` (lot 4a-3). Principes (architecture §6.1) :
// - protocole `@objc` MINIMAL : une seule methode d'appel qui echange des `Data` (JSON versionne) ; pas de `NSSecureCoding` de classes ;
// - le jeton GitHub voyage comme argument `Data` SEPARE, jamais dans une requete `Codable` ;
// - aucun chemin d'executable, argument ni environnement (le type `WireCall` reprend exactement les 11 methodes du contrat) ;
// - taille maximale de message : 256 Kio dans les deux sens, decodage strict.

public enum HubXPC {
    /// Identifiant du service XPC embarque (`Contents/XPCServices/HubHelper.xpc`) ; c'est aussi son `CFBundleIdentifier`.
    public static let serviceIdentifier = "com.bricecourault.luinaharness.helper"
    /// Identifiant de signature attendu de l'application.
    public static let appIdentifier = "com.bricecourault.luinaharness"
    public static let maxMessageBytes = 256 * 1024
}

/// Appel de l'app vers le helper. Une seule methode : le type de l'appel est dans `WireRequest.call`.
@objc public protocol HubHelperXPCProtocol {
    /// `credential` : octets du jeton GitHub, SEULEMENT pour `startClone` ; jamais journalise.
    func perform(_ request: Data, credential: Data?, reply: @escaping @Sendable (Data) -> Void)
}

/// Evenements poussés du helper vers l'app (objet exporte par l'app sur la connexion).
@objc public protocol HubHelperEventSink {
    func deliver(_ event: Data)
}

public struct WireCloneRequest: Codable, Sendable, Hashable {
    public let id: CloneID
    public let repository: RepositoryReference
    public let parent: ProjectLocation
    public let folderName: FolderName

    public init(_ request: CloneRequest) {
        id = request.id
        repository = request.repository
        parent = request.parent
        folderName = request.folderName
    }
}

public enum WireCall: Codable, Sendable, Hashable {
    case handshake(HelperProtocolVersion)
    case gitAvailability
    case registerProject(ProjectRegistration)
    case startClone(WireCloneRequest)
    case cancelClone(CloneID)
    case observeClone(CloneID)
    case configuration
    case tightenConfiguration(HelperConfiguration)
    case requestWeakeningConfirmation(HelperConfiguration)
    case weakenConfiguration(HelperConfiguration, ConfirmationToken)
    case startAgent(AgentLaunchRequest)
}

public struct WireRequest: Codable, Sendable, Hashable {
    public let protocolVersion: HelperProtocolVersion
    public let call: WireCall
    public init(protocolVersion: HelperProtocolVersion = .current, call: WireCall) {
        self.protocolVersion = protocolVersion
        self.call = call
    }
}

public enum WireReply: Codable, Sendable, Hashable {
    case info(HelperInfo)
    case git(GitAvailability)
    case project(RegisteredProject)
    case configuration(HelperConfiguration)
    case token(ConfirmationToken)
    case receipt(AgentLaunchReceipt)
    case done
    case failure(HelperError)
}

public struct WireResponse: Codable, Sendable, Hashable {
    public let protocolVersion: HelperProtocolVersion
    public let reply: WireReply
    public init(protocolVersion: HelperProtocolVersion = .current, reply: WireReply) {
        self.protocolVersion = protocolVersion
        self.reply = reply
    }
}

public struct WireEvent: Codable, Sendable, Hashable {
    public let clone: CloneID
    public let event: CloneEvent
    public init(clone: CloneID, event: CloneEvent) {
        self.clone = clone
        self.event = event
    }
}

public enum WireCodec {
    /// Encodage JSON deterministe. Refuse (`nil`) un message depassant `HubXPC.maxMessageBytes`.
    public static func encode<T: Encodable>(_ value: T) -> Data? {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        guard let data = try? encoder.encode(value), data.count <= HubXPC.maxMessageBytes else { return nil }
        return data
    }

    /// Decodage strict : refuse un message trop gros ou mal forme (les champs inconnus sont ignores par `Codable`).
    public static func decode<T: Decodable>(_ type: T.Type, from data: Data) -> T? {
        guard data.count <= HubXPC.maxMessageBytes else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }
}

// MARK: - Exigence de signature (F-09, spike S6)

/// Exigences de code signing des deux extremites de la connexion XPC.
/// Forme validee au spike S6 : `identifier "<id>" and anchor apple generic and certificate leaf[subject.OU] = "<TEAM>"`.
/// L'identifiant SEUL ne suffit pas ; un client ad hoc est refuse. Le TEAM vient de la configuration de build (jamais ecrit dans les sources).
public enum SigningRequirement {
    /// Identifiant d'equipe Apple : 10 caracteres alphanumeriques majuscules.
    public static func isValidTeamIdentifier(_ team: String) -> Bool {
        team.utf8.count == 10 && team.utf8.allSatisfy { ($0 >= 0x30 && $0 <= 0x39) || ($0 >= 0x41 && $0 <= 0x5A) }
    }

    private static func isValidIdentifier(_ id: String) -> Bool {
        !id.isEmpty && id.utf8.count <= 155 && id.utf8.allSatisfy {
            ($0 >= 0x30 && $0 <= 0x39) || ($0 >= 0x41 && $0 <= 0x5A) || ($0 >= 0x61 && $0 <= 0x7A) || $0 == 0x2E || $0 == 0x2D
        }
    }

    /// `nil` si l'identifiant ou l'equipe sont mal formes : l'appelant REFUSE alors toute connexion (echec ferme).
    public static func requirement(identifier: String, team: String) -> String? {
        guard isValidIdentifier(identifier), isValidTeamIdentifier(team) else { return nil }
        return "identifier \"\(identifier)\" and anchor apple generic and certificate leaf[subject.OU] = \"\(team)\""
    }

    /// Une exigence mal formee provoque un abort au runtime de `NSXPCConnection` : elle est donc validee avant tout usage.
    public static func isWellFormed(_ requirement: String) -> Bool {
        var ref: SecRequirement?
        return SecRequirementCreateWithString(requirement as CFString, SecCSFlags(), &ref) == errSecSuccess && ref != nil
    }

    /// Equipe de signature de CE processus (nil si signature ad hoc ou absente).
    public static func ownTeamIdentifier() -> String? {
        var code: SecCode?
        guard SecCodeCopySelf(SecCSFlags(), &code) == errSecSuccess, let code else { return nil }
        var staticCode: SecStaticCode?
        guard SecCodeCopyStaticCode(code, SecCSFlags(), &staticCode) == errSecSuccess, let staticCode else { return nil }
        var info: CFDictionary?
        guard SecCodeCopySigningInformation(staticCode, SecCSFlags(rawValue: kSecCSSigningInformation), &info) == errSecSuccess,
              let dict = info as? [String: Any] else { return nil }
        return dict[kSecCodeInfoTeamIdentifier as String] as? String
    }

    /// Equipe a exiger : valeur de configuration de build (`HubTeamIdentifier` de l'Info.plist, issue de `DEVELOPMENT_TEAM`)
    /// ET egale a l'equipe de la signature de ce processus. Toute discordance, absence ou signature ad hoc = `nil` (echec ferme).
    public static func configuredTeam(bundle: Bundle = .main, ownTeam: @Sendable () -> String? = { ownTeamIdentifier() }) -> String? {
        guard let configured = bundle.object(forInfoDictionaryKey: "HubTeamIdentifier") as? String,
              isValidTeamIdentifier(configured), let own = ownTeam(), own == configured else { return nil }
        return configured
    }
}
