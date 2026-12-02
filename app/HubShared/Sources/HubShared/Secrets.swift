import Foundation
import Synchronization

/// Jeton GitHub transmis comme OCTETS (pas `String`). Calque sur `APIKey` : `description`, `debugDescription`,
/// `dump` et `Mirror` sont masques. VOLONTAIREMENT ni `Codable` ni `Equatable` : il ne peut pas finir dans un
/// `Codable` journalise ; le transport XPC l'envoie comme argument `Data` separe, jamais dans un objet de requete.
///
/// Classe finale a stockage unique : `zeroize()` efface la memoire pour tous les detenteurs de la reference.
/// Limite : la `Data` d'origine fournie a `init` et les copies faites par l'appelant ne sont pas effacees par ce type.
public final class GitHubCredential: Sendable, CustomStringConvertible, CustomDebugStringConvertible, CustomReflectable {
    private let storage: Mutex<[UInt8]>

    public static let maxLength = 4096

    /// `nil` si vide, trop long, ou contenant autre chose que de l'ASCII imprimable sans espace.
    public init?(bytes: Data) {
        guard !bytes.isEmpty, bytes.count <= Self.maxLength,
              bytes.allSatisfy({ $0 > 0x20 && $0 < 0x7F }) else { return nil }
        self.storage = Mutex(Array(bytes))
    }

    deinit { zeroize() }

    /// Lecture des octets, RESERVEE aux consommateurs du contrat (HubCore : Trousseau et requete de test ; adaptateur XPC ; helper).
    /// `public` parce que HubCore est un autre paquet (`package` ne traverse pas les paquets) ; aucune interface ne doit l'appeler.
    /// Les octets ne doivent pas etre copies plus longtemps que necessaire ; toute copie faite par l'appelant est a sa charge.
    public func withBytes<R: Sendable>(_ body: (UnsafeRawBufferPointer) throws -> R) rethrows -> R {
        try storage.withLock { bytes in
            try bytes.withUnsafeBytes { try body($0) }
        }
    }

    /// Ecrase la memoire puis vide le stockage. Idempotent.
    public func zeroize() {
        storage.withLock { bytes in
            bytes.withUnsafeMutableBytes { raw in
                if let base = raw.baseAddress, raw.count > 0 { _ = memset_s(base, raw.count, 0, raw.count) }
            }
            bytes.removeAll()
        }
    }

    public var isZeroized: Bool { storage.withLock { $0.isEmpty } }

    /// Les 4 derniers caracteres (jamais plus), seul extrait destine a un affichage. Vide une fois efface.
    public var last4: String { storage.withLock { String(decoding: $0.suffix(4), as: UTF8.self) } }

    public var description: String { "GitHubCredential(redacted)" }
    public var debugDescription: String { "GitHubCredential(redacted)" }
    public var customMirror: Mirror { Mirror(self, children: [], displayStyle: .class) }
}

/// Jeton opaque de confirmation EMIS PAR LE HELPER (hors de portee de l'app qui ne peut que le relayer).
/// Lie a un changement precis de configuration et a usage unique cote helper. Valeur masquee comme un secret.
public struct ConfirmationToken: Sendable, Hashable, Codable, CustomStringConvertible, CustomDebugStringConvertible, CustomReflectable {
    public static let minimumLength = 16
    public let rawValue: Data

    /// Le helper emet des jetons d'au moins 16 octets aleatoires ; un jeton plus court est refuse.
    public init?(rawValue: Data) {
        guard rawValue.count >= Self.minimumLength, rawValue.count <= 256 else { return nil }
        self.rawValue = rawValue
    }

    public init(from decoder: any Decoder) throws {
        let data = try decoder.singleValueContainer().decode(Data.self)
        guard let token = ConfirmationToken(rawValue: data) else {
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "invalid confirmation token"))
        }
        self = token
    }

    public func encode(to encoder: any Encoder) throws {
        var c = encoder.singleValueContainer()
        try c.encode(rawValue)
    }

    public var description: String { "ConfirmationToken(redacted)" }
    public var debugDescription: String { "ConfirmationToken(redacted)" }
    public var customMirror: Mirror { Mirror(self, children: [], displayStyle: .struct) }
}
