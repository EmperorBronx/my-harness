import SwiftUI

/// Bandeau flottant (SPEC C31) : verre `HubGlassSurface` (repli opaque sous « Reduire la transparence »), rayon 14, icone de
/// reussite, titre, detail facultatif, action pleine et « Fermer » de 28 x 28. Non temporise, ne prend jamais le focus.
///
/// L'appelant fournit les textes, le bouton d'action (plein : jamais de verre sur verre), la transition d'apparition et le libelle
/// d'accessibilite du conteneur.
public struct HubToast<Actions: View>: View {
    private let title: Text
    private let detail: Text?
    private let closeLabel: Text
    private let onClose: () -> Void
    private let actions: Actions

    public init(title: Text, detail: Text? = nil, closeLabel: Text, onClose: @escaping () -> Void,
                @ViewBuilder actions: () -> Actions) {
        self.title = title
        self.detail = detail
        self.closeLabel = closeLabel
        self.onClose = onClose
        self.actions = actions()
    }

    public var body: some View {
        // Le rayon (14) reste sous la demi-hauteur (24) : les coins « continus » ne herissent pas le contour.
        let shape = RoundedRectangle(cornerRadius: HubRadius.large, style: .continuous)
        HStack(spacing: HubMetrics.toastSpacing) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 16))
                .foregroundStyle(HubColor.ok)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                title
                    .hubFont(HubFont.body.weight(.semibold))
                    .foregroundStyle(HubColor.ink)
                    .fixedSize(horizontal: false, vertical: true)
                if let detail {
                    detail
                        .hubFont(HubFont.help)
                        .foregroundStyle(HubColor.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            actions.fixedSize()
            HubIconButton(systemImage: "xmark", label: closeLabel, size: HubMetrics.minHitTarget, action: onClose)
        }
        .padding(.horizontal, HubMetrics.toastPaddingHorizontal)
        .padding(.vertical, HubMetrics.toastPaddingVertical)
        .hubGlassSurface(.toast, in: shape)
    }
}

#if DEBUG
#Preview("Bandeau flottant, clair") {
    HubComponentCatalogNavigation().preferredColorScheme(.light)
}

#Preview("Bandeau flottant, sombre") {
    HubComponentCatalogNavigation().preferredColorScheme(.dark)
}
#endif
