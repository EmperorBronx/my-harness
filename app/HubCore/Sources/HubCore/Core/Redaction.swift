import Foundation
import os
import HubShared

/// Une cle d'API. Son contenu n'est jamais expose : `description`, `debugDescription`, `dump`
/// et `Mirror` sont masques. Seul le module peut lire la valeur (`reveal()`), l'interface n'a que `last4`.
public struct APIKey: Sendable, Equatable, CustomStringConvertible, CustomDebugStringConvertible, CustomReflectable {
    private let value: String

    /// Retourne `nil` si la chaine (apres suppression des espaces) est vide ou contient des espaces/retours a la ligne internes.
    public init?(_ raw: String) {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.rangeOfCharacter(from: .whitespacesAndNewlines) == nil else { return nil }
        self.value = trimmed
    }

    package func reveal() -> String { value }

    /// Les 4 derniers caracteres : seule information destinee a l'interface.
    public var last4: String { String(value.suffix(4)) }

    public var description: String { "APIKey(redacted)" }
    public var debugDescription: String { "APIKey(redacted)" }
    public var customMirror: Mirror { Mirror(self, children: [], displayStyle: .struct) }
}

// `SecretScrubber` et `SecretStreamScrubber` vivent dans HubShared (le helper les utilise aussi, sans dependre de HubCore) ; alias conserves pour HubCore et l'app.
public typealias SecretScrubber = HubShared.SecretScrubber
public typealias SecretStreamScrubber = HubShared.SecretStreamScrubber

// MARK: - Journalisation

public enum HubLogLevel: Sendable { case debug, info, error }

/// Type d'erreur d'un fournisseur, FILTRE a la construction (texte non fiable) : seul un identifiant court fait de lettres ASCII et
/// de « _ » est repris (une cle, qui porte chiffres ou tirets, ne passe pas) ; sinon « unknown ». C'est le seul texte venu d'un
/// serveur qui puisse etre ecrit en clair dans le journal systeme.
public struct ProviderErrorType: Sendable, Hashable {
    public let name: String

    public static let unknown = ProviderErrorType(nil)

    public init(_ raw: String?) {
        guard let raw, (1...64).contains(raw.utf8.count), raw.allSatisfy({ $0.isASCII && ($0.isLetter || $0 == "_") }) else {
            name = "unknown"
            return
        }
        name = raw
    }
}

public protocol HubLogSink: Sendable {
    func write(_ level: HubLogLevel, category: String, message: String)
    /// Echec de la liste des modeles (donc du test d'une cle) : statut HTTP et type d'erreur filtre, RIEN d'autre.
    func writeModelsFailure(category: String, status: Int, type: ProviderErrorType)
}

public extension HubLogSink {
    func writeModelsFailure(category: String, status: Int, type: ProviderErrorType) {
        write(.error, category: category, message: "models failed status=\(status) type=\(type.name)")
    }
}

/// Journal `os.Logger`; les messages sont marques `private` (masques hors debug).
public struct OSLogSink: HubLogSink {
    private let logger: Logger
    public init(subsystem: String = "com.bricecourault.luinaharness") { logger = Logger(subsystem: subsystem, category: "HubCore") }
    public func write(_ level: HubLogLevel, category: String, message: String) {
        switch level {
        case .debug: logger.debug("[\(category, privacy: .public)] \(message, privacy: .private)")
        case .info: logger.info("[\(category, privacy: .public)] \(message, privacy: .private)")
        case .error: logger.error("[\(category, privacy: .public)] \(message, privacy: .private)")
        }
    }

    /// Seule ligne dont des valeurs sont publiques : un entier et un identifiant filtre. Le puits general reste prive.
    public func writeModelsFailure(category: String, status: Int, type: ProviderErrorType) {
        logger.error("[\(category, privacy: .public)] models failed status=\(status, privacy: .public) type=\(type.name, privacy: .public)")
    }
}

public struct NullLogSink: HubLogSink {
    public init() {}
    public func write(_ level: HubLogLevel, category: String, message: String) {}
}

/// Passe-plat qui nettoie **systematiquement** chaque message avant le puits (defense en profondeur).
public struct HubLogger: Sendable {
    private let sink: any HubLogSink
    private let category: String

    public init(sink: any HubLogSink = NullLogSink(), category: String) {
        self.sink = sink
        self.category = category
    }

    public func log(_ level: HubLogLevel, _ message: String, secrets: [String] = []) {
        sink.write(level, category: category, message: SecretScrubber.scrub(message, secrets: secrets))
    }

    /// Echec du test d'une cle. `secrets` : defense en profondeur, un « type » qui reprendrait un secret n'est pas ecrit.
    func logModelsFailure(status: Int, type: ProviderErrorType, secrets: [String]) {
        let safe = SecretScrubber.scrub(type.name, secrets: secrets) == type.name ? type : .unknown
        sink.writeModelsFailure(category: category, status: status, type: safe)
    }
}
