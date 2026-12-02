import SwiftUI

/// Bandeau de contenu (SPEC C23) : couche de contenu, jamais de verre.
///
/// La forme depend du statut : avertissement avec barre gauche de 4 pt, erreur avec cadre de 1,5 pt, information avec
/// contour discret sur `separator`, succes en fond doux. Sous « Augmenter le contraste », les traits se renforcent.
///
/// Le composant ne porte ni texte, ni annonce, ni libelle d'accessibilite : l'appelant fournit les `Text`, choisit le
/// regroupement (`accessibilityElement(children:)`), l'identifiant, et annonce lui-meme l'apparition si besoin.
public struct HubBanner<Detail: View, Actions: View>: View {
    public enum Layout: Sendable, Hashable {
        /// Carte arrondie dans le contenu.
        case card
        /// Bande pleine largeur, sans arrondi.
        case strip
    }

    @Environment(\.colorSchemeContrast) private var contrast
    private let status: HubStatus
    private let layout: Layout
    private let title: Text?
    private let isTitleHeader: Bool
    private let message: Text?
    private let footnote: Text?
    private let isMessageSelectable: Bool
    private let combinesText: Bool
    private let detail: Detail
    private let actions: Actions

    /// - Parameters:
    ///   - title: absent pour une ligne de resultat ou une bande d'une seule phrase.
    ///   - isTitleHeader: le titre prend le trait « en-tete » de VoiceOver.
    ///   - footnote: precision courte sous le message.
    ///   - combinesText: titre, message et precision lus comme un seul element (les actions restent distinctes).
    ///   - detail: contenu libre sous le texte.
    ///   - actions: boutons, disposes en ligne avec retour a la ligne.
    public init(
        _ status: HubStatus,
        layout: Layout = .card,
        title: Text? = nil,
        isTitleHeader: Bool = true,
        message: Text? = nil,
        footnote: Text? = nil,
        isMessageSelectable: Bool = false,
        combinesText: Bool = false,
        @ViewBuilder detail: () -> Detail,
        @ViewBuilder actions: () -> Actions
    ) {
        self.status = status
        self.layout = layout
        self.title = title
        self.isTitleHeader = isTitleHeader
        self.message = message
        self.footnote = footnote
        self.isMessageSelectable = isMessageSelectable
        self.combinesText = combinesText
        self.detail = detail()
        self.actions = actions()
    }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: layout == .card ? HubRadius.medium : 0, style: .continuous)
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            if let symbol = status.symbol {
                Image(systemName: symbol)
                    .font(.system(size: 16))
                    .foregroundStyle(status.foreground)
                    .accessibilityHidden(true)
            } else {
                HubRunningDot()
            }
            VStack(alignment: .leading, spacing: HubSpace.s2) {
                if combinesText {
                    texts.accessibilityElement(children: .combine)
                } else {
                    texts
                }
                detail
                if Actions.self != EmptyView.self {
                    HubFlowLayout(spacing: HubSpace.s2) { actions }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, layout == .card ? HubSpace.s3 : HubSpace.s2)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            ZStack(alignment: .leading) {
                Rectangle().fill(status.bannerBackground)
                if status.container == .leadingBar {
                    Rectangle().fill(status.foreground).frame(width: HubMetrics.warningBarWidth)
                }
            }
            .clipShape(shape)
        }
        .overlay {
            if let stroke { shape.strokeBorder(stroke.color, lineWidth: stroke.width).allowsHitTesting(false) }
        }
    }

    private var texts: some View {
        VStack(alignment: .leading, spacing: HubSpace.s1) {
            if let title {
                title
                    .hubFont(HubFont.headline)
                    .foregroundStyle(HubColor.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(isTitleHeader ? .isHeader : [])
            }
            if let message {
                selectable(
                    message
                        .hubFont(HubFont.bannerBody)
                        // Sans titre, le message est le contenu principal : encre pleine (sauf information, discrete).
                        .foregroundStyle(title == nil && status.container != .outline ? HubColor.ink : HubColor.ink2)
                        .fixedSize(horizontal: false, vertical: true))
            }
            if let footnote {
                footnote
                    .hubFont(HubFont.caption)
                    .foregroundStyle(HubColor.ink2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    @ViewBuilder
    private func selectable(_ content: some View) -> some View {
        if isMessageSelectable { content.textSelection(.enabled) } else { content }
    }

    private var stroke: (color: Color, width: CGFloat)? {
        let increased = contrast == .increased
        switch status.container {
        case .frame: return (status.foreground, increased ? 2.5 : HubMetrics.errorStrokeWidth)
        case .leadingBar: return increased ? (status.foreground, 2) : nil
        case .outline: return increased ? (HubColor.fieldBorder, 2) : (HubColor.separator, 1)
        case .soft, .badgeOnly: return increased ? (status.foreground, 1) : nil
        }
    }
}

extension HubBanner where Detail == EmptyView {
    public init(
        _ status: HubStatus,
        layout: Layout = .card,
        title: Text? = nil,
        isTitleHeader: Bool = true,
        message: Text? = nil,
        footnote: Text? = nil,
        isMessageSelectable: Bool = false,
        combinesText: Bool = false,
        @ViewBuilder actions: () -> Actions
    ) {
        self.init(status, layout: layout, title: title, isTitleHeader: isTitleHeader, message: message, footnote: footnote,
                  isMessageSelectable: isMessageSelectable, combinesText: combinesText, detail: { EmptyView() }, actions: actions)
    }
}

// Une fermeture finale unique designe toujours les actions : un contenu libre sans bouton passe `actions: { EmptyView() }`.
extension HubBanner where Detail == EmptyView, Actions == EmptyView {
    public init(
        _ status: HubStatus,
        layout: Layout = .card,
        title: Text? = nil,
        isTitleHeader: Bool = true,
        message: Text? = nil,
        footnote: Text? = nil,
        isMessageSelectable: Bool = false,
        combinesText: Bool = false
    ) {
        self.init(status, layout: layout, title: title, isTitleHeader: isTitleHeader, message: message, footnote: footnote,
                  isMessageSelectable: isMessageSelectable, combinesText: combinesText, detail: { EmptyView() },
                  actions: { EmptyView() })
    }
}

#if DEBUG
#Preview("Bandeaux, clair") {
    HubComponentCatalogBanners().preferredColorScheme(.light)
}

#Preview("Bandeaux, sombre") {
    HubComponentCatalogBanners().preferredColorScheme(.dark)
}
#endif
