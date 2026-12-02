import Foundation
import Testing
@testable import HubCore

@Suite("AnthropicProvider")
struct AnthropicProviderTests {
    @Test("Flux complet : deltas concatenes, raison d'arret et tokens")
    func fullStream() async throws {
        let transport = ScriptedTransport([.stream(status: 200, lines: Fixtures.anthropicOK)])
        let provider = await Fixtures.makeAnthropic(transport)
        let result = try await collect(provider.streamChat(sampleRequest))
        #expect(result.text == "Bonjour monde")
        #expect(result.finish == FinishInfo(stopReason: "end_turn", outputTokens: 7))
    }

    @Test("Requete : endpoint, en-tetes, corps (stream, pas de parametres d'echantillonnage)")
    func requestShape() async throws {
        let transport = ScriptedTransport([.stream(status: 200, lines: Fixtures.anthropicOK)])
        let provider = await Fixtures.makeAnthropic(transport)
        let request = ChatRequest(
            model: "claude-x",
            messages: [ChatMessage(role: .system, text: "Sois bref"), ChatMessage(role: .user, text: "Salut"), ChatMessage(role: .assistant, text: "Hello")],
            systemPrompt: "Tu es Hub"
        )
        _ = try await collect(provider.streamChat(request))
        let sent = try #require(transport.requests.first)
        #expect(sent.url?.absoluteString == "https://api.anthropic.com/v1/messages")
        #expect(sent.httpMethod == "POST")
        #expect(sent.value(forHTTPHeaderField: "x-api-key") == Fixtures.anthropicKey)
        #expect(sent.value(forHTTPHeaderField: "anthropic-version") == "2026-10-21")
        let json = try jsonBody(of: sent)
        #expect(json["stream"] as? Bool == true)
        #expect(json["model"] as? String == "claude-x")
        #expect(json["max_tokens"] as? Int == 16_000)
        #expect(json["system"] as? String == "Tu es Hub\n\nSois bref")
        #expect(json["temperature"] == nil && json["top_p"] == nil && json["top_k"] == nil)
        let messages = try #require(json["messages"] as? [[String: Any]])
        #expect(messages.map { $0["role"] as? String } == ["user", "assistant"])
        #expect(!(sent.url?.absoluteString.contains(Fixtures.anthropicKey) ?? true))
    }

    @Test("Annulation : la requete reseau est terminee")
    func cancellation() async throws {
        let transport = ScriptedTransport([.stream(status: 200, lines: Array(Fixtures.anthropicOK.prefix(8)), hangAfter: true)])
        let provider = await Fixtures.makeAnthropic(transport)
        let task = Task { () -> String in
            var text = ""
            for try await event in provider.streamChat(sampleRequest) { if case .delta(let t) = event { text += t } }
            return text
        }
        try await Task.sleep(for: .milliseconds(200))
        task.cancel()
        _ = try? await task.value
        try await Task.sleep(for: .milliseconds(200))
        #expect(transport.streamWasTerminated)
    }

    @Test("Erreurs HTTP typees", arguments: [
        (401, ["x": "y"], #"{"type":"error","error":{"type":"authentication_error","message":"invalid x-api-key"}}"#, AIError.invalidAPIKey),
        (403, [:], #"{"type":"error","error":{"type":"permission_error","message":"no"}}"#, AIError.invalidAPIKey),
        (402, [:], #"{"type":"error","error":{"type":"billing_error","message":"pay"}}"#, AIError.quotaExceeded),
        (429, ["retry-after": "30"], #"{"type":"error","error":{"type":"rate_limit_error","message":"slow"}}"#, AIError.rateLimited(retryAfter: 30)),
        (429, [:], #"{"type":"error","error":{"type":"rate_limit_error","message":"cap","details":{"error_code":"enforced_spend_limit_reached"}}}"#, AIError.quotaExceeded),
        (529, [:], #"{"type":"error","error":{"type":"overloaded_error","message":"Overloaded"}}"#, AIError.serverError(status: 529, message: "Overloaded")),
        (400, [:], #"{"type":"error","error":{"type":"invalid_request_error","message":"bad model"}}"#, AIError.invalidRequest("bad model"))
    ])
    func httpErrors(status: Int, headers: [String: String], body: String, expected: AIError) async {
        let transport = ScriptedTransport([.body(status: status, headers: headers, text: body)])
        let provider = await Fixtures.makeAnthropic(transport)
        #expect(await streamError(provider.streamChat(sampleRequest)) == expected)
    }

    @Test("Erreur en cours de flux (overloaded_error)")
    func inStreamError() async {
        let lines = Array(Fixtures.anthropicOK.prefix(8)) + [
            "event: error", #"data: {"type":"error","error":{"type":"overloaded_error","message":"Overloaded"}}"#
        ]
        let provider = await Fixtures.makeAnthropic(ScriptedTransport([.stream(status: 200, lines: lines)]))
        #expect(await streamError(provider.streamChat(sampleRequest)) == .serverError(status: 529, message: "Overloaded"))
    }

    @Test("Reponse malformee : JSON invalide")
    func malformedJSON() async {
        let provider = await Fixtures.makeAnthropic(ScriptedTransport([.stream(status: 200, lines: ["data: {pas du json"])]))
        guard case .malformedResponse = await streamError(provider.streamChat(sampleRequest)) else {
            Issue.record("malformedResponse attendue"); return
        }
    }

    @Test("Reponse malformee : flux tronque sans message_stop")
    func truncated() async {
        let provider = await Fixtures.makeAnthropic(ScriptedTransport([.stream(status: 200, lines: Array(Fixtures.anthropicOK.prefix(8)))]))
        guard case .malformedResponse = await streamError(provider.streamChat(sampleRequest)) else {
            Issue.record("malformedResponse attendue"); return
        }
    }

    @Test("Erreur reseau")
    func network() async {
        let provider = await Fixtures.makeAnthropic(ScriptedTransport([.failure(URLError(.notConnectedToInternet))]))
        guard case .network = await streamError(provider.streamChat(sampleRequest)) else {
            Issue.record("network attendue"); return
        }
    }

    @Test("Coupure reseau en plein flux")
    func networkMidStream() async {
        let provider = await Fixtures.makeAnthropic(ScriptedTransport([.stream(status: 200, lines: Array(Fixtures.anthropicOK.prefix(8)), failure: URLError(.networkConnectionLost))]))
        guard case .network = await streamError(provider.streamChat(sampleRequest)) else {
            Issue.record("network attendue"); return
        }
    }

    @Test("Cle absente")
    func missingKey() async {
        let provider = AnthropicProvider(credentials: InMemoryCredentialStore(), transport: ScriptedTransport([]))
        #expect(await streamError(provider.streamChat(sampleRequest)) == .missingAPIKey)
    }

    @Test("Liste des modeles")
    func models() async throws {
        let body = #"{"data":[{"id":"claude-a","display_name":"Claude A","type":"model"},{"id":"claude-b","display_name":"Claude B","type":"model"}],"has_more":false}"#
        let transport = ScriptedTransport([.body(status: 200, text: body)])
        let provider = await Fixtures.makeAnthropic(transport)
        let models = try await provider.listModels()
        #expect(models.map(\.id) == ["claude-a", "claude-b"])
        #expect(models.first?.displayName == "Claude A")
        #expect(transport.requests.first?.url?.path == "/v1/models")
    }

    @Test("testConnection : succes et cle invalide")
    func testConnection() async throws {
        let ok = await Fixtures.makeAnthropic(ScriptedTransport([.body(status: 200, text: #"{"data":[]}"#)]))
        try await ok.testConnection(apiKey: try #require(APIKey("sk-ant-candidate-0001")))

        let bad = await Fixtures.makeAnthropic(ScriptedTransport([.body(status: 401, text: #"{"type":"error","error":{"type":"authentication_error","message":"invalid x-api-key"}}"#)]))
        await #expect(throws: AIError.invalidAPIKey) { try await bad.testConnection(apiKey: try #require(APIKey("sk-ant-wrong-0002"))) }
    }
}
