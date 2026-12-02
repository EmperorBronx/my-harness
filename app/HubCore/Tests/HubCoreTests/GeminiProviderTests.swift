import Foundation
import Testing
@testable import HubCore

@Suite("GeminiProvider")
struct GeminiProviderTests {
    @Test("Flux complet")
    func fullStream() async throws {
        let transport = ScriptedTransport([.stream(status: 200, lines: Fixtures.geminiOK)])
        let provider = await Fixtures.makeGemini(transport)
        let result = try await collect(provider.streamChat(sampleRequest))
        #expect(result.text == "Bonjour monde")
        #expect(result.finish == FinishInfo(stopReason: "STOP", outputTokens: 7))
    }

    @Test("Requete : cle dans l'en-tete (jamais dans l'URL), roles, systemInstruction")
    func requestShape() async throws {
        let transport = ScriptedTransport([.stream(status: 200, lines: Fixtures.geminiOK)])
        let provider = await Fixtures.makeGemini(transport)
        let request = ChatRequest(
            model: "gemini-test",
            messages: [ChatMessage(role: .user, text: "Salut"), ChatMessage(role: .assistant, text: "Hello"), ChatMessage(role: .user, text: "Encore")],
            systemPrompt: "Tu es Hub"
        )
        _ = try await collect(provider.streamChat(request))
        let sent = try #require(transport.requests.first)
        #expect(sent.url?.path == "/v1beta/models/gemini-test:streamGenerateContent")
        #expect(sent.url?.query == "alt=sse")
        #expect(sent.value(forHTTPHeaderField: "x-goog-api-key") == Fixtures.geminiKey)
        #expect(!(sent.url?.absoluteString.contains(Fixtures.geminiKey) ?? true))
        let json = try jsonBody(of: sent)
        let contents = try #require(json["contents"] as? [[String: Any]])
        #expect(contents.map { $0["role"] as? String } == ["user", "model", "user"])
        #expect(json["systemInstruction"] != nil)
        #expect(json["generationConfig"] == nil)
    }

    @Test("Identifiant de modele hostile refuse (pas d'injection de chemin)")
    func hostileModel() async {
        let provider = await Fixtures.makeGemini(ScriptedTransport([.stream(status: 200, lines: Fixtures.geminiOK)]))
        let request = ChatRequest(model: "x/../../v1beta/models", messages: [ChatMessage(role: .user, text: "a")])
        guard case .invalidRequest = await streamError(provider.streamChat(request)) else {
            Issue.record("invalidRequest attendue"); return
        }
    }

    @Test("Annulation : la requete reseau est terminee")
    func cancellation() async throws {
        let transport = ScriptedTransport([.stream(status: 200, lines: [Fixtures.geminiOK[0]], hangAfter: true)])
        let provider = await Fixtures.makeGemini(transport)
        let task = Task { try await collect(provider.streamChat(sampleRequest)) }
        try await Task.sleep(for: .milliseconds(200))
        task.cancel()
        _ = try? await task.value
        try await Task.sleep(for: .milliseconds(200))
        #expect(transport.streamWasTerminated)
    }

    @Test("Erreurs HTTP typees", arguments: [
        (400, [:], #"{"error":{"code":400,"message":"API key not valid. Please pass a valid API key.","status":"INVALID_ARGUMENT","details":[{"reason":"API_KEY_INVALID"}]}}"#, AIError.invalidAPIKey),
        (403, [:], #"{"error":{"code":403,"message":"denied","status":"PERMISSION_DENIED"}}"#, AIError.invalidAPIKey),
        (429, ["retry-after": "12"], #"{"error":{"code":429,"message":"quota","status":"RESOURCE_EXHAUSTED"}}"#, AIError.rateLimited(retryAfter: 12)),
        (402, [:], #"{"error":{"code":402,"message":"billing"}}"#, AIError.quotaExceeded),
        (503, [:], #"{"error":{"code":503,"message":"The model is overloaded.","status":"UNAVAILABLE"}}"#, AIError.serverError(status: 503, message: "The model is overloaded.")),
        (404, [:], #"{"error":{"code":404,"message":"model not found","status":"NOT_FOUND"}}"#, AIError.modelNotFound("model not found"))
    ])
    func httpErrors(status: Int, headers: [String: String], body: String, expected: AIError) async {
        let provider = await Fixtures.makeGemini(ScriptedTransport([.body(status: status, headers: headers, text: body)]))
        #expect(await streamError(provider.streamChat(sampleRequest)) == expected)
    }

    @Test("Erreur dans un fragment de flux")
    func inStreamError() async {
        let lines = [#"data: {"error":{"code":429,"message":"slow down","status":"RESOURCE_EXHAUSTED"}}"#]
        let provider = await Fixtures.makeGemini(ScriptedTransport([.stream(status: 200, lines: lines)]))
        #expect(await streamError(provider.streamChat(sampleRequest)) == .rateLimited(retryAfter: nil))
    }

    @Test("Requete bloquee (promptFeedback)")
    func blocked() async {
        let lines = [#"data: {"promptFeedback":{"blockReason":"SAFETY"}}"#]
        let provider = await Fixtures.makeGemini(ScriptedTransport([.stream(status: 200, lines: lines)]))
        guard case .invalidRequest = await streamError(provider.streamChat(sampleRequest)) else {
            Issue.record("invalidRequest attendue"); return
        }
    }

    @Test("Reponse malformee : JSON invalide et flux tronque")
    func malformed() async {
        let bad = await Fixtures.makeGemini(ScriptedTransport([.stream(status: 200, lines: ["data: <html>"])]))
        guard case .malformedResponse = await streamError(bad.streamChat(sampleRequest)) else { Issue.record("malformedResponse attendue"); return }
        let truncated = await Fixtures.makeGemini(ScriptedTransport([.stream(status: 200, lines: [Fixtures.geminiOK[0]])]))
        guard case .malformedResponse = await streamError(truncated.streamChat(sampleRequest)) else { Issue.record("malformedResponse attendue"); return }
    }

    @Test("Erreur reseau")
    func network() async {
        let provider = await Fixtures.makeGemini(ScriptedTransport([.failure(URLError(.timedOut))]))
        guard case .network = await streamError(provider.streamChat(sampleRequest)) else { Issue.record("network attendue"); return }
    }

    @Test("Liste des modeles (pagination, filtre generateContent, prefixe models/)")
    func models() async throws {
        let page1 = #"{"models":[{"name":"models/gemini-a","displayName":"Gemini A","supportedGenerationMethods":["generateContent"]},{"name":"models/embed","displayName":"Embed","supportedGenerationMethods":["embedContent"]}],"nextPageToken":"p2"}"#
        let page2 = #"{"models":[{"name":"models/gemini-b","displayName":"Gemini B","supportedGenerationMethods":["generateContent","countTokens"]}]}"#
        let transport = ScriptedTransport([.body(status: 200, text: page1), .body(status: 200, text: page2)])
        let provider = await Fixtures.makeGemini(transport)
        let models = try await provider.listModels()
        #expect(models.map(\.id) == ["gemini-a", "gemini-b"])
        #expect(transport.requests.count == 2)
    }

    @Test("testConnection : cle invalide")
    func testConnection() async throws {
        let bad = await Fixtures.makeGemini(ScriptedTransport([.body(status: 400, text: #"{"error":{"code":400,"message":"API key not valid.","status":"INVALID_ARGUMENT"}}"#)]))
        await #expect(throws: AIError.invalidAPIKey) { try await bad.testConnection(apiKey: try #require(APIKey("AIzaCandidateKey00000000000000"))) }
    }
}
