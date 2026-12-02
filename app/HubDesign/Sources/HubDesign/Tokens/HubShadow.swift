import SwiftUI

/// Ombres multi-couches de la charte (`--shadow-*`, SPEC-SwiftUI §1.7). SwiftUI n'a pas d'extension (`spread`) : approximation
/// `radius = (flou + spread) / 2`. L'anneau CSS `0 0 0 1px` devient un `strokeBorder` de 1 pt (`ring`), pose par le composant.
/// La geometrie differe entre clair et sombre : `layers(for:)`. L'ombre de fenetre appartient au systeme.
public struct HubShadow: Sendable {
    public struct Layer: Sendable, Hashable {
        public let y: CGFloat
        public let radius: CGFloat
        let rgba: HubRGBA

        init(_ y: CGFloat, _ radius: CGFloat, _ rgba: HubRGBA) {
            self.y = y
            self.radius = radius
            self.rgba = rgba
        }

        public var color: Color { Color(nsColor: rgba.nsColor) }
    }

    let light: [Layer]
    let dark: [Layer]
    let ringPair: HubColorPair

    /// Couches a appliquer, de la plus large a la plus proche.
    public func layers(for colorScheme: ColorScheme) -> [Layer] {
        colorScheme == .dark ? dark : light
    }

    /// Couleur de l'anneau d'1 pt (adaptative).
    public var ring: Color { ringPair.color }

    /// Composer, toast.
    public static let glass = HubShadow(
        light: [Layer(14, 13, HubRGBA(0x2A1C2D, 0.15)), Layer(2, 3, HubRGBA(0x2A1C2D, 0.06))],
        dark: [Layer(18, 16, HubRGBA(0x000000, 0.52)), Layer(4, 6, HubRGBA(0x000000, 0.28))],
        ringPair: HubColor.Raw.glassStroke
    )

    /// Inspecteur en superposition (popovers, menus et alertes gardent l'ombre systeme).
    public static let popover = HubShadow(
        light: [Layer(22, 19, HubRGBA(0x2A1C2D, 0.22)), Layer(4, 6, HubRGBA(0x2A1C2D, 0.08))],
        dark: [Layer(24, 23, HubRGBA(0x000000, 0.62)), Layer(6, 8, HubRGBA(0x000000, 0.32))],
        ringPair: HubColorPair(HubRGBA(0x2A1C2D, 0.12), HubRGBA(0xF6EFF5, 0.12))
    )

    /// Cartes.
    public static let card = HubShadow(
        light: [Layer(1, 1, HubRGBA(0x2A1C2D, 0.05))],
        dark: [Layer(1, 1.5, HubRGBA(0x000000, 0.25))],
        ringPair: HubColor.Raw.separator
    )
}
