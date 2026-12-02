import SwiftUI
import HubCore
import HubDesign

/// Fil de messages : colonne de lecture centree, collee en bas pendant le streaming.
struct ThreadView: View {
    @Environment(AppState.self) private var app
    let conversation: ConversationSnapshot

    var body: some View {
        let chat = app.chat
        let live = chat.live[conversation.id]
        let modelName = chat.modelName(for: conversation.summary)
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 22) {
                if conversation.messages.isEmpty && live == nil {
                    EmptyStateView(
                        systemImage: "text.bubble",
                        title: "Par quoi commençons-nous ?",
                        message: "Écrivez votre premier message ci-dessous."
                    )
                    .frame(height: 300)
                    .accessibilityIdentifier("empty-new-chat")
                }
                ForEach(conversation.messages) { message in
                    MessageView(
                        message: message,
                        modelName: modelName,
                        providerID: conversation.summary.providerID,
                        live: live?.assistantID == message.id ? live : nil,
                        unprocessedBy: unprocessedProvider(for: message, in: conversation)
                    )
                }
                if let failure = chat.failure(for: conversation) {
                    StatusBannerView(
                        failure: failure,
                        providerName: chat.providerName(conversation.summary.providerID),
                        hasPartialText: conversation.messages.last.map { $0.role == .assistant && !$0.text.isEmpty } ?? false,
                        partialText: conversation.messages.last?.text ?? "",
                        model: chat.managedModel(for: conversation.summary),
                        modelID: conversation.summary.modelID
                    )
                } else if chat.canRetryLast(in: conversation), let last = conversation.messages.last,
                          last.role == .user || last.status == .cancelled {
                    // Arret par l'utilisateur : pastille « Arretee » (sur le message partiel, ou ici s'il n'y en a pas) + Reessayer.
                    // « Continuer » n'est pas implemente (voir ARCHITECTURE.md).
                    HStack {
                        if last.role == .user {
                            HubStatusBadge(.stopped, label: Text("Arrêtée"))
                                .accessibilityElement(children: .combine)
                        }
                        Button("Réessayer") { chat.retry() }
                            .accessibilityLabel("Réessayer la dernière réponse")
                            .accessibilityIdentifier("retry-after-stop")
                    }
                }
            }
            .frame(maxWidth: Theme.readingWidth, alignment: .leading)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 24)
            .padding(.vertical, 20)
        }
        .defaultScrollAnchor(.bottom)
        .defaultScrollAnchor(.bottom, for: .sizeChanges)
        .scrollEdgeEffectStyle(.soft, for: .bottom)
        .accessibilityLabel("Messages de la conversation")
        .accessibilityIdentifier("thread")
    }
}

extension ThreadView {
    /// Nom du fournisseur si ce message utilisateur n'a pas ete traite (modele introuvable) : etiquette « Non traité par … ».
    fileprivate func unprocessedProvider(for message: MessageSnapshot, in conversation: ConversationSnapshot) -> String? {
        let chat = app.chat
        guard message.role == .user, message.id == conversation.messages.last(where: { $0.role == .user })?.id,
              let failure = chat.failure(for: conversation), case .modelNotFound = failure.kind else { return nil }
        return chat.providerName(conversation.summary.providerID)
    }
}

struct MessageView: View {
    let message: MessageSnapshot
    let modelName: String
    let providerID: ProviderID
    let live: ChatModel.Live?
    var unprocessedBy: String?
    @ScaledMetric(relativeTo: .body) private var proseSize = Theme.proseSize

    var body: some View {
        switch message.role {
        case .user: userBubble
        case .assistant: assistant
        case .system: EmptyView()
        }
    }

    private var time: String { message.createdAt.formatted(date: .omitted, time: .shortened) }

    private var userBubble: some View {
        VStack(alignment: .trailing, spacing: 4) {
            HStack {
                Spacer(minLength: 60)
                Text(message.text)
                    .font(.system(size: proseSize))
                    .lineSpacing(proseSize * 0.12)
                    .foregroundStyle(Theme.onAccent)
                    .textSelection(.enabled)
                    .padding(.horizontal, 15)
                    .padding(.vertical, 10)
                    .background(
                        Theme.userBubble,
                        in: UnevenRoundedRectangle(
                            topLeadingRadius: Theme.Radius.bubble, bottomLeadingRadius: Theme.Radius.bubble,
                            bottomTrailingRadius: 5, topTrailingRadius: Theme.Radius.bubble
                        )
                    )
            }
            if let unprocessedBy {
                Label("Non traité par \(unprocessedBy)", systemImage: "info.circle")
                    .hubFont(HubFont.caption.proportional())
                    .foregroundStyle(Theme.ink2)
                    .accessibilityIdentifier("message-unprocessed")
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(unprocessedBy.map { Text("Vous, \(time). \(message.text). Non traité par \($0)") } ?? Text("Vous, \(time). \(message.text)"))
        .accessibilityIdentifier("message-user")
    }

    @ViewBuilder
    private var assistant: some View {
        // Une reponse en echec sans texte n'est pas affichee : le bandeau porte l'information.
        if message.status == .failed && message.text.isEmpty {
            EmptyView()
        } else {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 7) {
                    HubProviderAvatar(HubProviderKind(providerID), name: modelName, size: 18)
                    Text(verbatim: modelName).font(.callout.weight(.semibold)).foregroundStyle(Theme.ink2)
                    Text(time).font(.caption).monospacedDigit().foregroundStyle(Theme.ink3)
                }
                if let live {
                    if live.text.isEmpty {
                        HStack(spacing: 8) {
                            HubRunningDot()
                            Text("\(modelName) prépare une réponse…").hubFont(HubFont.body).foregroundStyle(Theme.ink2)
                        }
                    } else {
                        // Pendant le streaming : texte brut + curseur ambre fixe (pas de clignotement, SPEC 8.3 : Reduce Motion par construction).
                        // Le point « en cours » pulse, sauf sous « Reduire les animations » (porte par `HubRunningDot`).
                        Text(streamingText(live.text))
                            .font(.system(size: proseSize))
                            .lineSpacing(proseSize * Theme.readingLineSpacing / Theme.proseSize)
                            .foregroundStyle(Theme.ink)
                            .textSelection(.enabled)
                        HStack(spacing: 8) {
                            HubRunningDot()
                            Text("Génération en cours…").hubFont(HubFont.callout).foregroundStyle(Theme.ink2)
                        }
                    }
                } else {
                    MessageContentView(text: message.text)
                    if message.status == .cancelled {
                        HubStatusBadge(.stopped, label: Text("Arrêtée"))
                    } else if message.status == .failed {
                        HubStatusBadge(.interrupted, label: Text("Réponse incomplète"))
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(accessibilityText)
            .accessibilityIdentifier("message-assistant")
        }
    }

    /// Texte en cours de flux suivi du curseur ambre (decoratif : l'etat est porte par « Génération en cours… »).
    private func streamingText(_ text: String) -> AttributedString {
        var caret = AttributedString("\u{258D}")
        caret.foregroundColor = Theme.amber
        return AttributedString(text) + caret
    }

    private var accessibilityText: Text {
        // Libelle stable pendant le flux (sinon VoiceOver relit le texte entier a chaque jeton) ; texte complet a la fin.
        if live != nil { return Text("\(modelName), réponse en cours") }
        if message.status == .failed { return Text("\(modelName), réponse incomplète. \(message.text)") }
        if message.status == .cancelled { return Text("\(modelName), \(time), arrêtée. \(message.text)") }
        return Text("\(modelName), \(time). \(message.text)")
    }
}
