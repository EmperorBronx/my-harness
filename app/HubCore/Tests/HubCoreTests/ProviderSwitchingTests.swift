import Foundation
import Testing
@testable import HubCore

/// Code « appelant » unique : ne connait que le registre et un identifiant de fournisseur.
private func ask(_ registry: ProviderRegistry, provider: ProviderID, model: String) async throws -> String {
    guard let provider = await registry.provider(for: provider) else { throw AIError.invalidRequest("inconnu") }
    var text = ""
    for try await event in provider.streamChat(ChatRequest(model: model, messages: [ChatMessage(role: .user, text: "Salut")])) {
        if case .delta(let piece) = event { text += piece }
    }
    return text
}

@Suite("Changement de fournisseur sans changer le code appelant")
struct ProviderSwitchingTests {
    @Test("Le meme code obtient le meme resultat de Mock, Anthropic et Gemini")
    func sameCaller() async throws {
        let store = InMemoryCredentialStore()
        await store.save(APIKey(Fixtures.anthropicKey)!, for: AnthropicProvider.providerID)
        await store.save(APIKey(Fixtures.geminiKey)!, for: GeminiProvider.providerID)
        let registry = ProviderRegistry(providers: [
            MockProvider(script: [.delta("Bonjour"), .delta(" monde")]),
            AnthropicProvider(credentials: store, transport: ScriptedTransport([.stream(status: 200, lines: Fixtures.anthropicOK)])),
            GeminiProvider(credentials: store, transport: ScriptedTransport([.stream(status: 200, lines: Fixtures.geminiOK)]))
        ])
        for id in [ProviderID("mock"), AnthropicProvider.providerID, GeminiProvider.providerID] {
            #expect(try await ask(registry, provider: id, model: "m") == "Bonjour monde", "fournisseur \(id)")
        }
        #expect(await registry.descriptors().count == 3)
    }

    @Test("Ajouter un fournisseur = l'enregistrer (aucune autre modification)")
    func registerNewProvider() async throws {
        let registry = ProviderRegistry()
        #expect(await registry.provider(for: "later") == nil)
        await registry.register(MockProvider(id: "later", displayName: "Later", script: [.delta("ok")]))
        #expect(try await ask(registry, provider: "later", model: "m") == "ok")
    }

    @Test("ChatService : changer le fournisseur d'une conversation en cours")
    func switchMidConversation() async throws {
        let first = MockProvider(id: "p1", script: [.delta("réponse A")])
        let second = MockProvider(id: "p2", script: [.delta("réponse B")])
        let container = try HubCoreServices.makeContainer(storeURL: nil, inMemory: true)
        let chat = ChatService(registry: ProviderRegistry(providers: [first, second]), store: ConversationStore(modelContainer: container))
        let conversation = try await chat.createConversation(providerID: "p1", modelID: "m1")

        for try await _ in await chat.send("Question 1", in: conversation.id) {}
        try await chat.setModel(conversation.id, providerID: "p2", modelID: "m2")
        for try await _ in await chat.send("Question 2", in: conversation.id) {}

        let snapshot = try #require(try await chat.snapshot(of: conversation.id))
        #expect(snapshot.messages.map(\.text) == ["Question 1", "réponse A", "Question 2", "réponse B"])
        #expect(second.receivedRequests.first?.model == "m2")
        // le second fournisseur voit l'historique complet produit par le premier
        #expect(second.receivedRequests.first?.messages.map(\.text) == ["Question 1", "réponse A", "Question 2"])
    }
}
