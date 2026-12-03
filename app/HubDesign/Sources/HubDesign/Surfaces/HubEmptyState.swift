import SwiftUI

/// Etat vide (SPEC C29) : visuel decoratif, titre, explication, au plus une action principale. Defile si la hauteur manque.
public struct HubEmptyState<Actions: View>: View {
    public enum Visual: Sendable, Hashable {
        /// Symbole de la marque (ecran d'identite).
        case brand
        /// SF Symbol sur disque `selection`.
        case symbol(String)
    }

    private let visual: Visual
    private let title: Text
    private let message: Text
    private let isCompact: Bool
    private let actions: Actions

    public init(_ visual: Visual, title: Text, message: Text, isCompact: Bool = false, @ViewBuilder actions: () -> Actions) {
        self.visual = visual
        self.title = title
        self.message = message
        self.isCompact = isCompact
        self.actions = actions()
    }

    public var body: some View {
        ViewThatFits(in: .vertical) {
            content.frame(maxWidth: .infinity, maxHeight: .infinity)
            ScrollView { content.frame(maxWidth: .infinity) }
        }
        .accessibilityElement(children: .contain)
    }

    private var content: some View {
        VStack(spacing: 10) {
            mark.accessibilityHidden(true)
            title
                .hubFont(isCompact ? HubFont.headline : HubFont.title2)
                .foregroundStyle(HubColor.ink)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            message
                .hubFont(HubFont.bannerBody)
                .foregroundStyle(HubColor.ink2)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: HubMetrics.emptyStateTextWidth)
            actions
        }
        .padding(.horizontal, HubSpace.s5)
        .padding(.vertical, 28)
    }

    @ViewBuilder
    private var mark: some View {
        switch visual {
        case .brand:
            HubBrandMark(size: HubMetrics.emptyStateBrandSize)
        case .symbol(let name):
            let side = isCompact ? HubMetrics.emptyStateCompactDiscSize : HubMetrics.emptyStateDiscSize
            Image(systemName: name)
                .font(.system(size: isCompact ? 22 : 30, weight: .regular))
                .foregroundStyle(HubColor.accentText)
                .frame(width: side, height: side)
                .background(HubColor.selection, in: Circle())
        }
    }
}
