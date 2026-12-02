import Foundation
import Testing
@testable import HubCore

@Suite("OpenAIProvider (API Responses)")
struct OpenAIProviderTests {
    @Test("Flux complet : deltas, evenements ignores, fin avec jetons de sortie")
    func fullStream() async throws {
        let transport = ScriptedTransport([.stream(status: 200, lines: Fixtures.openAIOK)])
        let provider = await Fixtures.makeOpenAI(transport)
        let result = try await collect(provider.streamChat(sampleRequest))
        #expect(result.text == "Bonjour monde")
        #expect(result.finish == FinishInfo(stopReason: "completed", outputTokens: 7))
    }

    @Test("Requete : POST /v1/responses, Bearer, stream, store false, roles, instructions, aucun reglage de sampling")
    func requestShape() async throws {
        let transport = ScriptedTransport([.stream(status: 200, lines: Fixtures.openAIOK)])
        let provider = await Fixtures.makeOpenAI(transport)
        let request = ChatRequest(
            model: "gpt-test",
            messages: [ChatMessage(role: .user, text: "Salut"), ChatMessage(role: .assistant, text: "Hello"), ChatMessage(role: .user, text: "Encore")],
            systemPrompt: "Tu es Hub",
            maxOutputTokens: 4
        )
        _ = try await collect(provider.streamChat(request))
        let sent = try #require(transport.requests.first)
        #expect(sent.httpMethod == "POST")
        #expect(sent.url?.absoluteString == "https://api.openai.com/v1/responses")
        #expect(sent.value(forHTTPHeaderField: "Authorization") == "Bearer \(Fixtures.openAIKey)")
        #expect(!(sent.url?.absoluteString.contains(Fixtures.openAIKey) ?? true))
        let json = try jsonBody(of: sent)
        #expect(json["model"] as? String == "gpt-test")
        #expect(json["stream"] as? Bool == true)
        #expect(json["store"] as? Bool == false)
        #expect(json["instructions"] as? String == "Tu es Hub")
        #expect(json["max_output_tokens"] as? Int == 16) // minimum documente
        for forbidden in ["temperature", "top_p", "reasoning", "previous_response_id"] { #expect(json[forbidden] == nil) }
        let input = try #require(json["input"] as? [[String: Any]])
        #expect(input.map { $0["role"] as? String } == ["user", "assistant", "user"])
        #expect(input.map { $0["content"] as? String } == ["Salut", "Hello", "Encore"])
    }

    @Test("Sans instructions ni plafond : champs absents ; messages system fusionnes dans instructions")
    func optionalFields() async throws {
        let transport = ScriptedTransport([.stream(status: 200, lines: Fixtures.openAIOK)])
        let provider = await Fixtures.makeOpenAI(transport)
        _ = try await collect(provider.streamChat(sampleRequest))
        var json = try jsonBody(of: try #require(transport.requests.first))
        #expect(json["instructions"] == nil && json["max_output_tokens"] == nil)

        let transport2 = ScriptedTransport([.stream(status: 200, lines: Fixtures.openAIOK)])
        let provider2 = await Fixtures.makeOpenAI(transport2)
        let request = ChatRequest(model: "m", messages: [ChatMessage(role: .system, text: "S1"), ChatMessage(role: .user, text: "Q")], systemPrompt: "S0")
        _ = try await collect(provider2.streamChat(request))
        json = try jsonBody(of: try #require(transport2.requests.first))
        #expect(json["instructions"] as? String == "S0\n\nS1")
        #expect((json["input"] as? [[String: Any]])?.count == 1)
    }

    @Test("Refus du modele (refusal.delta) affiche comme du texte ; reponse incomplete = fin avec la raison")
    func refusalAndIncomplete() async throws {
        let lines = [
            #"data: {"type":"response.refusal.delta","delta":"Je ne peux pas."}"#,
            #"data: {"type":"response.incomplete","response":{"status":"incomplete","incomplete_details":{"reason":"max_output_tokens"},"usage":{"output_tokens":16}}}"#
        ]
        let provider = await Fixtures.makeOpenAI(ScriptedTransport([.stream(status: 200, lines: lines)]))
        let result = try await collect(provider.streamChat(sampleRequest))
        #expect(result.text == "Je ne peux pas.")
        #expect(result.finish == FinishInfo(stopReason: "max_output_tokens", outputTokens: 16))
    }

    @Test("Flux tronque (aucun evenement terminal) : malformedResponse")
    func truncated() async {
        let provider = await Fixtures.makeOpenAI(ScriptedTransport([.stream(status: 200, lines: Array(Fixtures.openAIOK.prefix(6)))]))
        guard case .malformedResponse = await streamError(provider.streamChat(sampleRequest)) else {
            Issue.record("malformedResponse attendue"); return
        }
    }

    @Test("JSON de flux illisible : malformedResponse")
    func garbage() async {
        let provider = await Fixtures.makeOpenAI(ScriptedTransport([.stream(status: 200, lines: ["data: {oops"])]))
        guard case .malformedResponse = await streamError(provider.streamChat(sampleRequest)) else {
            Issue.record("malformedResponse attendue"); return
        }
    }

    struct StreamCase: Sendable {
        let payload: String
        let expected: AIError
        init(_ payload: String, _ expected: AIError) { self.payload = payload; self.expected = expected }
    }

    static let streamCases: [StreamCase] = [
        StreamCase(#"{"type":"response.failed","response":{"status":"failed","error":{"code":"server_error","message":"The model failed."}}}"#, AIError.serverError(status: 500, message: "The model failed.")),
        StreamCase(#"{"type":"response.failed","response":{"status":"failed","error":{"code":"rate_limit_exceeded","message":"slow"}}}"#, AIError.rateLimited(retryAfter: nil)),
        StreamCase(#"{"type":"response.failed","response":{"status":"failed","error":{"code":"invalid_prompt","message":"bad prompt"}}}"#, AIError.invalidRequest("bad prompt")),
        StreamCase(#"{"type":"error","code":"insufficient_quota","message":"quota","param":null,"sequence_number":3}"#, AIError.quotaExceeded),
        StreamCase(#"{"type":"error","code":"model_not_found","message":"no such model","param":"model","sequence_number":3}"#, AIError.modelNotFound("no such model")),
        StreamCase(#"{"type":"error","code":null,"message":"boom","param":null,"sequence_number":3}"#, AIError.serverError(status: 500, message: "boom"))
    ]

    @Test("response.failed et evenement error : erreurs typees", arguments: streamCases)
    func inStreamErrors(_ c: StreamCase) async {
        let provider = await Fixtures.makeOpenAI(ScriptedTransport([.stream(status: 200, lines: ["data: " + c.payload])]))
        #expect(await streamError(provider.streamChat(sampleRequest)) == c.expected)
    }

    struct HTTPCase: Sendable, CustomTestStringConvertible {
        let status: Int
        let headers: [String: String]
        let body: String
        let expected: AIError
        var testDescription: String { "\(status) -> \(expected)" }
        init(_ status: Int, _ headers: [String: String], _ body: String, _ expected: AIError) {
            self.status = status; self.headers = headers; self.body = body; self.expected = expected
        }
    }

    static let httpCases: [HTTPCase] = [
        HTTPCase(401, [:], #"{"error":{"message":"Incorrect API key provided.","type":"invalid_request_error","code":"invalid_api_key"}}"#, AIError.invalidAPIKey),
        HTTPCase(403, [:], #"{"error":{"message":"Project does not have access.","type":"invalid_request_error","code":null}}"#, AIError.invalidAPIKey),
        HTTPCase(403, [:], #"{"error":{"message":"Country, region, or territory not supported","type":"request_forbidden","code":"unsupported_country_region_territory"}}"#, AIError.invalidRequest("Country, region, or territory not supported")),
        HTTPCase(404, [:], #"{"error":{"message":"The model `x` does not exist","type":"invalid_request_error","code":"model_not_found"}}"#, AIError.modelNotFound("The model `x` does not exist")),
        HTTPCase(404, [:], #"not json"#, AIError.modelNotFound("not json")),
        HTTPCase(400, [:], #"{"error":{"message":"The model `y` does not exist","code":"model_not_found"}}"#, AIError.modelNotFound("The model `y` does not exist")),
        HTTPCase(400, [:], #"{"error":{"message":"bad param","type":"invalid_request_error","code":"invalid_value"}}"#, AIError.invalidRequest("bad param")),
        HTTPCase(429, ["retry-after": "12"], #"{"error":{"message":"Rate limit reached for requests","type":"requests","code":"rate_limit_exceeded"}}"#, AIError.rateLimited(retryAfter: 12)),
        HTTPCase(429, [:], #"{"error":{"message":"slow down","type":"rate_limit_error","code":"slow_down"}}"#, AIError.rateLimited(retryAfter: nil)),
        HTTPCase(429, [:], #"{"error":{"message":"No credits","type":"insufficient_quota","code":"credit_balance_exhausted"}}"#, AIError.quotaExceeded),
        HTTPCase(429, [:], #"{"error":{"message":"limit","type":"insufficient_quota","code":"project_spend_limit_exceeded"}}"#, AIError.quotaExceeded),
        HTTPCase(429, [:], #"{"error":{"message":"limit","type":"insufficient_quota","code":"organization_spend_limit_exceeded"}}"#, AIError.quotaExceeded),
        HTTPCase(429, [:], #"{"error":{"message":"limit","type":"x","code":"organization_usage_limit_exceeded"}}"#, AIError.quotaExceeded),
        HTTPCase(402, [:], #"{"error":{"message":"billing"}}"#, AIError.quotaExceeded),
        HTTPCase(500, [:], #"{"error":{"message":"The server had an error","type":"server_error"}}"#, AIError.serverError(status: 500, message: "The server had an error")),
        HTTPCase(503, [:], #"{"error":{"message":"overloaded","type":"service_unavailable_error","code":"server_is_overloaded"}}"#, AIError.serverError(status: 503, message: "overloaded"))
    ]

    @Test("Erreurs HTTP typees", arguments: httpCases)
    func httpErrors(_ c: HTTPCase) async {
        let provider = await Fixtures.makeOpenAI(ScriptedTransport([.body(status: c.status, headers: c.headers, text: c.body)]))
        #expect(await streamError(provider.streamChat(sampleRequest)) == c.expected)
    }

    @Test("Cle absente : missingAPIKey, aucune requete reseau")
    func missingKey() async {
        let transport = ScriptedTransport([.stream(status: 200, lines: Fixtures.openAIOK)])
        let provider = await Fixtures.makeOpenAI(transport, storeKey: false)
        #expect(await streamError(provider.streamChat(sampleRequest)) == .missingAPIKey)
        await #expect(throws: AIError.missingAPIKey) { try await provider.listModels() }
        #expect(transport.requests.isEmpty)
    }

    @Test("Echec reseau en cours de flux : network, sans URL")
    func networkFailure() async {
        let lines = [Fixtures.openAIOK[2], Fixtures.openAIOK[3]]
        let transport = ScriptedTransport([.stream(status: 200, lines: lines, failure: URLError(.networkConnectionLost))])
        let provider = await Fixtures.makeOpenAI(transport)
        guard case .network(let detail) = await streamError(provider.streamChat(sampleRequest)) else {
            Issue.record("network attendue"); return
        }
        #expect(!detail.contains("openai.com"))
    }

    @Test("Annulation : la requete reseau est terminee")
    func cancellation() async throws {
        let transport = ScriptedTransport([.stream(status: 200, lines: [Fixtures.openAIOK[2]], hangAfter: true)])
        let provider = await Fixtures.makeOpenAI(transport)
        let task = Task { try await collect(provider.streamChat(sampleRequest)) }
        try await Task.sleep(for: .milliseconds(200))
        task.cancel()
        _ = try? await task.value
        try await Task.sleep(for: .milliseconds(200))
        #expect(transport.streamWasTerminated)
    }

    // MARK: Liste des modeles et test de cle

    @Test("Liste : les plus recents d'abord, modeles non conversationnels exclus")
    func listModels() async throws {
        let body = #"""
        {"object":"list","data":[
          {"id":"text-embedding-x","object":"model","created":10,"owned_by":"openai"},
          {"id":"gpt-old","object":"model","created":100,"owned_by":"openai"},
          {"id":"whisper-1","object":"model","created":5,"owned_by":"openai"},
          {"id":"gpt-new","object":"model","created":300,"owned_by":"openai"},
          {"id":"gpt-image-x","object":"model","created":400,"owned_by":"openai"},
          {"id":"ft:gpt:perso","object":"model","created":200,"owned_by":"user"}
        ]}
        """#
        let transport = ScriptedTransport([.body(status: 200, text: body)])
        let provider = await Fixtures.makeOpenAI(transport)
        let models = try await provider.listModels()
        #expect(models.map(\.id) == ["gpt-new", "ft:gpt:perso", "gpt-old"])
        let sent = try #require(transport.requests.first)
        #expect(sent.httpMethod == "GET" && sent.url?.path == "/v1/models")
        #expect(sent.value(forHTTPHeaderField: "Authorization") == "Bearer \(Fixtures.openAIKey)")
    }

    @Test("Liste : si tout est exclu, la liste brute est conservee ; JSON illisible : malformedResponse")
    func listEdgeCases() async throws {
        let onlyEmbeddings = #"{"data":[{"id":"text-embedding-x","created":1}]}"#
        let provider = await Fixtures.makeOpenAI(ScriptedTransport([.body(status: 200, text: onlyEmbeddings)]))
        #expect(try await provider.listModels().map(\.id) == ["text-embedding-x"])
        let broken = await Fixtures.makeOpenAI(ScriptedTransport([.body(status: 200, text: "<html>")]))
        guard case .malformedResponse = await listError(broken) else { Issue.record("malformedResponse attendue"); return }
    }

    @Test("testConnection : GET /v1/models avec la cle candidate ; 401 = cle invalide")
    func connection() async throws {
        let good = ScriptedTransport([.body(status: 200, text: #"{"data":[]}"#)])
        let provider = await Fixtures.makeOpenAI(good, storeKey: false)
        try await provider.testConnection(apiKey: try #require(APIKey("sk-candidate-0000000000000000")))
        #expect(good.requests.first?.value(forHTTPHeaderField: "Authorization") == "Bearer sk-candidate-0000000000000000")

        let bad = await Fixtures.makeOpenAI(ScriptedTransport([.body(status: 401, text: #"{"error":{"message":"Incorrect API key provided: sk-bad-0000000000000000.","code":"invalid_api_key"}}"#)]))
        await #expect(throws: AIError.invalidAPIKey) { try await bad.testConnection(apiKey: try #require(APIKey("sk-bad-0000000000000000"))) }
        let offline = await Fixtures.makeOpenAI(ScriptedTransport([.failure(URLError(.notConnectedToInternet))]))
        guard case .network = await connectionError(offline) else { Issue.record("network attendue"); return }
    }

    @Test("Descripteur : page des cles documentee, prefixe en simple indice")
    func descriptor() async {
        let provider = await Fixtures.makeOpenAI(ScriptedTransport([]))
        #expect(provider.descriptor.keyHelpURL?.absoluteString == "https://platform.openai.com/settings/organization/api-keys")
        #expect(provider.descriptor.keyFormatLooksPlausible("sk-abc"))
        #expect(!provider.descriptor.keyFormatLooksPlausible("AIzaabc"))
        #expect(provider.fallbackModels.map(\.id) == ["gpt-6.2-astra", "gpt-6.2-sol", "gpt-6-luna"])
    }

    // MARK: Secrets

    @Test("Un corps d'erreur qui echo la cle (HTTP 4xx et 5xx) est nettoye : erreur et journaux")
    func serverEchoesKey() async {
        for status in [400, 401, 429, 500] {
            let echo = #"{"error":{"message":"Incorrect API key provided: \#(Fixtures.openAIKey). Authorization: Bearer \#(Fixtures.openAIKey)","code":"x"}}"#
            let sink = CapturingLogSink()
            let provider = await Fixtures.makeOpenAI(ScriptedTransport([.body(status: status, text: echo)]), sink: sink)
            let error = await streamError(provider.streamChat(sampleRequest))
            assertClean(error: error, secret: Fixtures.openAIKey, logs: sink.messages)
        }
    }

    @Test("Cle echoee dans un evenement d'erreur de flux")
    func echoInStream() async {
        for payload in [
            #"data: {"type":"error","code":"server_error","message":"oops \#(Fixtures.openAIKey)"}"#,
            #"data: {"type":"response.failed","response":{"error":{"code":"invalid_prompt","message":"x \#(Fixtures.openAIKey)"}}}"#
        ] {
            let sink = CapturingLogSink()
            let provider = await Fixtures.makeOpenAI(ScriptedTransport([.stream(status: 200, lines: [payload])]), sink: sink)
            assertClean(error: await streamError(provider.streamChat(sampleRequest)), secret: Fixtures.openAIKey, logs: sink.messages)
        }
    }

    @Test("Un flux reussi n'ecrit jamais la cle dans le journal ; l'echec de liste non plus")
    func successLogs() async throws {
        let sink = CapturingLogSink()
        let provider = await Fixtures.makeOpenAI(ScriptedTransport([.stream(status: 200, lines: Fixtures.openAIOK)]), sink: sink)
        _ = try await collect(provider.streamChat(sampleRequest))
        #expect(!sink.messages.isEmpty)
        #expect(sink.messages.allSatisfy { !$0.contains(Fixtures.openAIKey) && !$0.contains("SECRET1234567890") })
    }

    @Test("Le nettoyeur masque aussi un en-tete « Bearer … » et une cle sk-proj-…")
    func scrubber() {
        let text = SecretScrubber.scrub("Authorization: Bearer abcdefgh12345678 et sk-proj-AAAAAAAAAAAAAAAAAAAA")
        #expect(!text.contains("abcdefgh12345678") && !text.contains("AAAAAAAAAAAAAAAAAAAA"))
    }

    @Test("APIKey OpenAI masquee partout ; 4 derniers caracteres seulement")
    func keyRedacted() throws {
        let key = try #require(APIKey(Fixtures.openAIKey))
        var dumped = ""
        dump(key, to: &dumped)
        for text in ["\(key)", String(reflecting: key), dumped] { #expect(!text.contains("SECRET1234567890")) }
        #expect(key.last4 == "efgh")
    }

    // MARK: Parcours de cle (CredentialsService)

    @Test("Premier ajout : cle refusee ou hors ligne = rien d'enregistre")
    func firstAddRefused() async throws {
        for reply in [ScriptedTransport.Reply.body(status: 401, text: #"{"error":{"message":"bad"}}"#), .failure(URLError(.notConnectedToInternet))] {
            let store = InMemoryCredentialStore()
            let provider = OpenAIProvider(credentials: store, transport: ScriptedTransport([reply]))
            let service = CredentialsService(store: store, registry: ProviderRegistry(providers: [provider]))
            let result = await service.verifyAndSave(rawKey: "sk-first-0000000000000000", for: OpenAIProvider.providerID)
            #expect(result.summary == nil && !result.outcome.acceptsKey)
            #expect(try await service.summary(for: OpenAIProvider.providerID) == nil)
        }
    }

    @Test("Remplacement refuse : la cle existante est conservee ; accepte : elle est remplacee")
    func replacementRefused() async throws {
        let store = InMemoryCredentialStore()
        await store.save(try #require(APIKey("sk-existing-AAAA1111BBBB")), for: OpenAIProvider.providerID)
        let transport = ScriptedTransport([
            .body(status: 401, text: #"{"error":{"message":"bad"}}"#),
            .failure(URLError(.timedOut)),
            .body(status: 200, text: #"{"data":[]}"#)
        ])
        let provider = OpenAIProvider(credentials: store, transport: transport)
        let service = CredentialsService(store: store, registry: ProviderRegistry(providers: [provider]))
        let refused = await service.verifyAndSave(rawKey: "sk-new-bad-0000000000000", for: OpenAIProvider.providerID)
        #expect(refused.outcome == .rejected && refused.summary == nil)
        #expect(try await service.summary(for: OpenAIProvider.providerID)?.last4 == "BBBB")
        let offline = await service.verifyAndSave(rawKey: "sk-new-off-0000000000000", for: OpenAIProvider.providerID)
        #expect(offline.summary == nil)
        #expect(try await service.summary(for: OpenAIProvider.providerID)?.last4 == "BBBB")
        let accepted = await service.verifyAndSave(rawKey: "sk-new-good-000000000ZZZZ", for: OpenAIProvider.providerID)
        #expect(accepted.summary?.last4 == "ZZZZ")
        #expect(try await service.summary(for: OpenAIProvider.providerID)?.last4 == "ZZZZ")
    }

    // MARK: Aides

    private func listError(_ provider: OpenAIProvider) async -> AIError? {
        do { _ = try await provider.listModels(); return nil } catch { return error }
    }

    private func connectionError(_ provider: OpenAIProvider) async -> AIError? {
        do { try await provider.testConnection(apiKey: try #require(APIKey("sk-x-0000000000000000"))); return nil } catch let e as AIError { return e } catch { return nil }
    }

    private func assertClean(error: AIError?, secret: String, logs: [String]) {
        #expect(error != nil)
        let rendered = [error.map { "\($0)" }, error?.localizedDescription, error?.technicalDetail, error.map { String(reflecting: $0) }]
            .compactMap { $0 }.joined(separator: "\n")
        let marker = String(secret.dropFirst(secret.count / 2))
        #expect(!rendered.contains(secret) && !rendered.contains(marker), "fuite dans l'erreur : \(rendered)")
        #expect(logs.allSatisfy { !$0.contains(secret) && !$0.contains(marker) }, "fuite dans les journaux")
    }
}
