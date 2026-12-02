import SwiftUI

private struct HubShadowModifier: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme
    let shadow: HubShadow

    func body(content: Content) -> some View {
        // Les ombres de la charte ont au plus deux couches.
        let layers = shadow.layers(for: colorScheme)
        let far = layers.first
        let near = layers.count > 1 ? layers[1] : nil
        content
            .shadow(color: far?.color ?? .clear, radius: far?.radius ?? 0, y: far?.y ?? 0)
            .shadow(color: near?.color ?? .clear, radius: near?.radius ?? 0, y: near?.y ?? 0)
    }
}

extension View {
    /// Applique les couches d'une ombre de la charte (l'anneau `shadow.ring` reste a la charge de l'appelant).
    /// A poser sur le fond de la surface, pas sur son contenu.
    public func hubShadow(_ shadow: HubShadow) -> some View {
        modifier(HubShadowModifier(shadow: shadow))
    }
}
