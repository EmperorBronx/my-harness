import SwiftUI

/// Identite visuelle d'un fournisseur d'IA (SPEC C21). L'association d'un identifiant metier a ce type reste dans l'app.
/// Une couleur de fournisseur n'est jamais seule : le nom est toujours ecrit a cote.
public enum HubProviderKind: Sendable, Hashable, CaseIterable {
    case anthropic
    case gemini
    case openai
    case other

    public var color: Color {
        switch self {
        case .anthropic: HubColor.providerAnthropic
        case .gemini: HubColor.providerGemini
        case .openai: HubColor.providerOpenAI
        case .other: HubColor.ink3
        }
    }
}

/// Monogramme sur fond uni, decoratif (masque a VoiceOver).
public struct HubAvatar: View {
    private let initial: Text
    private let fill: Color
    private let size: CGFloat

    public init(_ initial: Text, fill: Color, size: CGFloat = HubMetrics.providerAvatarSize) {
        self.initial = initial
        self.fill = fill
        self.size = size
    }

    public var body: some View {
        // Rayon et initiale proportionnels au cote (30 pt : rayon 8, initiale 13).
        let scale = size / HubMetrics.providerAvatarSize
        initial
            .font(HubFont.font(HubFont.avatarInitial, size: HubFont.avatarInitial.size * scale))
            .foregroundStyle(HubColor.onProvider)
            .frame(width: size, height: size)
            .background(fill, in: RoundedRectangle(cornerRadius: HubMetrics.providerAvatarRadius * scale, style: .continuous))
            .accessibilityHidden(true)
    }
}

/// Pastille d'un fournisseur : premiere lettre de son nom sur sa couleur.
public struct HubProviderAvatar: View {
    private let kind: HubProviderKind
    private let name: String
    private let size: CGFloat

    public init(_ kind: HubProviderKind, name: String, size: CGFloat = HubMetrics.providerAvatarSize) {
        self.kind = kind
        self.name = name
        self.size = size
    }

    public var body: some View {
        HubAvatar(Text(verbatim: String(name.prefix(1))), fill: kind.color, size: size)
    }
}

/// Point de couleur d'un fournisseur, decoratif : le nom du modele ou du fournisseur suit.
public struct HubProviderDot: View {
    private let kind: HubProviderKind

    public init(_ kind: HubProviderKind) {
        self.kind = kind
    }

    public var body: some View {
        Circle()
            .fill(kind.color)
            .frame(width: HubMetrics.providerDotSize, height: HubMetrics.providerDotSize)
            .accessibilityHidden(true)
    }
}

#if DEBUG
#Preview("Fournisseurs, clair") {
    HubComponentCatalogProviders().preferredColorScheme(.light)
}

#Preview("Fournisseurs, sombre") {
    HubComponentCatalogProviders().preferredColorScheme(.dark)
}
#endif
