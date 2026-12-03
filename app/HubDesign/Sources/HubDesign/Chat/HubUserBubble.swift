import SwiftUI

/// Message de l'utilisateur (SPEC C17) : bulle prune alignee a droite, au plus 78 % de la colonne, texte selectionnable.
/// Couche de contenu. La note d'etat eventuelle est placee sous la bulle ; l'appelant compose le libelle d'accessibilite.
public struct HubUserBubble<Note: View>: View {
    private let text: Text
    private let note: Note

    public init(_ text: Text, @ViewBuilder note: () -> Note) {
        self.text = text
        self.note = note()
    }

    public var body: some View {
        VStack(alignment: .trailing, spacing: HubSpace.s1) {
            HubBubbleLayout {
                text
                    .hubFont(HubFont.bubble)
                    .foregroundStyle(HubColor.onAccent)
                    .textSelection(.enabled)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(HubColor.userBubble, in: UnevenRoundedRectangle(
                        topLeadingRadius: HubRadius.bubble, bottomLeadingRadius: HubRadius.bubble,
                        bottomTrailingRadius: HubMetrics.bubbleTail, topTrailingRadius: HubRadius.bubble, style: .continuous))
            }
            note
        }
        .frame(maxWidth: .infinity, alignment: .trailing)
    }
}

extension HubUserBubble where Note == EmptyView {
    public init(_ text: Text) {
        self.init(text) { EmptyView() }
    }
}

/// Occupe toute la colonne, limite son unique enfant a une part de celle-ci et le pose au bord de fin.
struct HubBubbleLayout: Layout {
    var ratio = HubMetrics.bubbleMaxWidthRatio

    /// Largeur proposee a l'enfant ; `nil` tant que la colonne n'a pas de largeur finie.
    static func childWidth(column: CGFloat?, ratio: CGFloat) -> CGFloat? {
        guard let column, column.isFinite else { return nil }
        return max(0, column * ratio)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let child = subviews.first else { return .zero }
        let width = Self.childWidth(column: proposal.width, ratio: ratio)
        let size = child.sizeThatFits(ProposedViewSize(width: width, height: nil))
        guard let column = proposal.width, column.isFinite else { return size }
        return CGSize(width: column, height: size.height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let child = subviews.first else { return }
        let width = Self.childWidth(column: bounds.width, ratio: ratio)
        let size = child.sizeThatFits(ProposedViewSize(width: width, height: nil))
        child.place(at: CGPoint(x: bounds.maxX, y: bounds.minY), anchor: .topTrailing, proposal: ProposedViewSize(size))
    }
}
