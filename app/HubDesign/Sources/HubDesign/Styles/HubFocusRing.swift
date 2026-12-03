import SwiftUI

extension View {
    /// Anneau de focus de la charte (3 pt) : UNIQUEMENT la ou l'app gere elle-meme le focus (composer, recherche). Un controle
    /// focalisable par le systeme garde l'anneau systeme : jamais les deux (SPEC §3.1).
    public func hubFocusRing<S: InsettableShape>(_ shape: S, isVisible: Bool, offset: CGFloat = HubMetrics.focusRingOffset) -> some View {
        overlay {
            if isVisible {
                // `strokeBorder` trace vers l'interieur : la forme est agrandie du decalage ET de l'epaisseur.
                shape.inset(by: -(offset + HubMetrics.focusRingWidth))
                    .strokeBorder(HubColor.focusRing, lineWidth: HubMetrics.focusRingWidth)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
    }
}
