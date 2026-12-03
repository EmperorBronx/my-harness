#if DEBUG
import SwiftUI

// Catalogue des composants : outil de developpement, absent des builds Release (scripts/check-release-binary.sh echoue si un
// type `HubComponentCatalog*` figure dans l'app livree). Les textes ci-dessous sont des echantillons `verbatim`, jamais
// presentes a l'utilisateur ; aucun n'imite une cle ou un jeton.

private let longSample = "Texte volontairement long pour vérifier le retour à la ligne : une organisation, un dépôt au nom interminable et un dossier rangé très profondément sur le disque."

/// Toutes les planches, l'une sous l'autre.
public struct HubComponentCatalog: View {
    public init() {}

    public var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                HubComponentCatalogStatuses()
                HubComponentCatalogTags()
                HubComponentCatalogProviders()
                HubComponentCatalogCards()
                HubComponentCatalogBanners()
                HubComponentCatalogComposer()
                HubComponentCatalogConversation()
                HubComponentCatalogSurfaces()
                HubComponentCatalogNavigation()
                HubComponentCatalogForms()
            }
        }
    }
}

private struct HubComponentCatalogSection<Content: View>: View {
    let title: String
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: HubSpace.s3) {
            Text(verbatim: title).hubFont(HubFont.sectionLabel).foregroundStyle(HubColor.ink3)
            content
        }
        .padding(HubSpace.s5)
        .frame(width: 560, alignment: .leading)
        .background(HubColor.listBackground)
    }
}

/// Pastilles de statut et point « en cours ».
public struct HubComponentCatalogStatuses: View {
    public init() {}

    private static let samples: [(HubStatus, String)] = [
        (.success, "Valide"), (.warning, "Dossier introuvable"), (.error, "Invalide"), (.info, "Clonage annulé"),
        (.running, "Test en cours…"), (.stopped, "Arrêtée"), (.interrupted, "Réponse incomplète"),
        (.neutral(symbol: "circle.dashed"), "Non configurée"), (.neutral(symbol: "questionmark.circle"), "Non testée"),
        (.neutral(symbol: "wifi.slash"), "Non vérifiée"), (.neutral(symbol: "pencil"), "Modification en cours"),
    ]

    public var body: some View {
        HubComponentCatalogSection(title: "Statuts") {
            HubFlowLayout(spacing: HubSpace.s2) {
                ForEach(Self.samples, id: \.1) { status, label in
                    HubStatusBadge(status, label: Text(verbatim: label))
                }
            }
            HubStatusBadge(.error, label: Text(verbatim: longSample))
            HStack(spacing: HubSpace.s3) {
                HubRunningDot()
                Text(verbatim: "Génération en cours…").hubFont(HubFont.callout).foregroundStyle(HubColor.ink2)
                HubRunningDot(size: 10, cutout: HubColor.listBackground)
                Text(verbatim: "Sur le rail, détouré").hubFont(HubFont.callout).foregroundStyle(HubColor.ink2)
            }
        }
    }
}

/// Etiquettes, au repos et sur une selection systeme.
public struct HubComponentCatalogTags: View {
    public init() {}

    public var body: some View {
        HubComponentCatalogSection(title: "Étiquettes") {
            tags
            tags
                .environment(\.backgroundProminence, .increased)
                .padding(HubSpace.s2)
                .background(HubColor.accent, in: RoundedRectangle(cornerRadius: HubRadius.medium, style: .continuous))
            HubTag(Text(verbatim: longSample), tone: .project)
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(maxWidth: 140, alignment: .leading)
            HubTag(Text(verbatim: "Rejeté par un fournisseur au dernier envoi. " + longSample), tone: .warning)
        }
    }

    private var tags: some View {
        HubFlowLayout {
            HubTag(Text(verbatim: "Ajouté manuellement"), tone: .manual)
            HubTag(Text(verbatim: "atelier-web"), tone: .project)
            HubTag(Text(verbatim: "Rejeté au dernier envoi"), tone: .warning)
            HubTag(Text(verbatim: "Masqué"), tone: .neutral, systemImage: "eye.slash")
            HubTag(Text(verbatim: "12"), tone: .count)
            HubTag(Text(verbatim: "Bientôt"), tone: .upcoming)
        }
    }
}

/// Avatars et points de fournisseur.
public struct HubComponentCatalogProviders: View {
    public init() {}

    private static let samples: [(HubProviderKind, String)] = [
        (.anthropic, "Anthropic"), (.gemini, "Gemini"), (.openai, "OpenAI"),
        (.other, "Un fournisseur inconnu au nom particulièrement long qui doit revenir à la ligne"),
    ]

    public var body: some View {
        HubComponentCatalogSection(title: "Fournisseurs") {
            ForEach(Self.samples, id: \.1) { kind, name in
                HStack(spacing: HubSpace.s2) {
                    HubProviderAvatar(kind, name: name)
                    HubProviderAvatar(kind, name: name, size: 18)
                    HubProviderDot(kind)
                    Text(verbatim: name).hubFont(HubFont.callout).foregroundStyle(HubColor.ink)
                }
            }
            HStack(spacing: HubSpace.s2) {
                HubAvatar(Text(verbatim: "G"), fill: HubColor.ink2)
                Text(verbatim: "Monogramme neutre").hubFont(HubFont.callout).foregroundStyle(HubColor.ink)
            }
        }
    }
}

/// Cartes.
public struct HubComponentCatalogCards: View {
    public init() {}

    public var body: some View {
        HubComponentCatalogSection(title: "Cartes") {
            HubCard {
                Text(verbatim: "Carte standard").hubFont(HubFont.headline).foregroundStyle(HubColor.ink)
                Text(verbatim: longSample).hubFont(HubFont.callout).foregroundStyle(HubColor.ink2)
            }
            HubCard(.provider) {
                HStack(spacing: 10) {
                    HubProviderAvatar(.anthropic, name: "Anthropic")
                    Text(verbatim: "Anthropic").hubFont(HubFont.title3).foregroundStyle(HubColor.ink)
                    Spacer()
                    HubStatusBadge(.error, label: Text(verbatim: "Invalide"))
                }
                HubBanner(.error, message: Text(verbatim: "Erreur : la vérification a échoué. " + longSample))
            }
            Text(verbatim: "Surface seule, sans marge imposée")
                .hubFont(HubFont.callout)
                .foregroundStyle(HubColor.ink2)
                .padding(HubSpace.s3)
                .frame(maxWidth: .infinity, alignment: .leading)
                .hubCardSurface()
        }
    }
}

/// Bandeaux : cartes, bande et ligne sans titre.
public struct HubComponentCatalogBanners: View {
    public init() {}

    public var body: some View {
        HubComponentCatalogSection(title: "Bandeaux") {
            HubBanner(.warning, title: Text(verbatim: "Dossier introuvable"), message: Text(verbatim: longSample)) {
                Button(action: {}) { Text(verbatim: "Relocaliser…") }.buttonStyle(.borderedProminent)
                Button(action: {}) { Text(verbatim: "Vérifier à nouveau") }
                Button(action: {}) { Text(verbatim: "Retirer le projet de la liste…") }
            }
            HubBanner(.error, title: Text(verbatim: "Clé d’API refusée"), message: Text(verbatim: longSample),
                      footnote: Text(verbatim: "Prochaine tentative possible vers 14 h 05.")) {
                Button(action: {}) { Text(verbatim: "Réessayer") }
            }
            HubBanner(.info, message: Text(verbatim: "Information discrète : un dépôt public se clone sans compte."), detail: {
                Text(verbatim: "Aucun compte configuré.").hubFont(HubFont.caption.weight(.semibold)).foregroundStyle(HubColor.ink2)
            }, actions: { EmptyView() })
            HubBanner(.success, title: Text(verbatim: "Dossier retrouvé"), message: Text(verbatim: "Le projet pointe vers le bon dossier."))
            HubBanner(.interrupted, title: Text(verbatim: "Interrompu"), message: Text(verbatim: "Reprise possible."))
            HubBanner(.error, message: Text(verbatim: "Ligne de résultat en erreur, sans titre."))
            HubBanner(.warning, layout: .strip, message: Text(verbatim: "Bande pleine largeur : " + longSample))
        }
    }
}

#Preview("Catalogue, clair") {
    HubComponentCatalog().frame(width: 560, height: 900).preferredColorScheme(.light)
}

#Preview("Catalogue, sombre") {
    HubComponentCatalog().frame(width: 560, height: 900).preferredColorScheme(.dark)
}
#endif
