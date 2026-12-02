import SwiftUI

/// Point ambre « en cours » (SPEC C25) : pulsation d'opacite, fixe sous « Reduire les animations ».
///
/// Toujours accompagne d'un libelle, ou inclus dans le libelle de son parent : le point est masque a VoiceOver.
public struct HubRunningDot: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var dimmed = false
    private let size: CGFloat
    private let cutout: Color?

    /// - Parameters:
    ///   - size: cote du point, detourage compris.
    ///   - cutout: couleur du fond a detourer, pour un point pose sur une pastille (rail de liste reduite).
    public init(size: CGFloat = HubMetrics.runningDotSize, cutout: Color? = nil) {
        self.size = size
        self.cutout = cutout
    }

    public var body: some View {
        // Animation limitee a l'opacite (`animation(_:body:)`) : un `phaseAnimator` animerait aussi les deplacements, et le point
        // trainerait derriere son libelle quand le texte du dessus gagne une ligne pendant le streaming.
        dot
            .animation(reduceMotion ? nil : .easeInOut(duration: HubMotion.pulse).repeatForever(autoreverses: true)) { content in
                content.opacity(dimmed && !reduceMotion ? HubMotion.pulseOpacity : 1)
            }
            .onAppear { dimmed = true }
            .accessibilityHidden(true)
    }

    private var dot: some View {
        Circle()
            .fill(HubColor.amber)
            .frame(width: size, height: size)
            .overlay {
                if let cutout { Circle().strokeBorder(cutout, lineWidth: 2) }
            }
    }
}

#if DEBUG
#Preview("Point en cours, clair") {
    HubComponentCatalogStatuses().preferredColorScheme(.light)
}

#Preview("Point en cours, sombre") {
    HubComponentCatalogStatuses().preferredColorScheme(.dark)
}
#endif
