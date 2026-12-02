import Foundation
import Testing
import SwiftData
@testable import HubCore

private func makeChat(_ provider: MockProvider, container: ModelContainer) -> ChatService {
    ChatService(registry: ProviderRegistry(providers: [provider]), store: ConversationStore(modelContainer: container))
}

private func drain(_ stream: AsyncThrowingStream<ChatEvent, any Error>) async throws -> [ChatEvent] {
    var events: [ChatEvent] = []
    for try await event in stream { events.append(event) }
    return events
}

@Suite("Persistance et service de conversation")
struct PersistenceTests {
    @Test("Envoi complet : evenements, persistance, titre automatique")
    func sendPersists() async throws {
        let container = try HubCoreServices.makeContainer(storeURL: nil, inMemory: true)
        let mock = MockProvider(script: [.delta("Bon"), .delta("jour")])
        let chat = makeChat(mock, container: container)
        let conversation = try await chat.createConversation(providerID: "mock", modelID: "mock-1")

        let events = try await drain(await chat.send("  Parle-moi de Swift\nsuite  ", in: conversation.id))
        #expect(events.contains(.delta("Bon")) && events.contains(.delta("jour")))
        guard case .completed(let final) = events.last else { Issue.record("completed attendu"); return }
        #expect(final.text == "Bonjour" && final.status == .complete)

        let snapshot = try #require(try await chat.snapshot(of: conversation.id))
        #expect(snapshot.summary.title == "Parle-moi de Swift")
        #expect(snapshot.messages.map(\.role) == [.user, .assistant])
        #expect(snapshot.messages.map(\.sequence) == [0, 1])
        #expect(mock.receivedRequests.first?.messages.map(\.text) == ["Parle-moi de Swift\nsuite"])
    }

    @Test("Rechargement : les donnees survivent a la fermeture du conteneur")
    func reload() async throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: "hub-tests-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appending(path: "Hub.store")

        var id: UUID
        do {
            let container = try HubCoreServices.makeContainer(storeURL: url)
            let chat = makeChat(MockProvider(script: [.delta("persistée")]), container: container)
            let conversation = try await chat.createConversation(providerID: "mock", modelID: "mock-1", title: "Archive")
            id = conversation.id
            _ = try await drain(await chat.send("Question", in: id))
        }
        let reopened = try HubCoreServices.makeContainer(storeURL: url)
        let chat = makeChat(MockProvider(), container: reopened)
        let list = try await chat.conversations()
        #expect(list.map(\.id) == [id])
        let snapshot = try #require(try await chat.snapshot(of: id))
        #expect(snapshot.summary.title == "Archive")
        #expect(snapshot.messages.map(\.text) == ["Question", "persistée"])
    }

    @Test("Les vues peuvent lire le cache via ModelContext (@Query s'appuie sur la meme base)")
    func viewsReadCache() async throws {
        let container = try HubCoreServices.makeContainer(storeURL: nil, inMemory: true)
        let chat = makeChat(MockProvider(script: [.delta("x")]), container: container)
        let conversation = try await chat.createConversation(providerID: "mock", modelID: "m", title: "Vue")
        _ = try await drain(await chat.send("a", in: conversation.id))
        let rowCount = try await MainActor.run { try container.mainContext.fetch(FetchDescriptor<ConversationEntity>()).count }
        #expect(rowCount == 1)
    }

    @Test("Recherche texte : titre, message, casse et accents, extrait, aucun resultat")
    func search() async throws {
        let container = try HubCoreServices.makeContainer(storeURL: nil, inMemory: true)
        let store = ConversationStore(modelContainer: container)
        let a = try await store.createConversation(providerID: "mock", modelID: "m", title: "Recettes de cuisine")
        let b = try await store.createConversation(providerID: "mock", modelID: "m", title: "Projet")
        try await store.appendMessage(to: b.id, role: .user, text: "Comment configurer le Trousseau macOS pour une clé d'API ?")
        try await store.appendMessage(to: b.id, role: .assistant, text: "Utilisez SecItemAdd.")

        #expect(try await store.search("cuisine").map(\.id) == [a.id])
        #expect(try await store.search("cuisine").first?.snippet == nil)
        let byBody = try await store.search("trousseau")
        #expect(byBody.map(\.id) == [b.id])
        #expect(byBody.first?.snippet?.contains("Trousseau") == true)
        #expect(try await store.search("cle d'api").map(\.id) == [b.id]) // insensible aux accents
        #expect(try await store.search("introuvable").isEmpty)
        #expect(try await store.search("   ").isEmpty)
    }

    @Test("Suppression : conversation et messages en cascade, puis tout effacer")
    func deletion() async throws {
        let container = try HubCoreServices.makeContainer(storeURL: nil, inMemory: true)
        let chat = makeChat(MockProvider(script: [.delta("r")]), container: container)
        let one = try await chat.createConversation(providerID: "mock", modelID: "m")
        let two = try await chat.createConversation(providerID: "mock", modelID: "m")
        _ = try await drain(await chat.send("a", in: one.id))
        _ = try await drain(await chat.send("b", in: two.id))

        try await chat.deleteConversation(one.id)
        #expect(try await chat.conversations().map(\.id) == [two.id])
        #expect(try await chat.snapshot(of: one.id) == nil)
        let messageCount = try await MainActor.run { try container.mainContext.fetchCount(FetchDescriptor<MessageEntity>()) }
        #expect(messageCount == 2) // seuls les messages de `two` restent
        #expect(try await chat.search("a").isEmpty)

        try await chat.deleteAll()
        let remaining = try await MainActor.run { try container.mainContext.fetchCount(FetchDescriptor<MessageEntity>()) }
        #expect(remaining == 0)
        await #expect(throws: StoreError.conversationNotFound) { try await chat.deleteConversation(one.id) }
    }

    @Test("Annulation : le texte partiel est conserve, statut cancelled")
    func cancellationKeepsPartial() async throws {
        let container = try HubCoreServices.makeContainer(storeURL: nil, inMemory: true)
        let mock = MockProvider(script: [.delta("début"), .wait(.seconds(30)), .delta("jamais")])
        let chat = makeChat(mock, container: container)
        let conversation = try await chat.createConversation(providerID: "mock", modelID: "m")

        var events: [ChatEvent] = []
        let stream = await chat.send("Raconte", in: conversation.id)
        for try await event in stream {
            events.append(event)
            if case .delta = event { await chat.cancel(conversationID: conversation.id) }
        }
        #expect(events.contains { if case .cancelled(let m) = $0 { m?.text == "début" } else { false } })
        let snapshot = try #require(try await chat.snapshot(of: conversation.id))
        let assistant = try #require(snapshot.messages.last)
        #expect(assistant.text == "début" && assistant.status == .cancelled)
        #expect(mock.terminatedEarlyCount == 1)
        #expect(await chat.isGenerating(conversation.id) == false)
    }

    @Test("Annulation avant tout texte : le message vide est supprime")
    func cancellationBeforeText() async throws {
        let container = try HubCoreServices.makeContainer(storeURL: nil, inMemory: true)
        let chat = makeChat(MockProvider(script: [.wait(.seconds(30)), .delta("x")]), container: container)
        let conversation = try await chat.createConversation(providerID: "mock", modelID: "m")
        let stream = await chat.send("Hop", in: conversation.id)
        for try await event in stream {
            if case .assistantMessageStarted = event { await chat.cancel(conversationID: conversation.id) }
        }
        let snapshot = try #require(try await chat.snapshot(of: conversation.id))
        #expect(snapshot.messages.map(\.role) == [.user])
    }

    @Test("Fin d'iteration par le consommateur = annulation du fournisseur")
    func consumerStopsIterating() async throws {
        let container = try HubCoreServices.makeContainer(storeURL: nil, inMemory: true)
        let mock = MockProvider(script: [.delta("a"), .wait(.seconds(30))])
        let chat = makeChat(mock, container: container)
        let conversation = try await chat.createConversation(providerID: "mock", modelID: "m")
        let task = Task {
            for try await event in await chat.send("x", in: conversation.id) { if case .delta = event { return } }
        }
        try await task.value
        for _ in 0..<50 where mock.terminatedEarlyCount == 0 { try await Task.sleep(for: .milliseconds(50)) }
        #expect(mock.terminatedEarlyCount == 1)
    }

    @Test("Chaque erreur typee du fournisseur remonte et marque le message failed")
    func typedErrorsSurface() async throws {
        let errors: [AIError] = [.network("URLError -1009"), .rateLimited(retryAfter: 5), .quotaExceeded, .invalidAPIKey, .missingAPIKey,
                                 .malformedResponse("x"), .serverError(status: 529, message: "Overloaded"), .invalidRequest("y")]
        for expected in errors {
            let container = try HubCoreServices.makeContainer(storeURL: nil, inMemory: true)
            let chat = makeChat(MockProvider(script: [.delta("partiel"), .fail(expected)]), container: container)
            let conversation = try await chat.createConversation(providerID: "mock", modelID: "m")
            do {
                _ = try await drain(await chat.send("q", in: conversation.id))
                Issue.record("erreur attendue : \(expected)")
            } catch {
                #expect(error as? AIError == expected)
            }
            let snapshot = try #require(try await chat.snapshot(of: conversation.id))
            #expect(snapshot.messages.last?.status == .failed)
            #expect(snapshot.messages.last?.text == "partiel")
        }
    }

    @Test("Messages failed/vides exclus de l'historique envoye ensuite")
    func failedExcludedFromHistory() async throws {
        let container = try HubCoreServices.makeContainer(storeURL: nil, inMemory: true)
        let mock = MockProvider(script: [.fail(.network("x"))])
        let chat = makeChat(mock, container: container)
        let conversation = try await chat.createConversation(providerID: "mock", modelID: "m")
        _ = try? await drain(await chat.send("un", in: conversation.id))
        _ = try? await drain(await chat.send("deux", in: conversation.id))
        #expect(mock.receivedRequests.last?.messages.map(\.text) == ["un", "deux"])
    }

    @Test("Garde-fous : message vide, fournisseur inconnu, generation concurrente")
    func guards() async throws {
        let container = try HubCoreServices.makeContainer(storeURL: nil, inMemory: true)
        let chat = makeChat(MockProvider(script: [.wait(.seconds(30))]), container: container)
        let conversation = try await chat.createConversation(providerID: "mock", modelID: "m")
        await #expect(throws: ChatError.emptyMessage) { for try await _ in await chat.send("   ", in: conversation.id) {} }

        let orphan = try await chat.createConversation(providerID: "absent", modelID: "m")
        await #expect(throws: ChatError.unknownProvider("absent")) { for try await _ in await chat.send("a", in: orphan.id) {} }

        let first = Task { for try await _ in await chat.send("long", in: conversation.id) {} }
        try await Task.sleep(for: .milliseconds(200))
        await #expect(throws: ChatError.generationInProgress) { for try await _ in await chat.send("autre", in: conversation.id) {} }
        await chat.cancel(conversationID: conversation.id)
        _ = try? await first.value
    }

    @Test("Reprise apres arret brutal : les messages streaming deviennent failed")
    func recoverInterrupted() async throws {
        let container = try HubCoreServices.makeContainer(storeURL: nil, inMemory: true)
        let store = ConversationStore(modelContainer: container)
        let conversation = try await store.createConversation(providerID: "mock", modelID: "m", title: "t")
        let stuck = try await store.appendMessage(to: conversation.id, role: .assistant, text: "mi", status: .streaming)
        #expect(try await store.recoverInterruptedMessages() == 1)
        let snapshot = try #require(try await store.snapshot(of: conversation.id))
        #expect(snapshot.messages.first { $0.id == stuck.id }?.status == .failed)
    }

    @Test("SwiftData ne se synchronise jamais avec iCloud : cloudKitDatabase = .none explicite (le defaut du SDK est .automatic)")
    func neverSyncsWithCloudKit() throws {
        let schema = Schema(versionedSchema: HubSchemaV3.self)
        let none = String(describing: ModelConfiguration.CloudKitDatabase.none)
        let automatic = String(describing: ModelConfiguration.CloudKitDatabase.automatic)
        #expect(none != automatic, "le test doit distinguer les deux valeurs")
        let url = URL(fileURLWithPath: NSTemporaryDirectory()).appending(path: "hub-cloud-\(UUID().uuidString).store")
        for configuration in [
            HubCoreServices.makeConfiguration(schema: schema, storeURL: nil, inMemory: true),
            HubCoreServices.makeConfiguration(schema: schema, storeURL: url, inMemory: false),
            HubCoreServices.makeConfiguration(schema: schema, storeURL: nil, inMemory: false)
        ] {
            #expect(String(describing: configuration.cloudKitDatabase) == none)
        }
    }
}
