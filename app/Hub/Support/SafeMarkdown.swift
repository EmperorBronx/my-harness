import Foundation

/// Rendu Markdown des reponses du modele. Le texte vient d'un tiers (le modele) : un lien n'est cliquable
/// que s'il est `https` avec un hote non vide. Les autres (`file`, `javascript`, `http`, schemas prives de l'app...)
/// perdent l'attribut `.link` et leur destination est ecrite en clair apres le libelle.
enum SafeMarkdown {
    /// Longueur maximale de la destination affichee (evite qu'une URL geante noie la reponse).
    static let maxDisplayedLength = 80

    static func render(_ markdown: String) -> AttributedString {
        let options = AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        guard let parsed = try? AttributedString(markdown: markdown, options: options) else { return AttributedString(markdown) }
        return sanitize(parsed)
    }

    /// `true` seulement pour `https://hote...` (schema insensible a la casse, hote non vide).
    static func isSafeLink(_ url: URL) -> Bool {
        guard url.scheme?.lowercased() == "https", let host = url.host(percentEncoded: false), !host.isEmpty else { return false }
        return true
    }

    static func sanitize(_ input: AttributedString) -> AttributedString {
        var output = AttributedString()
        for (link, range) in input.runs[\.link] {
            var piece = AttributedString(input[range])
            guard let link else {
                output.append(piece)
                continue
            }
            let label = String(input[range].characters).trimmingCharacters(in: .whitespacesAndNewlines)
            let safe = isSafeLink(link)
            if !safe { piece.link = nil }
            output.append(piece)
            if let shown = destinationToShow(for: link, label: label, safe: safe) {
                output.append(AttributedString(" (\(shown))"))
            }
        }
        return output
    }

    /// Destination a rendre visible : l'hote pour un lien https sur dont le libelle differe de l'URL, la destination brute sinon.
    private static func destinationToShow(for url: URL, label: String, safe: Bool) -> String? {
        let host = url.host(percentEncoded: false) ?? ""
        let shown: String
        if safe {
            let sameAsDestination = [url.absoluteString, host, "https://" + host].contains { $0.caseInsensitiveCompare(label) == .orderedSame }
            if sameAsDestination { return nil }
            shown = host
        } else {
            if url.absoluteString == label { return nil }
            shown = url.absoluteString
        }
        return shown.count > maxDisplayedLength ? String(shown.prefix(maxDisplayedLength)) + "…" : shown
    }
}
