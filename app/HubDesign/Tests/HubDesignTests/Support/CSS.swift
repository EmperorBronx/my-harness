import Foundation
@testable import HubDesign

/// Lecteur CSS minimal, strict : de quoi lire les proprietes personnalisees de la charte.
enum CSS {
    struct Block {
        let selector: String
        let body: String
    }

    struct Failure: Error, CustomStringConvertible {
        let description: String
    }

    static func withoutComments(_ text: String) -> String {
        text.replacing(/\/\*(?s:.*?)\*\//, with: "")
    }

    /// Blocs de premier niveau (le corps d'une regle `@media` garde ses blocs imbriques).
    static func blocks(_ text: String) throws -> [Block] {
        var result: [Block] = []
        var selector = ""
        var body = ""
        var depth = 0
        for character in withoutComments(text) {
            switch character {
            case "{":
                if depth > 0 { body.append(character) }
                depth += 1
            case "}":
                depth -= 1
                if depth < 0 { throw Failure(description: "accolade fermante en trop") }
                if depth == 0 {
                    result.append(Block(selector: collapsed(selector), body: body))
                    selector = ""
                    body = ""
                } else {
                    body.append(character)
                }
            default:
                if depth == 0 { selector.append(character) } else { body.append(character) }
            }
        }
        if depth != 0 || !collapsed(selector).isEmpty { throw Failure(description: "bloc CSS incomplet") }
        return result
    }

    /// Proprietes `--nom: valeur` d'un corps de bloc sans imbrication.
    static func customProperties(_ body: String) throws -> [String: String] {
        var result: [String: String] = [:]
        for declaration in body.split(separator: ";") {
            let text = collapsed(String(declaration))
            guard text.hasPrefix("--") else { continue }
            guard let colon = text.firstIndex(of: ":") else { throw Failure(description: "declaration sans valeur : \(text)") }
            let name = String(text[..<colon]).trimmingCharacters(in: .whitespaces)
            if result[name] != nil { throw Failure(description: "propriete declaree deux fois : \(name)") }
            result[name] = String(text[text.index(after: colon)...]).trimmingCharacters(in: .whitespaces)
        }
        return result
    }

    static func collapsed(_ text: String) -> String {
        text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    /// `#rrggbb` ou `rgba(r, g, b, a)`.
    static func color(_ value: String) -> HubRGBA? {
        let value = value.trimmingCharacters(in: .whitespaces).lowercased()
        if value.hasPrefix("#"), value.count == 7, let hex = UInt32(value.dropFirst(), radix: 16) {
            return HubRGBA(hex)
        }
        guard let match = value.wholeMatch(of: /rgba\(\s*(\d+)\s*,\s*(\d+)\s*,\s*(\d+)\s*,\s*([0-9.]+)\s*\)/),
              let red = UInt32(match.1), let green = UInt32(match.2), let blue = UInt32(match.3), let alpha = Double(match.4),
              red <= 255, green <= 255, blue <= 255 else { return nil }
        return HubRGBA(red << 16 | green << 8 | blue, alpha)
    }

    /// Coupe aux virgules hors parentheses.
    static func list(_ value: String) -> [String] {
        var result: [String] = []
        var current = ""
        var depth = 0
        for character in value {
            if character == "(" { depth += 1 }
            if character == ")" { depth -= 1 }
            if character == ",", depth == 0 {
                result.append(current.trimmingCharacters(in: .whitespaces))
                current = ""
            } else {
                current.append(character)
            }
        }
        result.append(current.trimmingCharacters(in: .whitespaces))
        return result.filter { !$0.isEmpty }
    }
}

/// tokens.css : jeu clair (`:root`) et jeu sombre (qui herite du clair).
struct CharterTokens {
    let light: [String: String]
    let darkOverrides: [String: String]

    var names: Set<String> { Set(light.keys).union(darkOverrides.keys) }

    func dark(_ name: String) -> String? { darkOverrides[name] ?? light[name] }

    static func load() throws -> CharterTokens {
        var light: [String: String]?
        var dark: [String: String]?
        for block in try CSS.blocks(try RepositoryFiles.text(RepositoryFiles.tokensCSS)) {
            switch block.selector {
            case #":root, [data-theme="light"]"#: light = try CSS.customProperties(block.body)
            case #"[data-theme="dark"]"#: dark = try CSS.customProperties(block.body)
            default:
                // Un bloc nouveau (ex. `prefers-contrast`) doit etre pris en compte, jamais ignore en silence.
                throw CSS.Failure(description: "bloc non pris en charge dans tokens.css : \(block.selector)")
            }
        }
        guard let light, let dark else { throw CSS.Failure(description: "blocs clair et sombre attendus dans tokens.css") }
        return CharterTokens(light: light, darkOverrides: dark)
    }
}
