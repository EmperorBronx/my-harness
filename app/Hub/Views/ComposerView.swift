import SwiftUI
import HubCore

/// Saisie flottante : seule surface en verre de la conversation (SPEC 10). Envoyer/Arreter : remplissage plein, pas de 2e verre.
struct ComposerView: View {
    @Environment(AppState.self) private var app
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast
    @FocusState private var focused: Bool
    @ScaledMetric(relativeTo: .body) private var proseSize = Theme.proseSize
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

        HStack(alignment: .bottom, spacing: 8) {
            TextField(
                "Message",
                text: text,
                selection: $selection,
                prompt: keyMissing ? Text("Ajoutez d’abord une clé d’API") : Text("Écrire un message à \(name)…"),
                axis: .vertical
            )
            .textFieldStyle(.plain)
            .font(.system(size: proseSize))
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
            .padding(.vertical, 4)

            Button {
                generating ? chat.stop() : chat.send()
            } label: {
                Image(systemName: generating ? "stop.fill" : "arrow.up")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(generating ? Theme.contentBackground : (canSend ? Theme.onAccent : Theme.ink3))
                    .frame(width: 30, height: 30)
                    .background(Circle().fill(generating ? Theme.ink : (canSend ? Theme.accent : Theme.fieldMuted)))
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .disabled(!generating && !canSend)
            .accessibilityLabel(generating ? Text("Arrêter la génération") : Text("Envoyer le message"))
            .accessibilityHint(Text(verbatim: generating ? "⌘." : ""))
            .accessibilityIdentifier(generating ? "stop-button" : "send-button")
            .help(generating ? Text("Arrêter la génération (⌘.)") : Text("Envoyer (↩)"))
        }
        .padding(.leading, 16)
        .padding(.trailing, 8)
        .padding(.vertical, 8)
        .modifier(ComposerSurface(reduceTransparency: reduceTransparency, highContrast: contrast == .increased, focused: focused))
        .frame(maxWidth: Theme.readingWidth)
        .padding(.horizontal, 24)
        .padding(.bottom, 14)
        .frame(maxWidth: .infinity)
        .onChange(of: chat.composerFocusTick) { focused = true }
        .onAppear { if conversation.messages.isEmpty { focused = true } }
    }
}

private struct ComposerSurface: ViewModifier {
    let reduceTransparency: Bool
    let highContrast: Bool
    let focused: Bool

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.Radius.capsule)
        let stroke = highContrast ? Theme.fieldBorder : Theme.glassStroke
        Group {
            if reduceTransparency {
                // Reduce Transparency : fond opaque + contour renforce.
                content
                    .background(Theme.glassOpaque, in: shape)
                    .overlay(shape.strokeBorder(Theme.fieldBorder))
            } else {
                content
                    .glassEffect(.regular, in: shape)
                    .overlay(shape.strokeBorder(stroke))
            }
        }
        // Focus clavier visible : anneau prune plein autour de la capsule.
        .overlay(shape.inset(by: -2).strokeBorder(Theme.focusRing, lineWidth: 2).opacity(focused ? 1 : 0))
        .shadow(color: Theme.shadowColor.opacity(0.7), radius: 14, y: 6)
    }
}
