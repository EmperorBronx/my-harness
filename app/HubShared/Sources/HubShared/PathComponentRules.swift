import Foundation

/// Regles COMMUNES sur les composants de chemin et les noms de dossier (F-33, F-34). Elles travaillent sur les octets UTF-8 ou les
/// scalaires Unicode, jamais sur des `Character` : une marque combinante apres `/` forme avec lui UN SEUL `Character`, ce qui faisait
/// echouer toute comparaison de prefixe (`~/.ssh/\u{301}x` passait la liste de refus).
public enum PathComponentRules {
    /// Un composant est SUSPECT s'il contient une marque combinante (Mn, Mc, Me), un caractere de formatage (Cf : espaces de largeur
    /// nulle, controles bidirectionnels, BOM), de controle (Cc) ou un separateur de ligne/paragraphe (Zl, Zp). Rejet strict : un nom
    /// avec accents DECOMPOSES (`e` + U+0301) est lui aussi refuse (limite assumee, l'utilisateur renomme ou compose le nom).
    public static func isSuspicious(_ component: String) -> Bool {
        component.unicodeScalars.contains { scalar in
            switch scalar.properties.generalCategory {
            case .nonspacingMark, .spacingMark, .enclosingMark, .format, .control, .lineSeparator, .paragraphSeparator: true
            default: false
            }
        }
    }

    /// Commence par `.` (octet 0x2E).
    public static func isHidden(_ component: String) -> Bool { component.utf8.first == 0x2E }

    /// Se termine par `.app` (casse ignoree) : paquet applicatif pour le Finder (F-34).
    public static func hasAppSuffix(_ component: String) -> Bool {
        let bytes = Array(component.utf8)
        guard bytes.count > 4 else { return false }
        return bytes.suffix(4).map { $0 | 0x20 }.elementsEqual(Array(".app".utf8))
    }

    /// Comparaison OCTET par octet (jamais d'equivalence canonique Unicode).
    public static func bytesEqual(_ a: String, _ b: String) -> Bool { a.utf8.elementsEqual(b.utf8) }

    /// `path` est egal a `prefix` ou se trouve SOUS lui (`prefix` suivi de `/`), comparaison par octets.
    public static func isPath(_ path: String, equalToOrUnder prefix: String) -> Bool {
        let p = Array(path.utf8), q = Array(prefix.utf8)
        guard !q.isEmpty, p.count >= q.count, p[0..<q.count].elementsEqual(q) else { return false }
        return p.count == q.count || p[q.count] == 0x2F
    }

    /// Composants d'un chemin absolu, decoupes sur l'octet `/` (et non sur le `Character` `/`). Les composants vides sont conserves.
    public static func components(of absolutePath: String) -> [String] {
        absolutePath.utf8.split(separator: 0x2F, omittingEmptySubsequences: false).dropFirst().map { String(decoding: $0, as: UTF8.self) }
    }
}
