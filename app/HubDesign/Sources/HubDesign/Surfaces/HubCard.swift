import SwiftUI

/// Carte de contenu (SPEC C27) : fond eleve, rayon 14, filet d'1 pt et ombre legere. Jamais de verre.
public struct HubCard<Content: View>: View {
    public enum Style: Sendable, Hashable {
        /// Marge 16.
        case standard
        /// Carte d'un fournisseur ou d'un compte : marges 14 x 16, espacement 10.
        case provider

        var insets: EdgeInsets {
            switch self {
            case .standard: EdgeInsets(top: HubSpace.s4, leading: HubSpace.s4, bottom: HubSpace.s4, trailing: HubSpace.s4)
            case .provider: EdgeInsets(top: 14, leading: HubSpace.s4, bottom: 14, trailing: HubSpace.s4)
            }
        }

        var spacing: CGFloat {
            switch self {
            case .standard: HubSpace.s3
            case .provider: 10
            }
        }
    }

    private let style: Style
    private let spacing: CGFloat?
    private let content: Content

    /// - Parameter spacing: espacement vertical, a defaut celui du style.
    public init(_ style: Style = .standard, spacing: CGFloat? = nil, @ViewBuilder content: () -> Content) {
        self.style = style
        self.spacing = spacing
        self.content = content()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: spacing ?? style.spacing) { content }
            .padding(style.insets)
            .frame(maxWidth: .infinity, alignment: .leading)
            .hubCardSurface()
    }
}

private struct HubCardSurface: ViewModifier {
    @Environment(\.colorSchemeContrast) private var contrast

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: HubRadius.large, style: .continuous)
        content
            .background { shape.fill(HubColor.elevated).hubShadow(.card) }
            .overlay {
                shape.strokeBorder(contrast == .increased ? HubColor.separatorStrong : HubShadow.card.ring)
                    .allowsHitTesting(false)
            }
    }
}

extension View {
    /// Surface de carte seule, pour un contenu qui gere ses propres marges (liste de lignes, inspecteur).
    public func hubCardSurface() -> some View {
        modifier(HubCardSurface())
    }
}

#if DEBUG
#Preview("Cartes, clair") {
    HubComponentCatalogCards().preferredColorScheme(.light)
}

#Preview("Cartes, sombre") {
    HubComponentCatalogCards().preferredColorScheme(.dark)
}
#endif
