import SwiftUI

/// Boutons de la charte (SPEC C1) : boutons NATIFS, jamais redessines quand le systeme suffit. L'action primaire garde la teinte de
/// la fenetre ; les actions secondaire et destructive la retirent. Une seule action primaire par zone.
extension View {
    /// Action principale (`.borderedProminent`).
    public func hubPrimary() -> some View { buttonStyle(.borderedProminent) }

    /// Action secondaire (`.bordered`) NEUTRE (`.btn` : texte `fg`). La teinte heritee de la fenetre est retiree : elle ecrirait le
    /// libelle en `accent`, sous 3,5:1 en sombre (R-C3), et `foregroundStyle` ne la remplace pas.
    public func hubSecondary() -> some View { buttonStyle(.bordered).tint(nil) }

    /// Action discrete, sans bord, en `ink2`.
    public func hubGhost() -> some View { buttonStyle(.borderless).foregroundStyle(HubColor.ink2) }

    /// Lien : `accentText` (jamais `accent`, illisible comme texte en sombre, R-C3).
    public func hubLink() -> some View {
        buttonStyle(.link).foregroundStyle(HubColor.accentText).tint(HubColor.accentText)
    }

    /// Primaire ou secondaire selon le contexte.
    @ViewBuilder
    public func hubProminence(_ isPrimary: Bool) -> some View {
        if isPrimary { hubPrimary() } else { hubSecondary() }
    }
}

/// Action destructive : bouton natif a bordure (role `.destructive`), texte `err`, fond `errBackground` au survol.
///
/// L'appelant fournit le libelle (explicite, termine par « … » s'il ouvre une confirmation) et pose raccourci et identifiant.
public struct HubDangerButton<Label: View>: View {
    @Environment(\.controlSize) private var controlSize
    @Environment(\.isEnabled) private var isEnabled
    @State private var hovering = false
    private let action: () -> Void
    private let label: Label

    public init(action: @escaping () -> Void, @ViewBuilder label: () -> Label) {
        self.action = action
        self.label = label()
    }

    public var body: some View {
        Button(role: .destructive, action: action) {
            // La couleur imposee ne s'attenue pas d'elle-meme : opacite de la charte quand le bouton est desactive.
            label.foregroundStyle(HubColor.err).opacity(isEnabled ? 1 : HubMetrics.disabledOpacity)
        }
        .buttonStyle(.bordered)
        .tint(nil)
        .background {
            if hovering && isEnabled { hoverShape.fill(HubColor.errBackground) }
        }
        .onHover { hovering = $0 }
    }

    /// Forme du bouton natif de macOS 26 : capsule pour les grands controles, rectangle arrondi sinon.
    private var hoverShape: AnyShape {
        switch controlSize {
        case .large, .extraLarge: AnyShape(Capsule())
        default: AnyShape(RoundedRectangle(cornerRadius: HubRadius.small, style: .continuous))
        }
    }
}
