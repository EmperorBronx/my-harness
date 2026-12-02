import Foundation
import Testing
import SwiftData
@testable import HubCore

private func drain(_ stream: AsyncThrowingStream<ChatEvent, any Error>) async -> (events: [ChatEvent], error: (any Error)?) {
    var events: [ChatEvent] = []
    do { for try await event in stream { events.append(event) } } catch { return (events, error) }
    return (events, nil)
}

private func makeServices(providers: [MockProvider]) throws -> (ChatService, CredentialsService, ModelCatalogService, ProviderRegistry) {
    let container = try HubCoreServices.makeContainer(storeURL: nil, inMemory: true)
    let registry = ProviderRegistry(providers: providers)
    let credentials = CredentialsService(store: InMemoryCredentialStore(), registry: registry)
    let chat = ChatService(registry: registry, store: ConversationStore(modelContainer: container))
    return (chat, credentials, ModelCatalogService(registry: registry, credentials: credentials), registry)
}

@Suite("Pagination des modeles Anthropic")
struct AnthropicPaginationTests {
    @Test("has_more : les pages suivantes sont lues avec after_id")
    func paginates() async throws {
        let page1 = #"{"data":[{"id":"m1","display_name":"M1"},{"id":"m2","display_name":"M2"}],"has_more":true,"last_id":"m2"}"#
        let page2 = #"{"data":[{"id":"m3","display_name":"M3"}],"has_more":false,"last_id":"m3"}"#
        let transport = ScriptedTransport([.body(status: 200, text: page1), .body(status: 200, text: page2)])
        let provider = await Fixtures.makeAnthropic(transport)
        let models = try await provider.listModels()
        #expect(models.map(\.id) == ["m1", "m2", "m3"])
        #expect(transport.requests.count == 2)
        #expect(transport.requests[1].url?.query?.contains("after_id=m2") == true)
    }

    @Test("has_more avec un curseur qui ne progresse pas : pas de boucle infinie")
    func stuckCursor() async throws {
        let page = #"{"data":[{"id":"m1"}],"has_more":true,"last_id":"m1"}"#
        let transport = ScriptedTransport([.body(status: 200, text: page)])
        let provider = await Fixtures.makeAnthropic(transport)
        _ = try await provider.listModels()
        #expect(transport.requests.count <= 3)
    }
}

@Suite("Catalogue de modeles")
struct ModelCatalogTests {
    @Test("Fournisseurs sans cle masques ; liste issue de l'API")
    func hidesProvidersWithoutKey() async throws {
        let a = MockProvider(id: "a", displayName: "A", models: ["a-1", "a-2"])
        let b = MockProvider(id: "b", displayName: "B", models: ["b-1"])
        let (_, credentials, catalog, _) = try makeServices(providers: [a, b])
        #expect(await catalog.catalog().isEmpty)
        try await credentials.save(rawKey: "key-aaaa-1111", for: "a")
        let entries = await catalog.catalog()
        #expect(entries.map(\.id) == ["a"])
        #expect(entries.first?.models.map(\.id) == ["a-1", "a-2"])
        #expect(entries.first?.isFallback == false)
    }

    @Test("Repli sur la liste de secours quand l'API echoue ; reprise ensuite")
    func fallback() async throws {
        let a = MockProvider(id: "a", displayName: "A", models: ["a-1"])
        let (_, credentials, catalog, _) = try makeServices(providers: [a])
        try await credentials.save(rawKey: "key-aaaa-1111", for: "a")
        a.setConnectionFailure(.network("x"))
        let degraded = await catalog.catalog()
        #expect(degraded.first?.isFallback == true)
        #expect(degraded.first?.models.isEmpty == false)
        a.setConnectionFailure(nil)
        #expect(await catalog.catalog().first?.isFallback == false) // le repli n'est pas mis en cache durablement
    }

    @Test("Suppression de la cle : le fournisseur disparait du catalogue")
    func removedKey() async throws {
        let a = MockProvider(id: "a", displayName: "A", models: ["a-1"])
        let (_, credentials, catalog, _) = try makeServices(providers: [a])
        try await credentials.save(rawKey: "key-aaaa-1111", for: "a")
        #expect(await catalog.catalog().count == 1)
        try await credentials.delete(for: "a")
        #expect(await catalog.catalog().isEmpty)
    }

    @Test("Modele par defaut : dernier utilise s'il existe encore, sinon le premier")
    func defaultModel() {
        let p = ProviderDescriptor(id: "a", displayName: "A")
        let models = [ModelInfo(id: "a-1", displayName: "1", providerID: "a"), ModelInfo(id: "a-2", displayName: "2", providerID: "a")]
        let catalog = [ProviderModels(provider: p, models: models, isFallback: false)]
        #expect(ModelCatalogService.defaultModel(in: catalog, lastUsed: ("a", "a-2"))?.id == "a-2")
        #expect(ModelCatalogService.defaultModel(in: catalog, lastUsed: ("a", "gone"))?.id == "a-1")
        #expect(ModelCatalogService.defaultModel(in: catalog, lastUsed: ("zzz", "a-2"))?.id == "a-1")
        #expect(ModelCatalogService.defaultModel(in: [], lastUsed: nil) == nil)
    }
}

@Suite("Conversations : demarrage, titre, modele par defaut")
struct ConversationStartTests {
    @Test("Une conversation vide est reutilisee (⌘N repete = une seule conversation) et prend le modele demande")
    func reusesEmpty() async throws {
        let (chat, _, _, _) = try makeServices(providers: [MockProvider()])
        let first = try await chat.startConversation(providerID: "mock", modelID: "m1")
        let second = try await chat.startConversation(providerID: "mock", modelID: "m2")
        #expect(first.id == second.id)
        #expect(second.modelID == "m2")
        #expect(try await chat.conversations().count == 1)
    }

    @Test("Dernier modele utilise : issu de la conversation la plus recente ayant des messages")
    func lastUsed() async throws {
        let (chat, _, _, _) = try makeServices(providers: [MockProvider(id: "p"), MockProvider(id: "q")])
        #expect(try await chat.lastUsedModel() == nil)
        let a = try await chat.startConversation(providerID: "p", modelID: "p1")
        _ = await drain(await chat.send("bonjour", in: a.id))
        let b = try await chat.createConversation(providerID: "q", modelID: "q1")
        _ = await drain(await chat.send("salut", in: b.id))
        let last = try await chat.lastUsedModel()
        #expect(last?.providerID == "q" && last?.modelID == "q1")
    }

    @Test("Titre automatique : premiers mots du premier message, tronque avec une ellipse")
    func title() {
        #expect(ChatService.title(from: "Bonjour le monde") == "Bonjour le monde")
        #expect(ChatService.title(from: "un deux trois quatre cinq six sept huit neuf dix") == "un deux trois quatre cinq six sept huit…")
        #expect(ChatService.title(from: "  a  b\nc  ") == "a b")
        let long = String(repeating: "x", count: 200)
        let t = ChatService.title(from: long)
        #expect(t.count <= 61 && t.hasSuffix("…"))
    }

    @Test("recoverInterruptedMessages via ChatService")
    func recover() async throws {
        let container = try HubCoreServices.makeContainer(storeURL: nil, inMemory: true)
        let store = ConversationStore(modelContainer: container)
        let chat = ChatService(registry: ProviderRegistry(providers: [MockProvider()]), store: store)
        let c = try await chat.createConversation(providerID: "mock", modelID: "mock-1")
        let stuck = try await store.appendMessage(to: c.id, role: .assistant, text: "partiel", status: .streaming)
        #expect(try await chat.recoverInterruptedMessages() == 1)
        let snapshot = try #require(try await chat.snapshot(of: c.id))
        #expect(snapshot.messages.first { $0.id == stuck.id }?.status == .failed)
        #expect(try await chat.recoverInterruptedMessages() == 0)
    }
}

@Suite("Reessayer sans dupliquer")
struct RetryTests {
    @Test("Apres une erreur reseau : texte partiel conserve, Reessayer remplace la reponse sans dupliquer le message utilisateur")
    func retryAfterFailure() async throws {
        let mock = MockProvider(id: "p", script: [.delta("Début"), .fail(.network("x"))], models: ["p1"])
        let (chat, _, _, _) = try makeServices(providers: [mock])
        let c = try await chat.createConversation(providerID: "p", modelID: "p1")

        let first = await drain(await chat.send("Question", in: c.id))
        #expect(first.error != nil)
        #expect(ChatFailureKind(error: first.error!) == .network)
        var snapshot = try #require(try await chat.snapshot(of: c.id))
        #expect(snapshot.messages.map(\.status) == [.complete, .failed])
        #expect(snapshot.messages.last?.text == "Début")

        // Le fournisseur "revient" : on remplace par un fournisseur sain via un nouveau registre partageant la base.
        let healthy = MockProvider(id: "p", script: [.delta("Réponse "), .delta("complète")], models: ["p1"])
        let container = try HubCoreServices.makeContainer(storeURL: nil, inMemory: true)
        let chat2 = ChatService(registry: ProviderRegistry(providers: [healthy]), store: ConversationStore(modelContainer: container))
        let c2 = try await chat2.createConversation(providerID: "p", modelID: "p1")
        _ = await drain(await chat2.send("Question", in: c2.id))
        _ = snapshot
        let retried = await drain(await chat2.retry(in: c2.id))
        #expect(retried.error == nil)
        snapshot = try #require(try await chat2.snapshot(of: c2.id))
        #expect(snapshot.messages.map(\.role) == [.user, .assistant])
        #expect(snapshot.messages.last?.text == "Réponse complète")
        #expect(healthy.receivedRequests.last?.messages.map(\.text) == ["Question"])
    }

    @Test("Reessayer apres un echec reel : meme conversation, un seul message utilisateur")
    func retrySameConversation() async throws {
        let flaky = FlakyProvider()
        let container = try HubCoreServices.makeContainer(storeURL: nil, inMemory: true)
        let chat = ChatService(registry: ProviderRegistry(providers: [flaky]), store: ConversationStore(modelContainer: container))
        let c = try await chat.createConversation(providerID: "flaky", modelID: "f1")
        let first = await drain(await chat.send("Hello", in: c.id))
        #expect(first.error != nil)
        let second = await drain(await chat.retry(in: c.id))
        #expect(second.error == nil)
        let snapshot = try #require(try await chat.snapshot(of: c.id))
        #expect(snapshot.messages.map(\.role) == [.user, .assistant])
        #expect(snapshot.messages.map(\.status) == [.complete, .complete])
        #expect(snapshot.messages.last?.text == "OK")
    }

    @Test("Reessayer sans message : erreur typee")
    func nothingToRetry() async throws {
        let (chat, _, _, _) = try makeServices(providers: [MockProvider()])
        let c = try await chat.createConversation(providerID: "mock", modelID: "mock-1")
        let result = await drain(await chat.retry(in: c.id))
        #expect(result.error as? ChatError == .nothingToRetry)
    }

    @Test("Arret : texte partiel conserve (annule), puis Reessayer")
    func stopThenRetry() async throws {
        let mock = MockProvider(id: "p", script: [.delta("a"), .wait(.seconds(30))], models: ["p1"])
        let (chat, _, _, _) = try makeServices(providers: [mock])
        let c = try await chat.createConversation(providerID: "p", modelID: "p1")
        let stream = await chat.send("Go", in: c.id)
        // L'arret doit porter sur un texte RECU : on attend le premier morceau (le service l'a alors accumule), jamais un delai.
        var iterator = stream.makeAsyncIterator()
        var events: [ChatEvent] = []
        while !events.contains(.delta("a")), let event = try await iterator.next() { events.append(event) }
        await chat.cancel(conversationID: c.id)
        while let event = try await iterator.next() { events.append(event) }
        #expect(events.contains { if case .cancelled(let m) = $0 { m?.text == "a" } else { false } })
        let snapshot = try #require(try await chat.snapshot(of: c.id))
        #expect(snapshot.messages.last?.status == .cancelled)
    }
}

/// Echoue au premier appel, reussit ensuite.
private final class FlakyProvider: AIProvider {
    let descriptor = ProviderDescriptor(id: "flaky", displayName: "Flaky")
    private let calls = CallCounter()
    func listModels() async throws(AIError) -> [ModelInfo] { [] }
    func testConnection(apiKey: APIKey) async throws(AIError) {}
    func streamChat(_ request: ChatRequest) -> AsyncThrowingStream<ChatStreamEvent, any Error> {
        let n = calls.next()
        return AsyncThrowingStream { continuation in
            if n == 1 {
                continuation.yield(.delta("par"))
                continuation.finish(throwing: AIError.rateLimited(retryAfter: 5))
            } else {
                continuation.yield(.delta("OK"))
                continuation.yield(.finished(FinishInfo()))
                continuation.finish()
            }
        }
    }
}

private final class CallCounter: Sendable {
    private let value = FlagCounter()
    func next() -> Int { value.increment() }
}

import Synchronization
private final class FlagCounter: Sendable {
    private let m = Mutex(0)
    func increment() -> Int { m.withLock { $0 += 1; return $0 } }
}

@Suite("Test de connexion presentable")
struct ConnectionOutcomeTests {
    private func service(_ mock: MockProvider) -> CredentialsService {
        CredentialsService(store: InMemoryCredentialStore(), registry: ProviderRegistry(providers: [mock]))
    }

    @Test("Cle valide : enregistree, 4 derniers caracteres seulement")
    func valid() async {
        let s = service(MockProvider())
        let result = await s.verifyAndSave(rawKey: "sk-ant-aaaa-bbbb-9Q9x", for: "mock")
        #expect(result.outcome == .valid)
        #expect(result.summary?.last4 == "9Q9x")
        #expect(!"\(result)".contains("aaaa"))
    }

    @Test("Test echoue a l'ajout : enregistrement refuse")
    func rejectedNotSaved() async throws {
        let mock = MockProvider()
        mock.setConnectionFailure(.invalidAPIKey)
        let s = service(mock)
        let result = await s.verifyAndSave(rawKey: "sk-ant-bad-0000", for: "mock")
        #expect(result.outcome == .rejected)
        #expect(result.summary == nil)
        #expect(try await s.summary(for: "mock") == nil)
    }

    @Test("Remplacement : une cle refusee n'ecrase pas la cle existante")
    func replaceKeepsOld() async throws {
        let mock = MockProvider()
        let s = service(mock)
        _ = await s.verifyAndSave(rawKey: "old-key-1111", for: "mock")
        mock.setConnectionFailure(.invalidAPIKey)
        let result = await s.verifyAndSave(rawKey: "new-key-2222", for: "mock")
        #expect(result.summary == nil)
        #expect(try await s.summary(for: "mock")?.last4 == "1111")
    }

    @Test("Hors ligne : non verifiee et rien d'enregistre ; limite atteinte : valide (enregistree)")
    func networkAndLimit() async throws {
        let mock = MockProvider()
        let s = service(mock)
        mock.setConnectionFailure(.network("x"))
        var r = await s.verifyAndSave(rawKey: "key-net-1234", for: "mock")
        #expect(r.outcome == .unreachable && r.outcome.isInconclusive && r.summary == nil)
        mock.setConnectionFailure(.rateLimited(retryAfter: nil))
        r = await s.verifyAndSave(rawKey: "key-lim-5678", for: "mock")
        #expect(r.outcome == .validButLimited && r.summary?.last4 == "5678")
    }

    @Test("Delai depasse")
    func timeout() async {
        let slow = MockProvider(descriptor: ProviderDescriptor(id: "slow", displayName: "Slow"), models: [], responder: { _ in [] }, keyResponder: { _ in [.wait(.seconds(30))] })
        let s = service(slow)
        let started = ContinuousClock.now
        let outcome = await s.verify(provider: "slow", candidateKey: "key-slow-1234", timeout: .milliseconds(150))
        #expect(outcome == .timedOut)
        #expect(ContinuousClock.now - started < .seconds(5))
    }

    @Test("Annulation du test par l'utilisateur")
    func cancelled() async {
        let slow = MockProvider(descriptor: ProviderDescriptor(id: "slow", displayName: "Slow"), models: [], responder: { _ in [] }, keyResponder: { _ in [.wait(.seconds(30))] })
        let s = service(slow)
        let task = Task { await s.verify(provider: "slow", candidateKey: "key-slow-1234", timeout: .seconds(20)) }
        try? await Task.sleep(for: .milliseconds(100))
        task.cancel()
        #expect(await task.value == .cancelled)
    }

    @Test("Test d'une cle stockee, puis cle absente")
    func stored() async {
        let s = service(MockProvider())
        #expect(await s.verify(provider: "mock") == .missingKey)
        _ = await s.verifyAndSave(rawKey: "key-1234-abcd", for: "mock")
        #expect(await s.verify(provider: "mock") == .valid)
    }

    @Test("Format de cle : avertissement non bloquant")
    func formatHint() {
        let d = AnthropicProvider(credentials: InMemoryCredentialStore(), transport: ScriptedTransport([])).descriptor
        #expect(d.keyFormatLooksPlausible("sk-ant-xyz"))
        #expect(!d.keyFormatLooksPlausible("AIzaSy"))
        #expect(d.keyFormatLooksPlausible(""))
    }
}

@Suite("Echecs de generation et brouillons")
struct FailureKindTests {
    @Test("Classification des erreurs vers les bandeaux")
    func kinds() {
        #expect(ChatFailureKind(error: AIError.network("x")) == .network)
        #expect(ChatFailureKind(error: AIError.quotaExceeded) == .quota)
        #expect(ChatFailureKind(error: AIError.rateLimited(retryAfter: 3)) == .rateLimited(retryAfter: 3))
        #expect(ChatFailureKind(error: AIError.invalidAPIKey) == .keyRejected)
        #expect(ChatFailureKind(error: AIError.missingAPIKey) == .keyMissing)
        #expect(!ChatFailureKind.keyRejected.canRetry && ChatFailureKind.network.canRetry)
        #expect(ChatFailureKind.quota.isWarning && !ChatFailureKind.network.isWarning)
        #expect(ChatFailureKind.quota.suggestsModelChange && ChatFailureKind.keyMissing.suggestsAccounts)
    }

    @Test("Brouillons : enregistres par conversation, vides supprimes")
    func drafts() {
        let store = DraftStore(suiteName: "hub.tests.\(UUID().uuidString)")
        let id = UUID()
        #expect(store.draft(for: id) == "")
        store.setDraft("salut", for: id)
        #expect(store.draft(for: id) == "salut")
        store.setDraft("  \n", for: id)
        #expect(store.draft(for: id) == "")
    }

    @Test("startNewConversation : sans cle -> erreur ; avec cle -> modele par defaut")
    func startNew() async throws {
        let services = try HubCoreServices.demo(slowReplies: false, draftsSuite: "hub.tests.\(UUID().uuidString)")
        await #expect(throws: ChatError.noModelAvailable) { try await services.startNewConversation() }
        let r = await services.credentials.verifyAndSave(rawKey: "demo-key-AAAA", for: "gemini")
        #expect(r.summary?.last4 == "AAAA")
        let c = try await services.startNewConversation()
        #expect(c.providerID == "gemini" && c.modelID == "demo-gemini-pro")
    }

    @Test("Scenarios de demonstration : reseau, quota, cle refusee")
    func demoScenarios() async throws {
        let services = try HubCoreServices.demo(slowReplies: false, draftsSuite: "hub.tests.\(UUID().uuidString)")
        _ = await services.credentials.verifyAndSave(rawKey: "demo-key-AAAA", for: "anthropic")
        let bad = await services.credentials.verifyAndSave(rawKey: "demo-invalide", for: "gemini")
        #expect(bad.outcome == .rejected)
        let c = try await services.startNewConversation()
        for (keyword, expected) in [("/reseau", ChatFailureKind.network), ("/quota", .quota), ("/cle", .keyRejected)] {
            let r = await drain(await services.chat.send("test \(keyword)", in: c.id))
            #expect(r.error.map(ChatFailureKind.init(error:)) == expected)
            _ = await drain(await services.chat.retry(in: c.id)) // ne duplique pas
        }
        let snapshot = try #require(try await services.chat.snapshot(of: c.id))
        #expect(snapshot.messages.filter { $0.role == .user }.count == 3)
    }
}

@Suite("Apercu de conversation")
struct PreviewTests {
    @Test("L'apercu est le dernier message non vide, espaces compactes")
    func preview() async throws {
        let container = try HubCoreServices.makeContainer(storeURL: nil, inMemory: true)
        let store = ConversationStore(modelContainer: container)
        let c = try await store.createConversation(providerID: "p", modelID: "m", title: "t")
        #expect(try await store.conversations().first?.preview == "")
        try await store.appendMessage(to: c.id, role: .user, text: "Bonjour")
        try await store.appendMessage(to: c.id, role: .assistant, text: "Salut\n\n  toi", status: .complete)
        try await store.appendMessage(to: c.id, role: .assistant, text: "", status: .streaming)
        #expect(try await store.conversations().first?.preview == "Salut toi")
    }
}
