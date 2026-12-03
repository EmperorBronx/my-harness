import SwiftUI
import HubDesign

/// Decoupage d'une reponse en prose et blocs de code (cloture ```), pour l'affichage uniquement.
/// Aucune regle metier : le texte stocke reste inchange, seul son rendu differe.
enum MessageBlock: Equatable {
    case prose(String)
    case code(language: String?, text: String)

    /// Decoupe `text`. Une cloture jamais refermee (reponse tronquee) reste un bloc de code.
    static func parse(_ text: String) -> [MessageBlock] {
        var blocks: [MessageBlock] = []
        var buffer: [String] = []
        var language: String?
        var inCode = false

        func flushProse() {
            let joined = buffer.joined(separator: "\n").trimmingCharacters(in: .newlines)
            if !joined.isEmpty { blocks.append(.prose(joined)) }
            buffer = []
        }

        for line in text.components(separatedBy: "\n") {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix("```") {
                if inCode {
                    blocks.append(.code(language: language, text: buffer.joined(separator: "\n")))
                    buffer = []
                    inCode = false
                } else {
                    flushProse()
                    // Fin de ligne CRLF : le retour chariot ne fait pas partie de l'etiquette.
                    let tag = String(trimmed.dropFirst(3)).trimmingCharacters(in: .whitespacesAndNewlines)
                    language = tag.isEmpty ? nil : tag
                    inCode = true
                }
            } else {
                buffer.append(line)
            }
        }
        if inCode {
            blocks.append(.code(language: language, text: buffer.joined(separator: "\n")))
        } else {
            flushProse()
        }
        return blocks
    }
}

/// Coloration sobre : mots-cles, types (identifiants capitalises), chaines et commentaires, avec les jetons `--tok-*` de la charte
/// (`HubColor.token*`). Heuristique commune a plusieurs langages (pas d'analyseur) ; le rendu reste lisible sans couleur.
enum CodeHighlighter {
    private static let keywords: Set<String> = [
        "func", "let", "var", "struct", "class", "enum", "protocol", "extension", "import", "return", "if", "else", "for", "while",
        "in", "switch", "case", "default", "guard", "defer", "do", "try", "catch", "throw", "throws", "async", "await", "actor",
        "public", "private", "internal", "fileprivate", "static", "final", "override", "init", "self", "super", "true", "false",
        "nil", "null", "None", "True", "False", "def", "from", "as", "is", "where", "some", "any", "const", "function",
        "export", "new", "this", "break", "continue", "with", "lambda", "fn", "pub", "use", "mut", "impl", "type", "interface"
    ]
    private static let hashCommentLanguages: Set<String> = ["python", "py", "sh", "bash", "zsh", "shell", "yaml", "yml", "ruby", "rb", "toml"]
    /// Lettres qui peuvent preceder une apostrophe ouvrant une chaine, selon le langage (`f'…'`, `rb'…'` en Python, `b'…'` en
    /// Rust). Ailleurs, une apostrophe collee a un mot n'en ouvre jamais (`don't`, primes `f'` de Haskell ou OCaml).
    private static let pythonLanguages: Set<String> = ["python", "py"]
    private static let pythonStringPrefixes: Set<String> = ["b", "f", "r", "u", "br", "rb", "fr", "rf"]
    private static let rustLanguages: Set<String> = ["rust", "rs"]
    /// L'apostrophe y sert aussi hors des litteraux (duree de vie Rust `'a`, variable de type OCaml `'a`, prime) : elle n'ouvre
    /// qu'un litteral d'un seul caractere ou un echappement.
    private static let characterLiteralLanguages: Set<String> = ["rust", "rs", "haskell", "hs", "ocaml", "ml"]

    /// - Parameter size: taille du bloc, employee par les plages qui changent de graisse (mot-cle) ou de style (commentaire).
    static func highlight(_ code: String, language: String?, size: CGFloat = HubFont.code.size) -> AttributedString {
        let key = languageKey(language)
        let hashComments = hashCommentLanguages.contains(key)
        // Polices resolues une seule fois par appel, et non a chaque mot-cle ou commentaire.
        let keywordFont = HubFont.font(.mono, size: size, weight: .medium)
        let commentFont = HubFont.font(.mono, size: size, italic: true)
        var output = AttributedString()
        var plain = ""

        func flushPlain() {
            if !plain.isEmpty { output.append(AttributedString(plain)); plain = "" }
        }
        func append(_ text: String, color: Color, font: Font? = nil) {
            flushPlain()
            var piece = AttributedString(text)
            piece.foregroundColor = color
            if let font { piece.font = font }
            output.append(piece)
        }

        let characters = Array(code)
        var index = 0
        while index < characters.count {
            let c = characters[index]
            if c == "\"" || c == "`" || (c == "'" && opensQuote(at: index, in: characters, language: key)) {
                if let end = closingQuote(of: index, in: characters) {
                    append(String(characters[index...end]), color: HubColor.tokenString)
                    index = end + 1
                } else {
                    // Non refermee sur sa ligne (reponse tronquee) : texte ordinaire jusqu'a la fin de la ligne.
                    var end = index
                    // `isNewline` : en CRLF, « \r\n » forme un seul `Character`, different de « \n ».
                    while end < characters.count, !characters[end].isNewline { end += 1 }
                    plain.append(String(characters[index..<end]))
                    index = end
                }
                continue
            }
            let startsComment = (c == "/" && index + 1 < characters.count && characters[index + 1] == "/") || (hashComments && c == "#")
            if startsComment {
                var end = index
                while end < characters.count, !characters[end].isNewline { end += 1 }
                append(String(characters[index..<end]), color: HubColor.tokenComment, font: commentFont)
                index = end
                continue
            }
            if c.isLetter || c == "_" {
                var end = index
                while end < characters.count, characters[end].isLetter || characters[end].isNumber || characters[end] == "_" { end += 1 }
                let word = String(characters[index..<end])
                if keywords.contains(word) {
                    append(word, color: HubColor.tokenKeyword, font: keywordFont)
                } else if c.isUppercase {
                    append(word, color: HubColor.tokenType)
                } else {
                    plain.append(word)
                }
                index = end
                continue
            }
            plain.append(c)
            index += 1
        }
        flushPlain()
        return output
    }

    /// Premier mot de l'etiquette, en minuscules (`rust,ignore` donne `rust`). L'en-tete du bloc affiche l'etiquette entiere.
    private static func languageKey(_ tag: String?) -> String {
        tag?.split { $0 == "," || $0 == "{" || $0.isWhitespace }.first.map { $0.lowercased() } ?? ""
    }

    private static func opensQuote(at index: Int, in characters: [Character], language: String) -> Bool {
        var start = index
        while start > 0, characters[start - 1].isLetter || characters[start - 1].isNumber { start -= 1 }
        if start < index {
            let prefix = String(characters[start..<index]).lowercased()
            let allowed = pythonLanguages.contains(language) ? pythonStringPrefixes.contains(prefix)
                : rustLanguages.contains(language) && prefix == "b"
            if !allowed { return false }
        }
        guard characterLiteralLanguages.contains(language) else { return true }
        // Deux caracteres examines au plus : jamais de balayage de la ligne depuis une apostrophe qui n'ouvre rien, sinon le cout
        // devient quadratique sur le fil principal (le contenu vient du modele).
        guard index + 1 < characters.count else { return false }
        let next = characters[index + 1]
        if next == "\\" { return true }
        return next != "'" && !next.isNewline && index + 2 < characters.count && characters[index + 2] == "'"
    }

    /// Position de la quote fermante sur la meme ligne (les echappements sont sautes). Ne depasse jamais le saut de ligne : la
    /// plage balayee est celle que l'appelant consomme ensuite, ce qui garde la coloration lineaire.
    private static func closingQuote(of open: Int, in characters: [Character]) -> Int? {
        var index = open + 1
        while index < characters.count, !characters[index].isNewline {
            if characters[index] == characters[open] { return index }
            // L'antislash echappe le caractere suivant, jamais le saut de ligne.
            if characters[index] == "\\", index + 1 < characters.count, !characters[index + 1].isNewline { index += 1 }
            index += 1
        }
        return nil
    }
}
