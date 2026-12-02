import SwiftUI

/// Pastille de statut (SPEC C22) : icone (ou point « en cours ») et libelle, toujours ensemble.
///
/// L'icone est decorative. L'appelant pose le libelle d'accessibilite (« Statut : ... ») et l'identifiant.
/// Sous « Augmenter le contraste », la pastille prend un contour.
public struct HubStatusBadge: View {
    @Environment(\.colorSchemeContrast) private var contrast
    private let status: HubStatus
    private let label: Text

    public init(_ status: HubStatus, label: Text) {
        self.status = status
        self.label = label
    }

    public var body: some View {
        HStack(spacing: 5) {
            if let symbol = status.symbol {
                Image(systemName: symbol).accessibilityHidden(true)
            } else {
                HubRunningDot()
            }
            label.fixedSize(horizontal: false, vertical: true)
        }
        .hubFont(HubFont.badge)
        .foregroundStyle(status.foreground)
        .padding(.horizontal, 9)
        .padding(.vertical, 3)
        .background(status.badgeBackground, in: Capsule())
        .overlay {
            if contrast == .increased { Capsule().strokeBorder(status.foreground) }
        }
    }
}

#if DEBUG
#Preview("Pastilles de statut, clair") {
    HubComponentCatalogStatuses().preferredColorScheme(.light)
}

#Preview("Pastilles de statut, sombre") {
    HubComponentCatalogStatuses().preferredColorScheme(.dark)
}
#endif
