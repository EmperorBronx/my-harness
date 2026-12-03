import SwiftUI
import HubCore
import HubDesign

/// Saisie flottante : seule surface en verre de la conversation (SPEC 10). Envoyer/Arreter : remplissage plein, pas de 2e verre.
/// La forme (verre, repli opaque, anneau de focus) est portee par `HubComposer` ; la logique clavier reste ici.
struct ComposerView: View {
    @Environment(AppState.self) private var app
    @FocusState private var focused: Bool
    @State private var selection: TextSelection?
    let conversation: ConversationSnapshot

    var body: some View {
        let chat = app.chat
        let id = conversation.id
        let generating = chat.isGenerating(id)
        let keyMissing = chat.hasLoadedAccounts && !chat.configuredProviders.contains(conversation.summary.providerID)
        let text = Binding(get: { chat.draft(for: id) }, set: { chat.setDraft($0, for: id) })
        let canSend = !generating && !keyMissing && !text.wrappedValue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let name = chat.modelName(for: conversation.summary)
        let prompt = keyMissing ? Text("Ajoutez d’abord une clé d’API") : Text("Écrire un message à \(name)…")

        HubComposer(isFocused: focused) {
            TextField(
                "Message",
                text: text,
                selection: $selection,
                prompt: prompt.foregroundStyle(HubColor.ink3),
                axis: .vertical
            )
            .lineLimit(1...6)
            .focused($focused)
            .disabled(generating || keyMissing)
            .onKeyPress(.return, phases: .down) { press in
                // Entree envoie ; Maj+Entree (ou Option+Entree) insere un retour a la ligne.
                if press.modifiers.contains(.shift) || press.modifiers.contains(.option) {
                    // A la position du curseur (ou a la place de la selection), pas en fin de texte.
                    let edited = ComposerEditing.insertNewline(in: text.wrappedValue, selection: selection)
                    text.wrappedValue = edited.text
                    selection = edited.selection
                    return .handled
                }
                chat.send()
                return .handled
            }
            .accessibilityLabel("Message")
            .accessibilityIdentifier("composer")
            .help(Text("Entrée pour envoyer, ⇧ Entrée pour un retour à la ligne"))
        } trailing: {
            HubSendButton(generating ? .stop : .send) {
                generating ? chat.stop() : chat.send()
            }
            .disabled(!generating && !canSend)
            .accessibilityLabel(generating ? Text("Arrêter la génération") : Text("Envoyer le message"))
            .accessibilityHint(Text(verbatim: generating ? "⌘." : ""))
            .accessibilityIdentifier(generating ? "stop-button" : "send-button")
            .help(generating ? Text("Arrêter la génération (⌘.)") : Text("Envoyer (↩)"))
        }
        .padding(.horizontal, HubSpace.s6)
        .padding(.bottom, HubSpace.s3)
        .frame(maxWidth: .infinity)
        .onChange(of: chat.composerFocusTick) { focused = true }
        .onAppear { if conversation.messages.isEmpty { focused = true } }
    }
}
