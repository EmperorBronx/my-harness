import SwiftUI

/// Squelette de liste (SPEC C25) : barres `fieldMuted` de rayon 4, pulsation d'opacite, fixe sous « Reduire les animations ».
///
/// L'appelant decide du moment de l'affichage et en fait UN element d'accessibilite avec son libelle.
public struct HubSkeleton: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var dimmed = false
    private let rows: Int
    private let isFlush: Bool

    /// - Parameter isFlush: dans une carte qui porte deja ses marges (modeles des Reglages) : aucun retrait horizontal.
    public init(rows: Int = 5, isFlush: Bool = false) {
        self.rows = rows
        self.isFlush = isFlush
    }

    public var body: some View {
        VStack(spacing: HubSpace.s4) {
            ForEach(0..<rows, id: \.self) { _ in
                VStack(alignment: .leading, spacing: 6) {
                    bar(width: 150, height: 12)
                    bar(width: nil, height: 10)
                    bar(width: 90, height: 10)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            Spacer(minLength: 0)
        }
        // Aligne sur le texte des lignes qui le remplaceront.
        .padding(.horizontal, isFlush ? 0 : HubSpace.s4)
        .padding(.vertical, HubSpace.s3)
        // Animation limitee a l'opacite : un redimensionnement de la colonne ne doit pas etre anime.
        .animation(reduceMotion ? nil : .easeInOut(duration: HubMotion.pulse).repeatForever(autoreverses: true)) { content in
            content.opacity(dimmed && !reduceMotion ? HubMotion.pulseOpacity : 1)
        }
        .onAppear { dimmed = true }
    }

    private func bar(width: CGFloat?, height: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: HubMetrics.skeletonRadius, style: .continuous)
            .fill(HubColor.fieldMuted)
            .frame(width: width, height: height)
    }
}

#if DEBUG
#Preview("Squelette, clair") {
    HubComponentCatalogNavigation().preferredColorScheme(.light)
}

#Preview("Squelette, sombre") {
    HubComponentCatalogNavigation().preferredColorScheme(.dark)
}
#endif
