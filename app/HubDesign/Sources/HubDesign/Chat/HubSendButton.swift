import SwiftUI

/// Bouton Envoyer / Arreter du composer (SPEC C11) : cercle PLEIN de 30 pt, jamais de verre. Les deux modes different par la forme
/// (fleche, carre) et pas seulement par la couleur.
///
/// L'appelant pose libelle d'accessibilite, indice, identifiant, infobulle et desactivation.
public struct HubSendButton: View {
    public enum Mode: Sendable, Hashable, CaseIterable {
        case send
        case stop

        public var symbol: String {
            switch self {
            case .send: "arrow.up"
            case .stop: "stop.fill"
            }
        }
    }

    private let mode: Mode
    private let action: () -> Void

    public init(_ mode: Mode, action: @escaping () -> Void) {
        self.mode = mode
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            Image(systemName: mode.symbol)
        }
        .buttonStyle(HubSendButtonStyle(mode: mode))
    }
}

/// Fond et glyphe selon le mode et l'etat.
struct HubSendAppearance: Equatable {
    let fill: Color
    let glyph: Color

    init(mode: HubSendButton.Mode, isEnabled: Bool, isHovering: Bool) {
        if !isEnabled {
            fill = HubColor.active
            glyph = HubColor.ink3
        } else if mode == .stop {
            fill = HubColor.err
            glyph = HubColor.onError
        } else {
            fill = isHovering ? HubColor.accentHover : HubColor.accent
            glyph = HubColor.onAccent
        }
    }
}

private struct HubSendButtonStyle: ButtonStyle {
    let mode: HubSendButton.Mode

    func makeBody(configuration: Configuration) -> some View {
        HubSendButtonBody(mode: mode, configuration: configuration)
    }
}

private struct HubSendButtonBody: View {
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityShowBorders) private var showBorders
    @Environment(\.colorSchemeContrast) private var contrast
    @State private var hovering = false
    let mode: HubSendButton.Mode
    let configuration: ButtonStyleConfiguration

    var body: some View {
        let appearance = HubSendAppearance(mode: mode, isEnabled: isEnabled, isHovering: hovering)
        configuration.label
            .font(.system(size: 13, weight: .bold))
            .foregroundStyle(appearance.glyph)
            .frame(width: HubMetrics.composerSendSize, height: HubMetrics.composerSendSize)
            .background(appearance.fill, in: Circle())
            .overlay {
                // Etat desactive : fond tres pale, contourne quand l'utilisateur demande des bords ou plus de contraste.
                if !isEnabled && (showBorders || contrast == .increased) { Circle().strokeBorder(HubColor.fieldBorder) }
            }
            .contentShape(Circle())
            .scaleEffect(HubMotion.pressScale(isPressed: configuration.isPressed, reduceMotion: reduceMotion))
            .animation(HubMotion.animation(HubMotion.easeOut(duration: HubMotion.press), reduceMotion: reduceMotion),
                       value: configuration.isPressed)
            .onHover { hovering = $0 }
    }
}
