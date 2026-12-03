#if DEBUG
import SwiftUI

// Planches des composants de la conversation et des surfaces. Memes regles que `HubComponentCatalog.swift` : outil de
// developpement, absent des builds Release, echantillons `verbatim` jamais presentes a l'utilisateur.

private let longSample = "Texte volontairement long pour vérifier le retour à la ligne : une organisation, un dépôt au nom interminable et un dossier rangé très profondément sur le disque."

private struct CatalogChatSection<Content: View>: View {
    let title: String
    var background = HubColor.contentBackground
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: HubSpace.s3) {
            HubSectionLabel(Text(verbatim: title))
            content
        }
        .padding(HubSpace.s5)
        .frame(width: 640, alignment: .leading)
        .background(background)
    }
}

/// Composer (vide, saisie, generation) et boutons d'envoi.
public struct HubComponentCatalogComposer: View {
    public init() {}

    public var body: some View {
        CatalogChatSection(title: "Saisie") {
            composer(Text(verbatim: "Écrire un message…").foregroundStyle(HubColor.ink3), mode: .send, enabled: false, focused: false)
            composer(Text(verbatim: "Compare les performances de SwiftData et SQLite en local."), mode: .send, enabled: true, focused: true)
            composer(Text(verbatim: longSample + " " + longSample), mode: .stop, enabled: true, focused: false)
            HStack(spacing: HubSpace.s3) {
                HubSendButton(.send) {}
                HubSendButton(.send) {}.disabled(true)
                HubSendButton(.stop) {}
            }
        }
    }

    private func composer(_ text: some View, mode: HubSendButton.Mode, enabled: Bool, focused: Bool) -> some View {
        HubComposer(isFocused: focused) {
            text.fixedSize(horizontal: false, vertical: true)
        } trailing: {
            HubSendButton(mode) {}.disabled(!enabled)
        }
    }
}

/// Bulle, en-tete de reponse, curseur, bloc de code, selecteur.
public struct HubComponentCatalogConversation: View {
    public init() {}

    private var code: AttributedString {
        var comment = AttributedString("// Plafond : 3 -> 4 != 5\n")
        comment.foregroundColor = HubColor.tokenComment
        var keyword = AttributedString("let")
        keyword.foregroundColor = HubColor.tokenKeyword
        var string = AttributedString("\"texte\"")
        string.foregroundColor = HubColor.tokenString
        return comment + keyword + AttributedString(" name = ") + string
    }

    public var body: some View {
        CatalogChatSection(title: "Conversation") {
            HubUserBubble(Text(verbatim: "Court"))
            HubUserBubble(Text(verbatim: longSample)) {
                Text(verbatim: "Non traité").hubFont(HubFont.caption.proportional()).foregroundStyle(HubColor.ink2)
            }
            HubAssistantMessage(provider: .anthropic, name: "Claude Sonnet", time: "14:32") {
                HubStreamingText(longSample)
            }
            HubCodeCard(language: Text(verbatim: "swift"), code: code) {
                Button(action: {}) {
                    Label { Text(verbatim: "Copier") } icon: { Image(systemName: "doc.on.doc") }
                }
                .buttonStyle(HubCodeCopyButtonStyle(isCopied: false))
                Button(action: {}) {
                    Label { Text(verbatim: "Copié") } icon: { Image(systemName: "checkmark") }
                }
                .buttonStyle(HubCodeCopyButtonStyle(isCopied: true))
            }
            VStack(alignment: .leading, spacing: 2) {
                HubPickerGroupHeader(provider: .anthropic, name: Text(verbatim: "Anthropic"))
                HubPickerRow(Text(verbatim: "Claude Sonnet"), isSelected: true) {} detail: {
                    EmptyView()
                } accessory: {
                    HubTag(Text(verbatim: "Ajouté manuellement"), tone: .manual)
                }
                HubPickerGroupHeader(provider: .gemini, name: Text(verbatim: "Gemini"), showsSeparator: true)
                HubPickerRow(Text(verbatim: "Gemini Pro"), isSelected: false) {} detail: {
                    Text(verbatim: "gemini-pro-experimental").hubFont(HubFont.codeMeta).foregroundStyle(HubColor.ink3)
                } accessory: {
                    EmptyView()
                }
            }
            .padding(6)
            // Comme dans un popover : au moins la largeur de la charte, davantage si une ligne le demande.
            .frame(minWidth: HubMetrics.popoverWidth)
            .fixedSize(horizontal: true, vertical: false)
        }
    }
}

/// Etats vides, informations, confirmation, boutons et marque.
public struct HubComponentCatalogSurfaces: View {
    public init() {}

    public var body: some View {
        CatalogChatSection(title: "Surfaces") {
            HubEmptyState(.brand, title: Text(verbatim: "Par quoi commençons-nous ?"), message: Text(verbatim: longSample)) {
                Button(action: {}) { Text(verbatim: "Nouvelle conversation") }.hubPrimary()
            }
            .frame(height: 260)
            HubEmptyState(.symbol("magnifyingglass"), title: Text(verbatim: "Aucun résultat"),
                          message: Text(verbatim: "Aucun élément ne correspond."), isCompact: true) { EmptyView() }
                .frame(height: 170)
            HubInfoList {
                HubInfoRow(Text(verbatim: "Fournisseur"), value: "Anthropic") { HubProviderDot(.anthropic) }
                HubInfoRow(Text(verbatim: "Messages"), value: "12", isTabular: true)
                HubInfoRow(Text(verbatim: "Dossier"), value: "~/Developer/une-organisation/un-depot-au-nom-vraiment-interminable")
            }
            .frame(width: 250)
            HubConfirmDialog(title: "Supprimer la conversation ?", message: "Cette action est définitive.") {
                Button(action: {}) { Text(verbatim: "Annuler").frame(maxWidth: .infinity) }.hubPrimary()
                HubDangerButton(action: {}) { Text(verbatim: "Supprimer").frame(maxWidth: .infinity) }
            }
            .controlSize(.large)
            HStack(spacing: HubSpace.s3) {
                Button(action: {}) { Text(verbatim: "Primaire") }.hubPrimary()
                Button(action: {}) { Text(verbatim: "Secondaire") }.hubSecondary()
                Button(action: {}) { Text(verbatim: "Discret") }.hubGhost()
                Button(action: {}) { Text(verbatim: "Lien") }.hubLink()
                HubDangerButton(action: {}) { Text(verbatim: "Supprimer…") }
                HubBrandMark(size: 56, isDecorative: false)
            }
        }
    }
}

#Preview("Saisie, clair") {
    HubComponentCatalogComposer().preferredColorScheme(.light)
}

#Preview("Saisie, sombre") {
    HubComponentCatalogComposer().preferredColorScheme(.dark)
}

#Preview("Conversation, clair") {
    HubComponentCatalogConversation().preferredColorScheme(.light)
}

#Preview("Conversation, sombre") {
    HubComponentCatalogConversation().preferredColorScheme(.dark)
}

#Preview("Surfaces, clair") {
    HubComponentCatalogSurfaces().preferredColorScheme(.light)
}

#Preview("Surfaces, sombre") {
    HubComponentCatalogSurfaces().preferredColorScheme(.dark)
}
#endif
