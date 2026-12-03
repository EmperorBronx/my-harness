import SwiftUI

/// En-tete de panneau (SPEC C13) : contenu opaque (pas de verre), hauteur MINIMALE de 52 pt, titre avec trait « en-tete », actions
/// a droite.
public struct HubPaneHeader<Actions: View>: View {
    private let title: Text
    private let actions: Actions

    public init(_ title: Text, @ViewBuilder actions: () -> Actions) {
        self.title = title
        self.actions = actions()
    }

    public var body: some View {
        HStack(spacing: HubMetrics.paneHeaderSpacing) {
            title
                .hubFont(HubFont.headline)
                .foregroundStyle(HubColor.ink)
                .lineLimit(1)
                .truncationMode(.tail)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: HubSpace.s2)
            actions
        }
        .padding(.horizontal, HubSpace.s3)
        .frame(minHeight: HubMetrics.paneHeaderHeight)
    }
}

#if DEBUG
#Preview("En-tete de panneau, clair") {
    HubComponentCatalogNavigation().preferredColorScheme(.light)
}

#Preview("En-tete de panneau, sombre") {
    HubComponentCatalogNavigation().preferredColorScheme(.dark)
}
#endif
