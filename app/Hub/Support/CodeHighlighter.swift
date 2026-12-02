import SwiftUI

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
                    let tag = String(trimmed.dropFirst(3)).trimmingCharacters(in: .whitespaces)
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

/// Coloration sobre : mots-cles, types (identifiants capitalises) et commentaires, avec les jetons `--tok-*` de `Theme`.
/// Heuristique commune a plusieurs langages (pas d'analyseur) ; le rendu reste lisible sans couleur.
enum CodeHighlighter {
    private static let keywords: Set<String> = [
        "func", "let", "var", "struct", "class", "enum", "protocol", "extension", "import", "return", "if", "else", "for", "while",
        "in", "switch", "case", "default", "guard", "defer", "do", "try", "catch", "throw", "throws", "async", "await", "actor",
        "public", "private", "internal", "fileprivate", "static", "final", "override", "init", "self", "super", "true", "false",
        "nil", "null", "None", "True", "False", "def", "from", "as", "is", "where", "some", "any", "const", "function",
        "export", "new", "this", "break", "continue", "with", "lambda", "fn", "pub", "use", "mut", "impl", "type", "interface"
    ]
    private static let hashCommentLanguages: Set<String> = ["python", "py", "sh", "bash", "zsh", "shell", "yaml", "yml", "ruby", "rb", "toml"]

    static func highlight(_ code: String, language: String?) -> AttributedString {
        let hashComments = language.map { hashCommentLanguages.contains($0.lowercased()) } ?? false
        var output = AttributedString()
        var plain = ""

        func flushPlain() {
            if !plain.isEmpty { output.append(AttributedString(plain)); plain = "" }
        }
        func append(_ text: String, color: Color, italic: Bool = false) {
            flushPlain()
            var piece = AttributedString(text)
            piece.foregroundColor = color
            if italic { piece.inlinePresentationIntent = .emphasized }
            output.append(piece)
        }

        let characters = Array(code)
        var index = 0
        var quote: Character?
        while index < characters.count {
            let c = characters[index]
            if let open = quote {
                plain.append(c)
                if c == "\\", index + 1 < characters.count {
                    index += 1
                    plain.append(characters[index])
                } else if c == open || c == "\n" {
                    quote = nil
                }
                index += 1
                continue
            }
            if c == "\"" || c == "'" || c == "`" {
                quote = c
                plain.append(c)
                index += 1
                continue
            }
            let startsComment = (c == "/" && index + 1 < characters.count && characters[index + 1] == "/") || (hashComments && c == "#")
            if startsComment {
                var end = index
                while end < characters.count, characters[end] != "\n" { end += 1 }
                append(String(characters[index..<end]), color: Theme.tokenComment, italic: true)
                index = end
                continue
            }
            if c.isLetter || c == "_" {
                var end = index
                while end < characters.count, characters[end].isLetter || characters[end].isNumber || characters[end] == "_" { end += 1 }
                let word = String(characters[index..<end])
                if keywords.contains(word) {
                    append(word, color: Theme.tokenKeyword)
                } else if c.isUppercase {
                    append(word, color: Theme.tokenType)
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
}
