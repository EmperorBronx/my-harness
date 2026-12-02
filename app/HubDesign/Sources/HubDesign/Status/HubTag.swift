import SwiftUI

/// Etiquette (SPEC C24) : capsule avec texte et, le plus souvent, icone. Jamais la couleur seule.
///
/// Masquee a VoiceOver : son information doit etre portee par le libelle de la ligne parente.
/// Sur une selection systeme accentuee (`backgroundProminence`), le texte passe en `onAccent`.
/// `lineLimit` et `truncationMode` poses par l'appelant s'appliquent au texte.
public struct HubTag: View {
    public enum Tone: Sendable, Hashable, CaseIterable {
        /// Ajoute a la main.
        case manual
        /// Projet rattache.
        case project
        case warning
        case neutral
        /// Compteur a cote d'un titre.
        case count
        /// Mini etiquette d'une section a venir.
        case upcoming

        /// Symbole par defaut du ton ; `nil` : pas d'icone sauf si l'appelant en fournit une.
        public var defaultSymbol: String? {
            switch self {
            case .manual: "hand.point.up.left"
            case .project: "square.stack.3d.up"
            case .warning: "exclamationmark.triangle"
            case .neutral, .count, .upcoming: nil
            }
        }

        public var foreground: Color {
            switch self {
            case .manual: HubColor.amberInk
            case .project: HubColor.accentText
            case .warning: HubColor.warn
            case .neutral, .count: HubColor.ink2
            case .upcoming: HubColor.ink3
            }
        }

        public var background: Color {
            switch self {
            case .manual: HubColor.amberSoft
            case .project: HubColor.selection
            case .warning: HubColor.warnBackground
            case .neutral, .count, .upcoming: HubColor.hover
            }
        }

        var font: HubFont.Style {
            switch self {
            case .manual, .project, .warning, .neutral: HubFont.caption.proportional()
            case .count: HubFont.caption.weight(.semibold)
            case .upcoming: HubFont.miniTag
            }
        }
    }

    @Environment(\.backgroundProminence) private var prominence
    @Environment(\.colorSchemeContrast) private var contrast
    private let title: Text
    private let tone: Tone
    private let systemImage: String?

    public init(_ title: Text, tone: Tone, systemImage: String? = nil) {
        self.title = title
        self.tone = tone
        self.systemImage = systemImage ?? tone.defaultSymbol
    }

    private var onSelection: Bool { prominence == .increased }
    private var foreground: Color { onSelection ? HubColor.onAccent : tone.foreground }
    private var background: Color {
        onSelection && tone == .upcoming ? HubColor.onAccent.opacity(0.22) : tone.background
    }

    public var body: some View {
        Group {
            if let systemImage {
                Label {
                    title
                } icon: {
                    Image(systemName: systemImage)
                }
                .labelStyle(.titleAndIcon)
            } else {
                title
            }
        }
        .hubFont(tone.font)
        .foregroundStyle(foreground)
        .padding(.horizontal, 7)
        .padding(.vertical, 2)
        .background(background, in: Capsule())
        .overlay {
            if contrast == .increased { Capsule().strokeBorder(foreground) }
        }
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityHidden(true)
    }
}

#if DEBUG
#Preview("Etiquettes, clair") {
    HubComponentCatalogTags().preferredColorScheme(.light)
}

#Preview("Etiquettes, sombre") {
    HubComponentCatalogTags().preferredColorScheme(.dark)
}
#endif
