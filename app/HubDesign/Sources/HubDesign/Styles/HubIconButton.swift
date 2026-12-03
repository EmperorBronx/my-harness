import SwiftUI

// Bouton icone (SPEC C2) : 32 x 32, rayon 6, glyphe 15, fond `hover` au survol, appui a 0,97, opacite 0,48 desactive. L'anneau de
// focus reste celui du systeme. Le style s'applique a un `Button`, a un `Toggle(.button)` et a un `Menu` en `.menuStyle(.button)` :
// les roles d'accessibilite natifs sont conserves.

/// Teinte d'un bouton icone.
public enum HubIconRole: Sendable, Hashable, CaseIterable {
    /// Action courante : `ink2`, `ink` au survol.
    case secondary
    /// Action principale d'un en-tete : `accentText`.
    case primary
    /// Action discrete dans un champ (« Effacer ») : `ink3`.
    case muted
}

/// Etiquette d'un bouton icone : le titre reste le nom accessible, seul le symbole est dessine.
public struct HubIconLabel: View {
    private let title: Text
    private let systemImage: String

    public init(_ title: Text, systemImage: String) {
        self.title = title
        self.systemImage = systemImage
    }

    public var body: some View {
        Label {
            title
        } icon: {
            Image(systemName: systemImage)
        }
        .labelStyle(.iconOnly)
    }
}

/// Bouton icone complet : nom accessible et infobulle identiques. Pour une infobulle ou un indice distincts, appliquer
/// `.buttonStyle(.hubIcon())` a un `Button` portant un `HubIconLabel`.
public struct HubIconButton: View {
    private let systemImage: String
    private let label: Text
    private let role: HubIconRole
    private let size: CGFloat
    private let action: () -> Void

    /// - Parameter size: cote de la cible, au moins `HubMetrics.minHitTarget`.
    public init(systemImage: String, label: Text, role: HubIconRole = .secondary, size: CGFloat = HubMetrics.iconButtonSize,
                action: @escaping () -> Void) {
        self.systemImage = systemImage
        self.label = label
        self.role = role
        self.size = size
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            HubIconLabel(label, systemImage: systemImage)
        }
        .buttonStyle(.hubIcon(role, size: size))
        .accessibilityLabel(label)
        .help(label)
    }
}

public struct HubIconButtonStyle: ButtonStyle {
    private let role: HubIconRole
    private let size: CGFloat

    public init(_ role: HubIconRole = .secondary, size: CGFloat = HubMetrics.iconButtonSize) {
        self.role = role
        self.size = max(size, HubMetrics.minHitTarget)
    }

    public func makeBody(configuration: Configuration) -> some View {
        HubIconButtonBody(configuration: configuration, role: role, size: size)
    }
}

extension ButtonStyle where Self == HubIconButtonStyle {
    public static func hubIcon(_ role: HubIconRole = .secondary, size: CGFloat = HubMetrics.iconButtonSize) -> HubIconButtonStyle {
        HubIconButtonStyle(role, size: size)
    }
}

/// Decision d'apparence, separee de la vue pour etre verifiee sans souris.
struct HubIconAppearance: Equatable {
    let glyph: Color
    let fill: Color
    let opacity: Double
    let glyphSize: CGFloat

    init(role: HubIconRole, size: CGFloat, isEnabled: Bool, isHovering: Bool) {
        let hovered = isHovering && isEnabled
        glyph = switch role {
        case .primary: HubColor.accentText
        case .secondary: hovered ? HubColor.ink : HubColor.ink2
        case .muted: hovered ? HubColor.ink : HubColor.ink3
        }
        fill = hovered ? HubColor.hover : .clear
        opacity = isEnabled ? 1 : HubMetrics.disabledOpacity
        glyphSize = size >= HubMetrics.iconButtonSize ? HubMetrics.iconGlyphSize : HubMetrics.iconCompactGlyphSize
    }
}

private struct HubIconButtonBody: View {
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hovering = false
    let configuration: ButtonStyle.Configuration
    let role: HubIconRole
    let size: CGFloat

    var body: some View {
        let appearance = HubIconAppearance(role: role, size: size, isEnabled: isEnabled, isHovering: hovering)
        let shape = RoundedRectangle(cornerRadius: HubRadius.small, style: .continuous)
        configuration.label
            .font(.system(size: appearance.glyphSize))
            .foregroundStyle(appearance.glyph)
            .frame(width: size, height: size)
            .background(appearance.fill, in: shape)
            .contentShape(Rectangle())
            .opacity(appearance.opacity)
            .scaleEffect(HubMotion.pressScale(isPressed: configuration.isPressed, reduceMotion: reduceMotion))
            .animation(HubMotion.animation(HubMotion.easeOut(duration: HubMotion.press), reduceMotion: reduceMotion),
                       value: configuration.isPressed)
            .onHover { hovering = $0 }
    }
}

#if DEBUG
#Preview("Coque et listes, clair") {
    HubComponentCatalogNavigation().preferredColorScheme(.light)
}

#Preview("Coque et listes, sombre") {
    HubComponentCatalogNavigation().preferredColorScheme(.dark)
}
#endif
