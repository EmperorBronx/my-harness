import AppKit
import SwiftUI

/// Valeur brute d'une couleur de la charte : sRGB `0xRRGGBB` et opacite.
struct HubRGBA: Sendable, Hashable {
    let hex: UInt32
    let alpha: Double

    init(_ hex: UInt32, _ alpha: Double = 1) {
        self.hex = hex
        self.alpha = alpha
    }

    var red: Int { Int((hex >> 16) & 0xFF) }
    var green: Int { Int((hex >> 8) & 0xFF) }
    var blue: Int { Int(hex & 0xFF) }

    var nsColor: NSColor {
        NSColor(srgbRed: CGFloat(red) / 255, green: CGFloat(green) / 255, blue: CGFloat(blue) / 255, alpha: CGFloat(alpha))
    }
}

/// Paire claire / sombre d'un jeton semantique.
struct HubColorPair: Sendable, Hashable {
    let light: HubRGBA
    let dark: HubRGBA

    init(_ light: HubRGBA, _ dark: HubRGBA) {
        self.light = light
        self.dark = dark
    }

    /// Couleur adaptative : le systeme choisit selon l'apparence effective (aucun catalogue d'assets a synchroniser).
    var nsColor: NSColor {
        let light = light
        let dark = dark
        return NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? dark.nsColor : light.nsColor
        }
    }

    var color: Color { Color(nsColor: nsColor) }
}
