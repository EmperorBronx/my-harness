import SwiftUI

/// Zone de saisie flottante (SPEC C10) : capsule en verre, largeur de lecture, anneau de focus de 3 pt.
///
/// L'appelant fournit le champ (logique clavier, libelles, identifiants restent dans l'app) et le bouton d'envoi, et indique si le
/// champ a le focus.
public struct HubComposer<Field: View, Trailing: View>: View {
    private let isFocused: Bool
    private let field: Field
    private let trailing: Trailing

    public init(isFocused: Bool, @ViewBuilder field: () -> Field, @ViewBuilder trailing: () -> Trailing) {
        self.isFocused = isFocused
        self.field = field()
        self.trailing = trailing()
    }

    public var body: some View {
        // Coins circulaires : sur une ligne, le rayon atteint la demi-hauteur et des coins « continus » herissent le contour de
        // pointes aux extremites (constate au rendu).
        let shape = RoundedRectangle(cornerRadius: HubRadius.capsule, style: .circular)
        HStack(alignment: .bottom, spacing: HubSpace.s2) {
            field
                .textFieldStyle(.plain)
                .hubFont(HubFont.composerInput)
                .foregroundStyle(HubColor.ink)
                // L'anneau est dessine autour de la capsule : pas d'anneau systeme en plus.
                .focusEffectDisabled()
                // Une seule ligne : centree sur le bouton ; plusieurs : le bouton reste en bas.
                .frame(maxWidth: .infinity, minHeight: HubMetrics.composerSendSize, alignment: .leading)
            trailing
        }
        .padding(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 10))
        .hubGlassSurface(.composer, in: shape)
        .hubFocusRing(shape, isVisible: isFocused)
        .frame(maxWidth: HubMetrics.readingWidth)
    }
}
