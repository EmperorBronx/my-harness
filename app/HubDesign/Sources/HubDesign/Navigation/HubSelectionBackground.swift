import SwiftUI

/// Fond d'un element actif (SPEC C12, C14) : teinte `selection`, rayon 10, barre ambre de 3 pt a gauche, sans contour.
///
/// A poser en `listRowBackground` d'une `List` NATIVE (D3 : la selection systeme est conservee). La barre est decorative : l'etat
/// reste porte par la teinte, le graissage et le trait « selectionne » de VoiceOver.
public struct HubSelectionBackground: View {
    public enum Placement: Sendable, Hashable, CaseIterable {
        /// Barre latérale : barre en retrait de 7 pt.
        case sidebar
        /// Ligne de liste : barre en retrait de 9 pt.
        case row

        var barInset: CGFloat {
            switch self {
            case .sidebar: HubMetrics.activeBarSidebarInset
            case .row: HubMetrics.activeBarRowInset
            }
        }

        var horizontalInset: CGFloat {
            switch self {
            case .sidebar: HubMetrics.sidebarSelectionInset
            case .row: HubMetrics.listSelectionInset
            }
        }
    }

    private let placement: Placement
    private let isSelected: Bool

    public init(_ placement: Placement, isSelected: Bool) {
        self.placement = placement
        self.isSelected = isSelected
    }

    public var body: some View {
        if isSelected {
            RoundedRectangle(cornerRadius: HubRadius.medium, style: .continuous)
                .fill(HubColor.selection)
                .overlay(alignment: .leading) {
                    Capsule()
                        .fill(HubColor.amber)
                        .frame(width: HubMetrics.activeBarWidth)
                        .padding(.vertical, placement.barInset)
                }
                .padding(.horizontal, placement.horizontalInset)
                .accessibilityHidden(true)
        } else {
            Color.clear
        }
    }
}

#if DEBUG
#Preview("Selection, clair") {
    HubComponentCatalogNavigation().preferredColorScheme(.light)
}

#Preview("Selection, sombre") {
    HubComponentCatalogNavigation().preferredColorScheme(.dark)
}
#endif
