import SwiftUI

/// Champ de recherche (SPEC C6, R-C6) : hauteur minimale 32, fond `fieldBackground`, contour `fieldBorder` d'1 pt ; au focus, un
/// anneau de 3 pt decale de 1 S'AJOUTE au contour sans le remplacer.
///
/// L'appelant fournit le `TextField` (invite, focus, Echap, libelle et identifiant restent dans l'app), indique s'il a le focus et
/// si « Effacer » doit paraitre.
public struct HubSearchField<Field: View>: View {
    @Environment(\.colorSchemeContrast) private var contrast
    private let isFocused: Bool
    private let showsClear: Bool
    private let clearLabel: Text
    private let onClear: () -> Void
    private let field: Field

    public init(isFocused: Bool, showsClear: Bool, clearLabel: Text, onClear: @escaping () -> Void,
                @ViewBuilder field: () -> Field) {
        self.isFocused = isFocused
        self.showsClear = showsClear
        self.clearLabel = clearLabel
        self.onClear = onClear
        self.field = field()
    }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: HubRadius.small, style: .continuous)
        HStack(spacing: HubMetrics.searchFieldSpacing) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(HubColor.ink3)
                .accessibilityHidden(true)
            field
                .textFieldStyle(.plain)
                .foregroundStyle(HubColor.ink)
                // L'anneau est dessine autour du conteneur : pas d'anneau systeme en plus.
                .focusEffectDisabled()
            if showsClear {
                HubIconButton(systemImage: "xmark.circle.fill", label: clearLabel, role: .muted,
                              size: HubMetrics.minHitTarget, action: onClear)
            }
        }
        .hubFont(HubFont.body)
        .padding(.horizontal, HubMetrics.searchFieldPadding)
        .frame(minHeight: HubMetrics.fieldMinHeight)
        .background(HubColor.fieldBackground, in: shape)
        .overlay {
            // « Augmenter le contraste » : contour renforce (SPEC §3.1).
            shape.strokeBorder(contrast == .increased ? HubColor.ink3 : HubColor.fieldBorder)
                .allowsHitTesting(false)
        }
        .hubFocusRing(shape, isVisible: isFocused, offset: HubMetrics.focusRingFieldOffset)
    }
}

#if DEBUG
#Preview("Recherche, clair") {
    HubComponentCatalogNavigation().preferredColorScheme(.light)
}

#Preview("Recherche, sombre") {
    HubComponentCatalogNavigation().preferredColorScheme(.dark)
}
#endif
