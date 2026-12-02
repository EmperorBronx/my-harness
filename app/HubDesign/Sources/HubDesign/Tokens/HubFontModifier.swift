import SwiftUI

private struct HubFontModifier: ViewModifier {
    let style: HubFont.Style
    @ScaledMetric private var size: CGFloat

    init(style: HubFont.Style) {
        self.style = style
        _size = ScaledMetric(wrappedValue: style.size, relativeTo: style.relativeTo)
    }

    func body(content: Content) -> some View {
        content
            .font(HubFont.font(style, size: size))
            .tracking(style.tracking)
            .lineSpacing(style.lineSpacing)
            // Transformation (et non `.textCase(nil)`) : un role sans majuscules ne touche pas au reglage herite.
            .transformEnvironment(\.textCase) { value in
                if style.isUppercase { value = .uppercase }
            }
    }
}

extension View {
    /// Applique un role typographique de la charte : police, approche, interligne, majuscules et mise a l'echelle.
    public func hubFont(_ style: HubFont.Style) -> some View {
        modifier(HubFontModifier(style: style))
    }

    /// Chiffres de chasse egale (heures, dates, compteurs, durees, pourcentages).
    public func hubTabular() -> some View {
        monospacedDigit()
    }
}
