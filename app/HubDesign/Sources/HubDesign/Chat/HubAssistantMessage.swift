import SwiftUI

/// Reponse de l'IA (SPEC C18) : en-tete (pastille du fournisseur, nom du modele, heure tabulaire) puis le contenu fourni par
/// l'appelant (texte, attente, pastille d'etat). Couche de contenu ; l'appelant compose le libelle d'accessibilite.
public struct HubAssistantMessage<Content: View>: View {
    private let provider: HubProviderKind
    private let name: String
    private let time: String
    private let isHeaderAccessibilityHidden: Bool
    private let content: Content

    /// - Parameters:
    ///   - name: nom du modele, deja pret a afficher.
    ///   - time: heure deja mise en forme.
    ///   - isHeaderAccessibilityHidden: le libelle de l'appelant porte deja le nom et l'heure (conteneur d'accessibilite).
    public init(provider: HubProviderKind, name: String, time: String, isHeaderAccessibilityHidden: Bool = false,
                @ViewBuilder content: () -> Content) {
        self.provider = provider
        self.name = name
        self.time = time
        self.isHeaderAccessibilityHidden = isHeaderAccessibilityHidden
        self.content = content()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: HubSpace.s2) {
            HStack(spacing: 7) {
                HubProviderAvatar(provider, name: name, size: HubMetrics.messageAvatarSize)
                Text(verbatim: name)
                    .hubFont(HubFont.callout.weight(.semibold))
                    .foregroundStyle(HubColor.ink2)
                Text(verbatim: time)
                    .hubFont(HubFont.caption)
                    .foregroundStyle(HubColor.ink3)
            }
            .accessibilityHidden(isHeaderAccessibilityHidden)
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
