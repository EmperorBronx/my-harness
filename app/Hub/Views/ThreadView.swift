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
            LazyVStack(alignment: .leading, spacing: HubSpace.s5) {
                if conversation.messages.isEmpty && live == nil {
                    EmptyStateView(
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
                            .hubSecondary()
                            .accessibilityLabel("Réessayer la dernière réponse")
                            .accessibilityIdentifier("retry-after-stop")
                    }
                }
            }
            .frame(maxWidth: HubMetrics.readingWidth, alignment: .leading)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, HubSpace.s6)
            .padding(.vertical, HubSpace.s5)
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

    var body: some View {
        switch message.role {
        case .user: userBubble
        case .assistant: assistant
        case .system: EmptyView()
        }
    }

    private var time: String { message.createdAt.formatted(date: .omitted, time: .shortened) }

    private var userBubble: some View {
        HubUserBubble(Text(message.text)) {
            if let unprocessedBy {
                Label("Non traité par \(unprocessedBy)", systemImage: "info.circle")
                    .hubFont(HubFont.caption.proportional())
                    .foregroundStyle(HubColor.ink2)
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
            // Reponse terminee avec liens ou code : conteneur etiquete (meme libelle) dont les controles sont atteignables.
            // Sinon, et pendant tout le flux, un seul element.
            let hasControls = live == nil && MessageContentView.hasControls(message.text)
            HubAssistantMessage(provider: HubProviderKind(providerID), name: modelName, time: time,
                                isHeaderAccessibilityHidden: hasControls) {
                if let live {
                    if live.text.isEmpty {
                        HStack(spacing: HubSpace.s2) {
                            HubRunningDot()
                            Text("\(modelName) prépare une réponse…").hubFont(HubFont.body).foregroundStyle(HubColor.ink2)
                        }
                    } else {
                        // Pendant le streaming : texte brut + curseur ambre (clignotant, fixe sous « Reduire les animations » ; le
                        // point « en cours » suit la meme regle).
                        HubStreamingText(live.text)
                        HStack(spacing: HubSpace.s2) {
                            HubRunningDot()
                            Text("Génération en cours…").hubFont(HubFont.callout).foregroundStyle(HubColor.ink2)
                        }
                    }
                } else {
                    MessageContentView(text: message.text, exposesOnlyControls: hasControls)
                    if message.status == .cancelled {
                        HubStatusBadge(.stopped, label: Text("Arrêtée")).accessibilityHidden(hasControls)
                    } else if message.status == .failed {
                        HubStatusBadge(.interrupted, label: Text("Réponse incomplète")).accessibilityHidden(hasControls)
                    }
                }
            }
            .accessibilityElement(children: hasControls ? .contain : .ignore)
            .accessibilityLabel(accessibilityText)
            .accessibilityIdentifier("message-assistant")
        }
    }

    private var accessibilityText: Text {
        // Libelle stable pendant le flux (sinon VoiceOver relit le texte entier a chaque jeton) ; texte complet a la fin.
        if live != nil { return Text("\(modelName), réponse en cours") }
        if message.status == .failed { return Text("\(modelName), réponse incomplète. \(message.text)") }
        if message.status == .cancelled { return Text("\(modelName), \(time), arrêtée. \(message.text)") }
        return Text("\(modelName), \(time). \(message.text)")
    }
}
