import SwiftUI

/// Typographie de la charte (SPEC-SwiftUI §1.6) et POINT UNIQUE de resolution des polices (voir `HubFontResolution.swift`).
///
/// Les tailles sont celles de la charte (differentes des styles de texte macOS). La mise a l'echelle existante est conservee :
/// `.hubFont(_:)` applique `@ScaledMetric(relativeTo:)`, ou l'appelant passe sa propre taille mise a l'echelle a `font(_:size:)`.
public enum HubFont {
    /// Familles de la charte (`--font-display`, `--font-ui`, `--font-mono`).
    public enum Family: String, Sendable, CaseIterable {
        case display, ui, mono

        public var familyName: String {
            switch self {
            case .display: "Plus Jakarta Sans"
            case .ui: "Inter"
            case .mono: "JetBrains Mono"
            }
        }
    }

    public enum Weight: Int, Sendable, CaseIterable {
        case regular = 400, medium = 500, semibold = 600, bold = 700

        var system: Font.Weight {
            switch self {
            case .regular: .regular
            case .medium: .medium
            case .semibold: .semibold
            case .bold: .bold
            }
        }
    }

    /// Role typographique : famille, taille, graisse et reglages de composition.
    public struct Style: Sendable, Hashable {
        public let family: Family
        public private(set) var size: CGFloat
        public private(set) var weight: Weight
        public private(set) var isItalic = false
        public private(set) var tracking: CGFloat = 0
        public private(set) var lineSpacing: CGFloat = 0
        /// Chiffres de chasse egale (heures, dates, compteurs, durees, pourcentages).
        public private(set) var isTabular = false
        public private(set) var isUppercase = false
        /// Style systeme suivi par la mise a l'echelle.
        public let relativeTo: Font.TextStyle

        init(_ family: Family, _ size: CGFloat, _ weight: Weight, relativeTo: Font.TextStyle,
             tracking: CGFloat = 0, lineSpacing: CGFloat = 0, isTabular: Bool = false, isUppercase: Bool = false) {
            self.family = family
            self.size = size
            self.weight = weight
            self.relativeTo = relativeTo
            self.tracking = tracking
            self.lineSpacing = lineSpacing
            self.isTabular = isTabular
            self.isUppercase = isUppercase
        }

        public func weight(_ weight: Weight) -> Style {
            var copy = self
            copy.weight = weight
            return copy
        }

        /// Meme role a une autre taille : pour les elements qui suivent un reglage de taille du systeme (barre latérale).
        public func resized(_ size: CGFloat) -> Style {
            var copy = self
            copy.size = size
            return copy
        }

        public func italic() -> Style {
            var copy = self
            copy.isItalic = true
            return copy
        }

        public func tabular() -> Style {
            var copy = self
            copy.isTabular = true
            return copy
        }

        /// Chiffres proportionnels, pour un role tabulaire employe sur un nom ou un libelle : en Inter, `tnum` elargit aussi le
        /// trait d'union (« atelier-web » parait espace). Les heures, dates, compteurs et pourcentages restent tabulaires.
        public func proportional() -> Style {
            var copy = self
            copy.isTabular = false
            return copy
        }
    }

    // MARK: Echelle de la charte (`--t-*`)
    /// Ecran vide d'identite, nom de projet.
    public static let largeTitle = Style(.display, 28, .bold, relativeTo: .largeTitle, tracking: -0.84)
    public static let title1 = Style(.display, 22, .semibold, relativeTo: .title)
    /// Etats vides, titres de feuille.
    public static let title2 = Style(.display, 18, .semibold, relativeTo: .title2, tracking: -0.36)
    public static let title3 = Style(.display, 15, .semibold, relativeTo: .title3)
    /// En-tete de panneau, titre de ligne et de bandeau.
    public static let headline = Style(.ui, 13, .semibold, relativeTo: .headline)
    /// Controles, listes (boutons : `.weight(.medium)`, primaire : `.weight(.semibold)`).
    public static let body = Style(.ui, 13, .regular, relativeTo: .body, lineSpacing: 3)
    /// Reponse de l'IA.
    public static let prose = Style(.ui, 14, .regular, relativeTo: .body, lineSpacing: 6)
    /// Apercus, aides, informations (libelle de champ : `.weight(.semibold)`).
    public static let callout = Style(.ui, 12, .regular, relativeTo: .callout, lineSpacing: 3)
    /// Heures, modeles, legendes.
    public static let caption = Style(.ui, 11, .medium, relativeTo: .subheadline, isTabular: true)

    // MARK: Roles hors echelle
    public static let bubble = Style(.ui, 13.5, .regular, relativeTo: .body, lineSpacing: 4)
    public static let composerInput = Style(.ui, 13.5, .regular, relativeTo: .body)
    public static let bannerBody = Style(.ui, 12.5, .regular, relativeTo: .callout)
    /// Aide de champ (erreur : `.weight(.medium)`).
    public static let help = Style(.ui, 11.5, .regular, relativeTo: .subheadline)
    /// Pastilles de statut.
    public static let badge = Style(.ui, 11.5, .semibold, relativeTo: .subheadline)
    /// « Bientot ».
    public static let miniTag = Style(.ui, 10.5, .semibold, relativeTo: .caption)
    public static let alertTitle = Style(.display, 14.5, .semibold, relativeTo: .headline)
    public static let avatarInitial = Style(.display, 13, .bold, relativeTo: .body)
    public static let keyCap = Style(.ui, 11, .medium, relativeTo: .subheadline)
    /// Bloc de code, sortie d'agent.
    public static let code = Style(.mono, 12, .regular, relativeTo: .body, lineSpacing: 4)
    /// En-tete de bloc de code.
    public static let codeMeta = Style(.mono, 11, .regular, relativeTo: .subheadline)
    /// « Informations », « Actions ».
    public static let sectionLabel = Style(.ui, 11, .semibold, relativeTo: .subheadline, tracking: 0.66, isUppercase: true)
    /// Initiale d'une pastille de rail (selectionnee : `.weight(.bold)`).
    public static let railInitial = Style(.ui, 14, .semibold, relativeTo: .body)
    /// Chemin d'une ligne de liste (index.html : mono 11,5), sans ligatures comme toute la mono.
    public static let rowPath = Style(.mono, 11.5, .regular, relativeTo: .subheadline)
    /// Bloc-marque : « Luina » (`.bold`) puis « Harness » (`.weight(.regular)`).
    public static let wordmark = Style(.display, 28, .bold, relativeTo: .largeTitle, tracking: -0.84)

    /// Rapport de la taille du code en ligne a la taille environnante.
    public static let inlineCodeRatio: CGFloat = 0.92

    /// Texte mixte (nom et compteur) : chasse egale pour les SEULS chiffres. `tnum` pose sur tout le texte elargirait aussi le
    /// trait d'union d'Inter (voir `Style.proportional`). Les autres caracteres gardent la police de la vue.
    public static func tabularDigits(_ text: String, in style: Style, size: CGFloat? = nil) -> AttributedString {
        var result = AttributedString(text)
        let digits = font(style.tabular(), size: size)
        var index = result.startIndex
        while index < result.endIndex {
            let next = result.characters.index(after: index)
            if result.characters[index].isNumber { result[index..<next].font = digits }
            index = next
        }
        return result
    }

    /// Code en ligne : mono, 0,92 fois la taille du texte qui l'entoure.
    public static func inlineCode(surroundingSize: CGFloat, weight: Weight = .regular) -> Font {
        font(.mono, size: surroundingSize * inlineCodeRatio, weight: weight)
    }
}
