import SwiftUI

/// Ligne de liste (SPEC C14) : titre sur une ligne (infobulle avec le texte complet), meta a droite, puis le contenu libre
/// (apercu, chemin, pied, progression). Marges de 10 x 12 mesurees depuis la selection douce, espacements de 3 x 8.
///
/// L'appelant fournit les textes, colores par `hubRowForeground` pour passer en `onAccent` plein sous la selection systeme, et
/// pose libelle d'accessibilite, actions et identifiant. `isSelected` renforce `ink3` quand la selection est douce (liste sans
/// focus).
public struct HubListRow<Meta: View, Content: View>: View {
    public enum Container: Sendable, Hashable, CaseIterable {
        /// Dans une `List` `.plain` : le retrait natif est deduit des marges.
        case list
        /// Hors liste (carte, panneau) : marges entieres.
        case standalone
        /// Dans une carte qui porte deja ses marges (modeles des Reglages) : marges verticales seules.
        case flush

        var padding: EdgeInsets {
            let (vertical, horizontal): (CGFloat, CGFloat) = switch self {
            case .list:
                (HubMetrics.rowPaddingVertical - HubMetrics.listNativeInsetVertical,
                 HubMetrics.rowPaddingHorizontal + HubMetrics.listSelectionInset - HubMetrics.listNativeInsetHorizontal)
            case .standalone:
                (HubMetrics.rowPaddingVertical, HubMetrics.rowPaddingHorizontal)
            case .flush:
                (HubMetrics.rowPaddingVertical, 0)
            }
            return EdgeInsets(top: vertical, leading: horizontal, bottom: vertical, trailing: horizontal)
        }
    }

    private let title: String
    private let container: Container
    private let wrapsTitle: Bool
    private let isSelected: Bool
    private let meta: Meta
    private let content: Content

    /// - Parameters:
    ///   - title: donnee deja prete a l'affichage (nom, titre) : jamais traduite.
    ///   - wrapsTitle: le titre passe a la ligne au lieu d'etre tronque (il n'a alors pas d'infobulle).
    ///   - isSelected: ligne selectionnee dans sa liste (avec ou sans focus).
    public init(title: String, in container: Container = .list, wrapsTitle: Bool = false, isSelected: Bool = false,
                @ViewBuilder meta: () -> Meta, @ViewBuilder content: () -> Content) {
        self.title = title
        self.container = container
        self.wrapsTitle = wrapsTitle
        self.isSelected = isSelected
        self.meta = meta()
        self.content = content()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: HubMetrics.rowSpacing) {
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                titleView
                Spacer(minLength: HubMetrics.rowColumnSpacing)
                // L'etat et l'heure restent entiers : c'est le titre qui se tronque (il garde son infobulle).
                meta.fixedSize()
            }
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(container.padding)
        .environment(\.hubRowIsSelected, isSelected)
    }

    @ViewBuilder
    private var titleView: some View {
        let text = Text(verbatim: title)
            .hubFont(HubFont.headline)
            .hubRowForeground(HubColor.ink)
        if wrapsTitle {
            text.fixedSize(horizontal: false, vertical: true)
        } else {
            text.lineLimit(1)
                .truncationMode(.tail)
                .help(Text(verbatim: title))
        }
    }
}

extension EnvironmentValues {
    /// Pose par `HubListRow` : la ligne est selectionnee.
    @Entry var hubRowIsSelected = false
}

private struct HubRowForeground: ViewModifier {
    @Environment(\.backgroundProminence) private var prominence
    @Environment(\.hubRowIsSelected) private var isSelected
    let color: Color

    func body(content: Content) -> some View {
        content.foregroundStyle(hubRowColor(color, prominence: prominence, isSelected: isSelected))
    }
}

/// Couleur retenue par `hubRowForeground`, separee de la vue pour etre verifiee sans selection reelle.
func hubRowColor(_ color: Color, prominence: BackgroundProminence, isSelected: Bool = false) -> Color {
    if prominence == .increased { return HubColor.onAccent }
    // Sur la selection douce (liste sans focus), `ink3` devient trop faible en sombre : `ink2`.
    return isSelected && color == HubColor.ink3 ? HubColor.ink2 : color
}

extension View {
    /// Couleur d'un element de ligne : `onAccent` PLEIN sous la selection systeme accentuee (ecart E20) ; sur une ligne
    /// selectionnee sans cette emphase, `ink3` monte en `ink2` ; `color` sinon.
    public func hubRowForeground(_ color: Color) -> some View {
        modifier(HubRowForeground(color: color))
    }
}

/// Ligne cliquable HORS `List` (conversations d'un projet) : fond `hover` au survol, appui a 0,97 (aucune echelle sous
/// « Reduire les animations »), contour si les bordures visibles sont demandees. Dans une `List`, la selection reste native.
public struct HubRowButtonStyle: ButtonStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        HubRowButtonBody(configuration: configuration)
    }
}

extension ButtonStyle where Self == HubRowButtonStyle {
    public static var hubRow: HubRowButtonStyle { HubRowButtonStyle() }
}

private struct HubRowButtonBody: View {
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityShowBorders) private var showBorders
    @State private var hovering = false
    let configuration: ButtonStyle.Configuration

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: HubRadius.medium, style: .continuous)
        configuration.label
            .frame(maxWidth: .infinity, alignment: .leading)
            // En retrait : le fond reste dans l'arrondi de la carte sans la rogner (l'anneau de focus du systeme reste entier).
            .background(shape.fill(hovering && isEnabled ? HubColor.hover : .clear).padding(HubMetrics.rowHoverInset))
            .overlay {
                if showBorders { shape.strokeBorder(HubColor.separatorStrong).allowsHitTesting(false) }
            }
            .contentShape(Rectangle())
            .opacity(isEnabled ? 1 : HubMetrics.disabledOpacity)
            .scaleEffect(HubMotion.pressScale(isPressed: configuration.isPressed, reduceMotion: reduceMotion))
            .animation(HubMotion.animation(HubMotion.easeOut(duration: HubMotion.press), reduceMotion: reduceMotion),
                       value: configuration.isPressed)
            .onHover { hovering = $0 }
    }
}

/// Pied de liste (compteur) : legende `ink3` a chiffres tabulaires, filet au-dessus, hauteur minimale 28.
public struct HubListFooter<Content: View>: View {
    private let content: Content

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: some View {
        content
            .hubFont(HubFont.caption)
            .foregroundStyle(HubColor.ink3)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, HubSpace.s3)
            .padding(.vertical, HubSpace.s1)
            .frame(minHeight: HubMetrics.listFooterMinHeight)
            .overlay(alignment: .top) {
                Rectangle().fill(HubColor.separator).frame(height: 1)
            }
    }
}

#if DEBUG
#Preview("Lignes de liste, clair") {
    HubComponentCatalogNavigation().preferredColorScheme(.light)
}

#Preview("Lignes de liste, sombre") {
    HubComponentCatalogNavigation().preferredColorScheme(.dark)
}
#endif
