import Foundation

/// Motifs de refus d'une adresse de depot. Aucune valeur associee : l'entree (qui peut contenir des identifiants) n'est JAMAIS
/// recopiee dans une erreur, un message ou un journal.
public enum RepositoryReferenceError: Error, Sendable, Hashable {
    case empty
    case tooLong
    /// Caractere de controle ou de formatage invisible (retour a la ligne, NUL, espace de largeur nulle...).
    case controlCharacters
    /// Espace, caractere non ASCII, `\`, `%`, `?` ou `#`.
    case invalidCharacters
    /// Commence par `-` : serait lu comme une option par `git`.
    case optionInjection
    /// Autre schema que `https` (`http`, `ssh`, `git`, `file`, `ext::`, forme `git@hote:chemin`...).
    case unsupportedScheme
    /// `utilisateur:motdepasse@` ou `jeton@` dans l'adresse.
    case embeddedCredentials
    /// [HYPOTHESE du lot 4a-1 : GitHub seulement] hote autre que `github.com` (ou avec un port).
    case unsupportedHost
    /// `.` ou `..` dans le chemin.
    case pathTraversal
    /// Le chemin n'est pas exactement `/proprietaire/depot`.
    case invalidPath
    case invalidOwner
    case invalidName
    case notRepositoryURL
}

extension RepositoryReferenceError: LocalizedError {
    public var errorDescription: String? {
        switch self {
        case .embeddedCredentials:
            String(localized: "Cette adresse contient des identifiants. Retirez-les : le jeton GitHub se configure dans les Réglages.", bundle: .module)
        case .unsupportedHost, .unsupportedScheme, .notRepositoryURL:
            String(localized: "Cette adresse ne ressemble pas à un dépôt GitHub. Exemple : https://github.com/propriétaire/dépôt", bundle: .module)
        case .empty, .tooLong, .controlCharacters, .invalidCharacters, .optionInjection, .pathTraversal, .invalidPath, .invalidOwner, .invalidName:
            String(localized: "Cette adresse de dépôt n’est pas valide. Exemple : https://github.com/propriétaire/dépôt", bundle: .module)
        }
    }
}

private enum ComponentRules {
    static let ownerCharacters = Set("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-")
    static let nameCharacters = Set("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._")
    static let maxOwnerLength = 39
    static let maxNameLength = 100

    private static func isValid(_ value: String, allowed: Set<Character>, maxLength: Int) -> Bool {
        !value.isEmpty && value.count <= maxLength && value.allSatisfy(allowed.contains)
    }

    /// Regles uniques de forme (proprietaire, depot), partagees par `parse`, `init(owner:name:)`, `RepositoryKey` et le decodage.
    /// Le nom est suppose SANS `.git` final (un nom qui se termine par `.git` serait reanalyse autrement : refuse).
    static func validate(owner: String, name: String) throws(RepositoryReferenceError) {
        if owner == "." || name == "." || owner.contains("..") || name.contains("..") { throw .pathTraversal }
        guard !owner.hasPrefix("-"), !name.hasPrefix("-") else { throw .optionInjection }
        guard isValid(owner, allowed: ownerCharacters, maxLength: maxOwnerLength) else { throw .invalidOwner }
        guard isValid(name, allowed: nameCharacters, maxLength: maxNameLength), !name.hasSuffix(".git") else { throw .invalidName }
    }
}

/// Cle canonique `proprietaire/depot` en minuscules ; sert d'identite de depot dans `ConsentProof`.
public struct RepositoryKey: Sendable, Hashable, Codable, CustomStringConvertible {
    public let rawValue: String

    public init?(owner: String, name: String) {
        guard (try? ComponentRules.validate(owner: owner, name: name)) != nil else { return nil }
        self.rawValue = owner.lowercased() + "/" + name.lowercased()
    }

    fileprivate init(validatedRaw: String) { self.rawValue = validatedRaw }

    public var description: String { rawValue }

    public init(from decoder: any Decoder) throws {
        let raw = try decoder.singleValueContainer().decode(String.self)
        let parts = raw.split(separator: "/", omittingEmptySubsequences: false)
        guard parts.count == 2, let key = RepositoryKey(owner: String(parts[0]), name: String(parts[1])),
              key.rawValue == raw else {
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "invalid repository key"))
        }
        self = key
    }

    public func encode(to encoder: any Encoder) throws {
        var c = encoder.singleValueContainer()
        try c.encode(rawValue)
    }
}

/// Reference a un depot GitHub, analysee et normalisee. Par construction elle ne contient JAMAIS d'identifiants :
/// seuls `https://github.com/<proprietaire>/<depot>` (avec ou sans `.git`, avec ou sans `/` final) sont acceptes.
/// L'URL est reconstruite par le helper (hote et schema fixes). Version UNIQUE du type (4a-2 partie 2) : HubCore en depend,
/// il n'en garde aucune copie.
public struct RepositoryReference: Sendable, Hashable, Codable, CustomStringConvertible {
    public static let maxInputLength = 300
    public static let host = "github.com"

    /// Proprietaire, casse d'origine.
    public let owner: String
    /// Nom du depot, casse d'origine, sans `.git`.
    public let name: String

    /// Cle canonique `proprietaire/depot` en minuscules (doublons, consentements) sous forme typee.
    public var key: RepositoryKey {
        // Les composants sont valides par construction : la cle l'est aussi.
        RepositoryKey(validatedRaw: owner.lowercased() + "/" + name.lowercased())
    }
    /// La meme cle en texte (stockage SwiftData de HubCore).
    public var repoKey: String { key.rawValue }
    /// URL canonique sans `.git` ni `/` final, sans identifiants.
    public var canonicalURL: String { "https://\(Self.host)/\(owner)/\(name)" }
    public var description: String { canonicalURL }

    /// Construit depuis un couple deja separe, avec les MEMES regles de forme que `parse`.
    public init(owner: String, name: String) throws(RepositoryReferenceError) {
        try ComponentRules.validate(owner: owner, name: name)
        self.owner = owner
        self.name = name
    }

    public static func parse(_ raw: String) throws(RepositoryReferenceError) -> RepositoryReference {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { throw .empty }
        guard text.utf8.count <= maxInputLength else { throw .tooLong }

        for scalar in text.unicodeScalars {
            switch scalar.properties.generalCategory {
            case .control, .format, .lineSeparator, .paragraphSeparator: throw .controlCharacters
            default: break
            }
        }
        guard !text.hasPrefix("-") else { throw .optionInjection }
        for scalar in text.unicodeScalars where !scalar.isASCII || scalar == " " || "\\%?#".unicodeScalars.contains(scalar) {
            throw .invalidCharacters
        }

        guard let separator = text.range(of: "://") else {
            // `git@github.com:proprietaire/depot` (forme scp) et autres : refuses.
            if text.contains("@") || text.contains(":") { throw .unsupportedScheme }
            throw .notRepositoryURL
        }
        guard text[..<separator.lowerBound].lowercased() == "https" else { throw .unsupportedScheme }

        let rest = text[separator.upperBound...]
        let authorityEnd = rest.firstIndex(of: "/") ?? rest.endIndex
        let authority = rest[..<authorityEnd]
        guard !authority.contains("@") else { throw .embeddedCredentials }
        guard authority.lowercased() == host else { throw .unsupportedHost }

        var path = String(rest[authorityEnd...])
        guard path.hasPrefix("/") else { throw .invalidPath }
        if path.hasSuffix("/") { path.removeLast() }
        let components = path.dropFirst().split(separator: "/", omittingEmptySubsequences: false).map(String.init)
        if components.contains(where: { $0 == "." || $0.contains("..") }) { throw .pathTraversal }
        guard components.count == 2, !components[0].isEmpty, !components[1].isEmpty else { throw .invalidPath }

        let owner = components[0]
        var name = components[1]
        if name.hasSuffix(".git") { name.removeLast(4) }
        return try RepositoryReference(owner: owner, name: name)
    }

    private enum CodingKeys: String, CodingKey { case owner, name }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let owner = try c.decode(String.self, forKey: .owner)
        let name = try c.decode(String.self, forKey: .name)
        do { try self.init(owner: owner, name: name) } catch {
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "invalid repository reference"))
        }
    }
}
