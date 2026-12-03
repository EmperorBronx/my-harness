import SwiftUI

/// Indicateur d'une pastille de rail (SPEC C15) : forme distincte pour chaque etat, jamais la couleur seule.
public enum HubRailIndicator: Sendable, Hashable, CaseIterable {
    /// Point ambre, detoure (fixe sous « Reduire les animations »).
    case running
    /// Octogone `err`.
    case error
    /// Triangle `warn`, renforce par un contour `warn`.
    case warning

    /// Variante pleine, toleree pour un indicateur de 11 pt (SPEC §3.3) ; `nil` : le point « en cours ».
    var symbol: String? {
        switch self {
        case .running: nil
        case .error: "xmark.octagon.fill"
        case .warning: "exclamationmark.triangle.fill"
        }
    }
}

/// Pastille de la liste reduite (SPEC C15) : cercle de 32 pt dans une cible de 44 x 40, initiale, indicateur en haut a droite.
///
/// L'appelant fournit l'initiale, le libelle d'accessibilite complet (etat compris), le trait de selection, l'infobulle, le menu
/// contextuel et l'identifiant. Le detourage de l'indicateur suppose le fond `listBackground`.
public struct HubRailPill: View {
    private let initial: Text
    private let isSelected: Bool
    private let indicator: HubRailIndicator?
    private let action: () -> Void

    public init(initial: Text, isSelected: Bool, indicator: HubRailIndicator? = nil, action: @escaping () -> Void) {
        self.initial = initial
        self.isSelected = isSelected
        self.indicator = indicator
        self.action = action
    }

    public var body: some View {
        Button(action: action) { initial }
            .buttonStyle(HubRailPillStyle(isSelected: isSelected, indicator: indicator))
    }
}

/// Decision d'apparence, separee de la vue pour etre verifiee sans souris ni reglages systeme.
struct HubRailAppearance: Equatable {
    let fill: Color
    let stroke: Color
    let strokeWidth: CGFloat
    let text: Color
    let weight: HubFont.Weight

    init(isSelected: Bool, indicator: HubRailIndicator?, increasedContrast: Bool) {
        fill = isSelected ? HubColor.selection : HubColor.elevated
        text = isSelected ? HubColor.accentText : HubColor.ink2
        weight = isSelected ? .bold : .semibold
        if isSelected {
            stroke = increasedContrast ? HubColor.ink : HubColor.accent
            strokeWidth = increasedContrast ? HubMetrics.railContrastStrokeWidth : HubMetrics.railSelectedStrokeWidth
        } else {
            stroke = indicator == .warning ? HubColor.warn : (increasedContrast ? HubColor.separatorStrong : HubColor.separator)
            strokeWidth = increasedContrast ? HubMetrics.railSelectedStrokeWidth : HubMetrics.railStrokeWidth
        }
    }
}

private struct HubRailPillStyle: ButtonStyle {
    let isSelected: Bool
    let indicator: HubRailIndicator?

    func makeBody(configuration: Configuration) -> some View {
        HubRailPillBody(configuration: configuration, isSelected: isSelected, indicator: indicator)
    }
}

private struct HubRailPillBody: View {
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hovering = false
    let configuration: ButtonStyle.Configuration
    let isSelected: Bool
    let indicator: HubRailIndicator?

    var body: some View {
        let appearance = HubRailAppearance(isSelected: isSelected, indicator: indicator, increasedContrast: contrast == .increased)
        let size = HubMetrics.railPillSize
        configuration.label
            .hubFont(HubFont.railInitial.weight(appearance.weight))
            .foregroundStyle(appearance.text)
            .frame(width: size, height: size)
            .background {
                Circle().fill(appearance.fill)
                if hovering { Circle().fill(HubColor.hover) }
            }
            .overlay { Circle().strokeBorder(appearance.stroke, lineWidth: appearance.strokeWidth) }
            .overlay(alignment: .topTrailing) { mark }
            .scaleEffect(HubMotion.pressScale(isPressed: configuration.isPressed, reduceMotion: reduceMotion))
            .animation(HubMotion.animation(HubMotion.easeOut(duration: HubMotion.press), reduceMotion: reduceMotion),
                       value: configuration.isPressed)
            .frame(width: HubMetrics.railTargetSize.width, height: HubMetrics.railTargetSize.height)
            .contentShape(Rectangle())
            .onHover { hovering = $0 }
    }

    @ViewBuilder
    private var mark: some View {
        if let indicator {
            if let symbol = indicator.symbol {
                Image(systemName: symbol)
                    .font(.system(size: 11))
                    .foregroundStyle(indicator == .warning ? HubColor.warn : HubColor.err)
                    .background(Circle().fill(HubColor.listBackground).padding(-2))
                    .offset(x: 3, y: -3)
                    .accessibilityHidden(true)
            } else {
                HubRunningDot(size: HubMetrics.railDotSize, cutout: HubColor.listBackground)
                    .offset(x: 1, y: -1)
            }
        }
    }
}

#if DEBUG
#Preview("Rail, clair") {
    HubComponentCatalogNavigation().preferredColorScheme(.light)
}

#Preview("Rail, sombre") {
    HubComponentCatalogNavigation().preferredColorScheme(.dark)
}
#endif
