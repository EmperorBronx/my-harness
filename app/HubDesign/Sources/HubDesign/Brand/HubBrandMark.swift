import AppKit
import SwiftUI

/// Symbole de la marque (« Orbite Solaire », SPEC C32 et §5) : copie a l'identique de design/logo, masquee en squircle.
///
/// Decoratif par defaut (un titre ou un nom l'accompagne) ; sinon lu « Luina Harness ». Les couleurs ne sont pas inversees par
/// « Inverser les couleurs ».
public struct HubBrandMark: View {
    private let size: CGFloat
    private let isDecorative: Bool

    public init(size: CGFloat, isDecorative: Bool = true) {
        self.size = size
        self.isDecorative = isDecorative
    }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: size * HubMetrics.brandCornerRatio, style: .continuous)
        Group {
            if let symbol = HubBrandAssets.symbol {
                Image(nsImage: symbol).resizable().interpolation(.high).antialiased(true)
            } else {
                shape.fill(HubColor.selection)
            }
        }
        .frame(width: size, height: size)
        .clipShape(shape)
        .accessibilityIgnoresInvertColors()
        .accessibilityElement()
        .accessibilityLabel(Text(verbatim: "Luina Harness"))
        .accessibilityHidden(isDecorative)
    }
}

@MainActor
enum HubBrandAssets {
    /// Fichier embarque dans le bundle de ressources du package.
    nonisolated static var symbolURL: URL? {
        Bundle.module.url(forResource: "luina-l-orbite-solaire", withExtension: "png", subdirectory: "Brand")
    }

    /// Charge une seule fois par processus.
    static let symbol: NSImage? = symbolURL.flatMap { NSImage(contentsOf: $0) }
}
