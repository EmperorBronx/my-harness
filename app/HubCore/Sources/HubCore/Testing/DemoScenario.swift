#if DEBUG
import Foundation

/// Scenarios de demonstration (aucun reseau). Declenchement par mots-cles dans le message envoye :
/// `/reseau` (coupure en plein flux), `/quota`, `/limite` (debit), `/cle` (cle refusee), `/serveur`, `/lent` (premier jeton tarde), `/long`.
/// Modele inconnu : un identifiant contenant `introuvable` (a ajouter a la main) ou un message contenant `/modele` est refuse (404).
/// OpenAI : sa liste de modeles echoue des la 2e requete. Test de cle : une cle contenant `invalide` est refusee, `reseau` echoue (hors ligne), `lent` depasse le delai, `limite` atteint le debit.
/// Les cles de demonstration ne sont pas des secrets reels.
enum DemoScenario {
    static func providers(slow: Bool) -> [any AIProvider] {
        let pause: Duration = slow ? .milliseconds(70) : .zero
        @Sendable func words(_ text: String) -> [MockProvider.Step] {
            text.split(separator: " ", omittingEmptySubsequences: false).enumerated().flatMap { index, word -> [MockProvider.Step] in
                [.delta(index == 0 ? String(word) : " " + word), .wait(pause)]
            }
        }
        let reply = "Voici une réponse de démonstration en plusieurs mots, diffusée au fil de l'eau pour vérifier l'affichage du streaming, le défilement collé en bas et le bouton Arrêter."
        let responder: @Sendable (ChatRequest) -> [MockProvider.Step] = { request in
            let last = request.messages.last { $0.role == .user }?.text ?? ""
            // Modele inconnu : tout identifiant contenant « introuvable » est refuse comme le ferait un fournisseur (404).
            if request.model.contains("introuvable") || last.contains("/modele") {
                return [.fail(.modelNotFound("The model `\(request.model)` does not exist or you do not have access to it."))]
            }
            if last.contains("/reseau") { return words("Début de la réponse avant la coupure") + [.fail(.network("URLError -1005"))] }
            if last.contains("/quota") { return [.fail(.quotaExceeded)] }
            if last.contains("/limite") { return [.fail(.rateLimited(retryAfter: 30))] }
            if last.contains("/cle") { return [.fail(.invalidAPIKey)] }
            if last.contains("/serveur") { return [.fail(.serverError(status: 529, message: "overloaded"))] }
            if last.contains("/lent") { return [.wait(.seconds(slow ? 6 : 0))] + words(reply) }
            if last.contains("/long") { return (0..<12).flatMap { _ in words(reply) } }
            return words(reply)
        }
        let keyResponder: @Sendable (String) -> [MockProvider.Step] = { key in
            if key.contains("invalide") { return [.wait(slow ? .milliseconds(600) : .zero), .fail(.invalidAPIKey)] }
            if key.contains("reseau") { return [.fail(.network("URLError -1009"))] }
            if key.contains("lent") { return [.wait(.seconds(30))] }
            if key.contains("limite") { return [.fail(.rateLimited(retryAfter: nil))] }
            return [.wait(slow ? .milliseconds(1500) : .zero)]
        }
        let anthropic = AnthropicProvider.providerID
        let gemini = GeminiProvider.providerID
        let openai = OpenAIProvider.providerID
        let a = AnthropicProvider(credentials: InMemoryCredentialStore(), transport: URLSessionTransport())
        let g = GeminiProvider(credentials: InMemoryCredentialStore(), transport: URLSessionTransport())
        let o = OpenAIProvider(credentials: InMemoryCredentialStore(), transport: URLSessionTransport())
        return [
            MockProvider(
                descriptor: a.descriptor,
                models: [
                    ModelInfo(id: "demo-claude-sonnet", displayName: "Claude Sonnet", providerID: anthropic),
                    ModelInfo(id: "demo-claude-opus", displayName: "Claude Opus", providerID: anthropic)
                ],
                responder: responder, keyResponder: keyResponder
            ),
            MockProvider(
                descriptor: g.descriptor,
                models: [
                    ModelInfo(id: "demo-gemini-pro", displayName: "Gemini Pro", providerID: gemini),
                    ModelInfo(id: "demo-gemini-flash", displayName: "Gemini Flash", providerID: gemini)
                ],
                responder: responder, keyResponder: keyResponder
            ),
            // OpenAI : la liste reussit une fois puis echoue (actualisation impossible : derniere liste locale + date).
            MockProvider(
                descriptor: o.descriptor,
                models: [
                    ModelInfo(id: "demo-gpt-sol", displayName: "GPT Sol (démo)", providerID: openai),
                    ModelInfo(id: "demo-gpt-luna", displayName: "GPT Luna (démo)", providerID: openai)
                ],
                responder: responder, keyResponder: keyResponder, listFailsAfterFirst: true
            )
        ]
    }
}

extension HubCoreServices {
    /// Enregistre des cles factices pour les deux fournisseurs de demonstration (sans test reseau).
    public func seedDemoKeys() async {
        _ = try? await credentials.save(rawKey: "sk-ant-demo-0000000000000a9Qx", for: AnthropicProvider.providerID)
        _ = try? await credentials.save(rawKey: "AIzaDemo00000000000000007Km2", for: GeminiProvider.providerID)
        _ = try? await credentials.save(rawKey: "sk-demo-00000000000000005Zq1", for: OpenAIProvider.providerID)
    }

    /// Conversations d'exemple (base de demonstration uniquement).
    public func seedDemoConversations() async {
        let store = ConversationStore(modelContainer: modelContainer)
        let samples: [(String, ProviderID, String, [(ChatRole, String)])] = [
            ("Idées pour le second cerveau", GeminiProvider.providerID, "demo-gemini-pro", [
                (.user, "Donne-moi des idées pour organiser mon second cerveau."),
                (.assistant, "Trois pistes : liens bidirectionnels, revue hebdomadaire et capture rapide.")
            ]),
            ("Plan de migration SwiftData", AnthropicProvider.providerID, "demo-claude-sonnet", [
                (.user, "Propose-moi un plan de migration de mon stockage Core Data vers SwiftData."),
                (.assistant, "Voici un plan en trois temps : inventaire, double lecture, bascule par lots.")
            ]),
            ("Revue de code du parseur Markdown et de ses cas limites avec les tableaux imbriqués dans des listes", AnthropicProvider.providerID, "demo-claude-opus", [
                (.user, "Peux-tu relire la fonction de parsing des listes imbriquées ?"),
                (.assistant, "Le cas des listes imbriquées sur plus de trois niveaux échoue car l'indentation est comptée en espaces.")
            ])
        ]
        for sample in samples {
            guard let conversation = try? await store.createConversation(providerID: sample.1, modelID: sample.2, title: sample.0) else { continue }
            for (role, text) in sample.3 { _ = try? await store.appendMessage(to: conversation.id, role: role, text: text) }
        }
    }
}
#endif
