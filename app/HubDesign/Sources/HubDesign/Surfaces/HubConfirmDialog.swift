import SwiftUI

/// Contenu d'une confirmation destructive presentee en `sheet` native (SPEC C30, D14) : symbole de l'app, titre, message, boutons
/// de largeur egale (empiles si un libelle ne tient pas). Matiere : celle de la feuille systeme, aucun `glassEffect`.
///
/// L'appelant fournit les boutons (l'annulation, action par defaut, en premier) : raccourcis, roles, libelles et identifiants
/// restent dans l'app. Leur libelle doit s'etirer (`frame(maxWidth: .infinity)`).
public struct HubConfirmDialog<Actions: View>: View {
    private let title: String
    private let message: String
    private let actions: Actions

    /// - Parameters:
    ///   - title: texte deja localise.
    ///   - message: texte deja localise.
    public init(title: String, message: String, @ViewBuilder actions: () -> Actions) {
        self.title = title
        self.message = message
        self.actions = actions()
    }

    public var body: some View {
        VStack(spacing: HubSpace.s2) {
            HubBrandMark(size: HubMetrics.confirmBrandSize)
                .padding(.bottom, HubSpace.s1)
            Text(verbatim: title)
                .hubFont(HubFont.alertTitle)
                .foregroundStyle(HubColor.ink)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Text(verbatim: message)
                .hubFont(HubFont.callout)
                .foregroundStyle(HubColor.ink2)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            HubEqualWidthLayout(spacing: HubSpace.s2) { actions }
                .padding(.top, 10)
        }
        .padding(EdgeInsets(top: 22, leading: HubSpace.s5, bottom: 18, trailing: HubSpace.s5))
        .frame(width: Self.width(title: title, message: message))
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
    }

    static func width(title: String, message: String) -> CGFloat {
        title.count + message.count > HubMetrics.confirmLongTextLength ? HubMetrics.confirmWideWidth : HubMetrics.confirmWidth
    }
}

/// Boutons de meme largeur sur une ligne ; empiles, sur toute la largeur, quand le plus long ne tient pas dans sa part.
struct HubEqualWidthLayout: Layout {
    var spacing: CGFloat

    static func isHorizontal(idealWidths: [CGFloat], spacing: CGFloat, available: CGFloat) -> Bool {
        let widest = idealWidths.max() ?? 0
        let count = CGFloat(idealWidths.count)
        return widest * count + spacing * max(0, count - 1) <= available
    }

    private func arrangement(_ subviews: Subviews, width: CGFloat?) -> (horizontal: Bool, width: CGFloat, item: CGFloat) {
        let ideals = subviews.map { $0.sizeThatFits(.unspecified).width }
        let count = CGFloat(subviews.count)
        let natural = (ideals.max() ?? 0) * count + spacing * max(0, count - 1)
        let available = width.flatMap { $0.isFinite ? $0 : nil } ?? natural
        let horizontal = Self.isHorizontal(idealWidths: ideals, spacing: spacing, available: available)
        let item = horizontal ? max(0, (available - spacing * max(0, count - 1)) / max(1, count)) : available
        return (horizontal, available, item)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let plan = arrangement(subviews, width: proposal.width)
        let heights = subviews.map { $0.sizeThatFits(ProposedViewSize(width: plan.item, height: nil)).height }
        let height = plan.horizontal
            ? heights.max() ?? 0
            : heights.reduce(0, +) + spacing * CGFloat(max(0, heights.count - 1))
        return CGSize(width: plan.width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let plan = arrangement(subviews, width: bounds.width)
        var x = bounds.minX
        var y = bounds.minY
        for subview in subviews {
            let size = subview.sizeThatFits(ProposedViewSize(width: plan.item, height: nil))
            subview.place(at: CGPoint(x: x + plan.item / 2, y: y), anchor: .top,
                          proposal: ProposedViewSize(width: plan.item, height: size.height))
            if plan.horizontal { x += plan.item + spacing } else { y += size.height + spacing }
        }
    }
}
