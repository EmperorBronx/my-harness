import Foundation
import Testing
@testable import HubCore

/// Corps EXACT renvoye par `GET /v1/models` pour une cle non limitee a un espace de travail (releve par l'utilisateur ;
/// `request_id` fictif). Aucune cle reelle, aucun appel reseau : transport scripte, magasin de cles en memoire.
private let unscopedWorkspaceBody = #"{"type":"error","error":{"type":"invalid_request_error","message":"This API key is not scoped to a workspace, so this request must include the anthropic-workspace-id header with the ID of the workspace to use. Add the header, or use an API key that is scoped to a workspace."},"request_id":"req_x"}"#

/// Service d'identifiants branche sur les VRAIS fournisseurs, reponses scriptees.
private func rig(
    _ replies: [ScriptedTransport.Reply], sink: any HubLogSink = NullLogSink()
) -> (CredentialsService, InMemoryCredentialStore, ScriptedTransport) {
    let store = InMemoryCredentialStore()
    let transport = ScriptedTransport(replies)
    let registry = ProviderRegistry(providers: [
        AnthropicProvider(credentials: store, transport: transport, logSink: sink),
        GeminiProvider(credentials: store, transport: transport, logSink: sink),
        OpenAIProvider(credentials: store, transport: transport, logSink: sink)
    ])
    return (CredentialsService(store: store, registry: registry), store, transport)
}

@Suite("Test de cle refuse : espace de travail, autres refus, journal (option A)")
struct KeyRefusalTests {
    @Test("400 « espace de travail » : un probleme de cle (et non une indisponibilite) ; rien n'est enregistre ni ecrase")
    func unscopedKeyIsAKeyProblem() async throws {
        let (service, store, transport) = rig([.body(status: 400, text: unscopedWorkspaceBody)])
        let id = AnthropicProvider.providerID

        let first = await service.verifyAndSave(rawKey: Fixtures.anthropicKey, for: id)
        #expect(first.outcome != .unavailable && first.outcome.isKeyProblem, "\(first.outcome)")
        #expect(first.summary == nil)
        #expect(await store.load(for: id) == nil)

        await store.save(try #require(APIKey("sk-ant-old-existing-key-1111")), for: id)
        let replacement = await service.verifyAndSave(rawKey: Fixtures.anthropicKey, for: id)
        #expect(replacement.summary == nil)
        #expect(await store.load(for: id)?.last4 == "1111")
        // Option B hors perimetre : aucun en-tete d'espace de travail n'est jamais envoye.
        #expect(transport.requests.allSatisfy { $0.value(forHTTPHeaderField: "anthropic-workspace-id") == nil })
    }

    @Test("Autre refus (400/404/413/422) au test : ce n'est plus « momentanement indisponible »",
          arguments: [400, 404, 413, 422])
    func otherRefusalIsNotUnavailable(status: Int) async {
        let (service, _, _) = rig([.body(status: status, text: #"{"type":"error","error":{"type":"invalid_request_error","message":"nope"}}"#)])
        let result = await service.verifyAndSave(rawKey: Fixtures.anthropicKey, for: AnthropicProvider.providerID)
        #expect(result.outcome != .unavailable, "\(result.outcome)")
        #expect(result.summary == nil)
    }

    @Test("Echec du test : le journal porte le statut HTTP et le type d'erreur, jamais la cle, les en-tetes ni le message")
    func failureIsLoggedWithoutSecrets() async {
        let sink = CapturingLogSink()
        let (service, _, _) = rig([.body(status: 400, text: unscopedWorkspaceBody)], sink: sink)
        _ = await service.verifyAndSave(rawKey: Fixtures.anthropicKey, for: AnthropicProvider.providerID)
        let journal = sink.messages.joined(separator: "\n")
        #expect(journal.contains("status=400") && journal.contains("type=invalid_request_error"), "journal : « \(journal) »")
        #expect(!journal.contains(Fixtures.anthropicKey) && !journal.contains("SECRET1234567890"))
        for forbidden in ["x-api-key", "anthropic-version", "anthropic-workspace-id", "scoped", "req_x"] {
            #expect(!journal.lowercased().contains(forbidden), "\(forbidden) : « \(journal) »")
        }
    }
}

@Suite("Cle sans espace de travail : classement (option A)")
struct UnscopedKeyClassificationTests {
    private let id = AnthropicProvider.providerID

    @Test("Test d'une cle saisie puis d'une cle enregistree : meme resultat dedie, statut non valide")
    func candidateAndStored() async throws {
        let (service, store, _) = rig([.body(status: 400, text: unscopedWorkspaceBody)])
        let candidate = await service.verify(provider: id, candidateKey: Fixtures.anthropicKey)
        #expect(candidate == .keyNotScopedToWorkspace)
        #expect(!candidate.acceptsKey && candidate.isKeyProblem && candidate.isInconclusive)
        await store.save(try #require(APIKey(Fixtures.anthropicKey)), for: id)
        #expect(await service.verify(provider: id) == .keyNotScopedToWorkspace)
        #expect(await store.load(for: id)?.last4 == "abcd", "le test d'une cle enregistree ne la touche pas")
    }

    @Test("Envoi d'un message (/v1/messages) : erreur dediee, bandeau sans « Reessayer » vers Comptes IA ; journal sans message")
    func sendingAMessage() async {
        let sink = CapturingLogSink()
        let transport = ScriptedTransport([.body(status: 400, text: unscopedWorkspaceBody)])
        let provider = await Fixtures.makeAnthropic(transport, sink: sink)
        let error = await streamError(provider.streamChat(sampleRequest))
        #expect(error == .keyNotScopedToWorkspace)
        #expect(transport.requests.first?.url?.path == "/v1/messages")
        let kind = ChatFailureKind(error: AIError.keyNotScopedToWorkspace)
        #expect(kind == .keyNotScopedToWorkspace)
        #expect(!kind.canRetry && kind.suggestsAccounts && !kind.suggestsModelChange && !kind.isWarning)
        #expect(sink.messages.last == "[anthropic] http status=400 keyNotScopedToWorkspace")
        let description = AIError.keyNotScopedToWorkspace.localizedDescription // langue du processus de test : fr ou en
        #expect(description.contains("espace de travail") || description.contains("workspace"), "\(description)")
    }

    @Test("Reconnaissance stricte : statut 400, type et les deux mentions ; sinon le refus ordinaire (ou la cle refusee)")
    func strictRecognition() async {
        let message = "This API key is not scoped to a workspace, add the anthropic-workspace-id header."
        func body(_ type: String, _ text: String) -> String { #"{"type":"error","error":{"type":"\#(type)","message":"\#(text)"}}"# }
        func error(_ status: Int, _ body: String) async -> AIError? {
            await streamError(Fixtures.makeAnthropic(ScriptedTransport([.body(status: status, text: body)])).streamChat(sampleRequest))
        }
        #expect(await error(400, body("invalid_request_error", message)) == .keyNotScopedToWorkspace)
        #expect(await error(403, body("permission_error", message)) == .invalidAPIKey)
        #expect(await error(422, body("invalid_request_error", message)) == .invalidRequest(message))
        #expect(await error(400, body("other_error", message)) == .invalidRequest(message))
        let headerOnly = "anthropic-workspace-id: invalid value"
        #expect(await error(400, body("invalid_request_error", headerOnly)) == .invalidRequest(headerOnly))
        let scopeOnly = "This file is not scoped to a workspace"
        #expect(await error(400, body("invalid_request_error", scopeOnly)) == .invalidRequest(scopeOnly))
        // Corps sans `error.message` : ni reconnaissance, ni extrait.
        #expect(await error(400, "anthropic-workspace-id scoped to a workspace") == .invalidRequest(""))
    }
}

@Suite("Autres refus au test de cle : message du fournisseur (option A)")
struct RefusedKeyTests {
    private static let ids = [AnthropicProvider.providerID, GeminiProvider.providerID, OpenAIProvider.providerID]
    private static func key(for id: ProviderID) -> String {
        id == AnthropicProvider.providerID ? Fixtures.anthropicKey : (id == GeminiProvider.providerID ? Fixtures.geminiKey : Fixtures.openAIKey)
    }

    @Test("Tous les fournisseurs, 400/404/413/422 : message du serveur conserve ; rien d'enregistre", arguments: [400, 404, 413, 422])
    func everyProvider(status: Int) async {
        for id in Self.ids {
            let body = #"{"error":{"type":"invalid_request_error","status":"INVALID_ARGUMENT","message":"Parametre refuse"}}"#
            let (service, store, _) = rig([.body(status: status, text: body)])
            let result = await service.verifyAndSave(rawKey: Self.key(for: id), for: id)
            #expect(result.outcome == .refused(message: "Parametre refuse"), "\(id.rawValue) \(status) : \(result.outcome)")
            #expect(result.summary == nil && result.outcome.isInconclusive && !result.outcome.isKeyProblem)
            #expect(await store.load(for: id) == nil)
        }
    }

    private func refusedMessage(_ outcome: ConnectionTestOutcome) -> String? {
        if case .refused(let message) = outcome { return message }
        return nil
    }

    @Test("Message non fiable : cle testee masquee (meme coupee par un caractere invisible), sans controle, 300 au plus")
    func hostileMessage() async throws {
        for id in Self.ids {
            let key = Self.key(for: id)
            let split = String(key.prefix(10)) + "\u{200B}\u{0007}" + String(key.dropFirst(10))
            let hostile = "Echo \(key) puis \(split)\r\n\u{202E}\u{001B}[31m\t" + String(repeating: "x", count: 900)
            let data = try JSONSerialization.data(withJSONObject: ["error": ["type": "invalid_request_error", "message": hostile]])
            let sink = CapturingLogSink()
            let (service, _, _) = rig([.body(status: 400, text: String(decoding: data, as: UTF8.self))], sink: sink)
            let message = try #require(refusedMessage(await service.verify(provider: id, candidateKey: key)))
            #expect(message.hasPrefix("Echo [redacted] puis [redacted]"), "\(id.rawValue) : \(message.prefix(80))")
            #expect(!message.contains(String(key.suffix(12))) && !message.contains(String(key.prefix(10))))
            #expect(message.unicodeScalars.count == 300)
            #expect(!message.unicodeScalars.contains { [.control, .format, .lineSeparator, .paragraphSeparator].contains($0.properties.generalCategory) })
            #expect(sink.messages == ["[\(id.rawValue)] models failed status=400 type=invalid_request_error"], "\(sink.messages)")
        }
    }

    @Test("Un seul « caractere » compose de milliers de points de code reste borne")
    func boundedInScalars() {
        let flood = "a" + String(repeating: "\u{0301}", count: 5_000)
        #expect(ProviderSupport.displayableMessage(flood, secrets: []).unicodeScalars.count == 300)
    }

    @Test("La cle testee est masquee meme si sa forme est inconnue et que le fournisseur ne nettoie pas son message")
    func scrubbedWithTheTestedKey() async {
        let mock = MockProvider()
        mock.setConnectionFailure(.invalidRequest("cle zzz-forme-inconnue-9999 refusee\u{0000}"))
        let service = CredentialsService(store: InMemoryCredentialStore(), registry: ProviderRegistry(providers: [mock]))
        #expect(await service.verify(provider: "mock", candidateKey: "  zzz-forme-inconnue-9999  ") == .refused(message: "cle [redacted] refusee"))
    }

    @Test("Cle enregistree : un refus ou un echec ne l'ecrase pas")
    func storedKeyKept() async throws {
        let (service, store, _) = rig([.body(status: 413, text: #"{"error":{"message":"trop gros"}}"#)])
        let id = AnthropicProvider.providerID
        await store.save(try #require(APIKey("sk-ant-old-existing-key-1111")), for: id)
        #expect(await service.verifyAndSave(rawKey: Fixtures.anthropicKey, for: id).summary == nil)
        #expect(await service.verify(provider: id) == .refused(message: "trop gros"))
        #expect(await store.load(for: id)?.last4 == "1111")
    }

    @Test("401/403, 429/402, 5xx : resultats inchanges", arguments: [
        (401, ConnectionTestOutcome.rejected), (403, .rejected), (429, .validButLimited), (402, .validButLimited),
        (500, .unavailable), (503, .unavailable), (529, .unavailable)
    ])
    func unchangedStatuses(status: Int, expected: ConnectionTestOutcome) async {
        for id in Self.ids {
            let (service, _, _) = rig([.body(status: status, text: #"{"error":{"message":"non"}}"#)])
            #expect(await service.verify(provider: id, candidateKey: Self.key(for: id)) == expected, "\(id.rawValue) \(status)")
        }
    }

    @Test("Reseau et reponse illisible : resultats inchanges")
    func unchangedNetwork() async {
        let (offline, _, _) = rig([.failure(URLError(.notConnectedToInternet))])
        #expect(await offline.verify(provider: AnthropicProvider.providerID, candidateKey: Fixtures.anthropicKey) == .unreachable)
        let sink = CapturingLogSink()
        let (unreadable, _, _) = rig([.body(status: 200, text: "<html>")], sink: sink)
        #expect(await unreadable.verify(provider: AnthropicProvider.providerID, candidateKey: Fixtures.anthropicKey) == .unavailable)
        #expect(sink.messages == ["[anthropic] models failed status=200 type=malformed_response"])
    }

    @Test("Journal : un « type » hostile ou illisible n'est jamais recopie", arguments: [
        #"{"error":{"type":"sk-ant-test-SECRET1234567890abcd","message":"m"}}"#,
        #"{"error":{"type":"x api key leaked","message":"m"}}"#,
        #"{"error":{"type":"aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa","message":"m"}}"#,
        #"<html>x-api-key sk-ant-test-SECRET1234567890abcd</html>"#,
    ])
    func hostileType(body: String) async {
        let sink = CapturingLogSink()
        let (service, _, _) = rig([.body(status: 400, text: body)], sink: sink)
        _ = await service.verify(provider: AnthropicProvider.providerID, candidateKey: Fixtures.anthropicKey)
        #expect(sink.messages == ["[anthropic] models failed status=400 type=unknown"], "\(sink.messages)")
    }

    @Test("Journal Gemini : le type vient de `error.status`")
    func geminiType() async {
        let sink = CapturingLogSink()
        let (service, _, _) = rig([.body(status: 400, text: #"{"error":{"code":400,"status":"INVALID_ARGUMENT","message":"m"}}"#)], sink: sink)
        _ = await service.verify(provider: GeminiProvider.providerID, candidateKey: Fixtures.geminiKey)
        #expect(sink.messages == ["[gemini] models failed status=400 type=INVALID_ARGUMENT"])
    }
}
