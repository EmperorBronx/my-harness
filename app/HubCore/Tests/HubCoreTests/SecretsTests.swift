import Foundation
import Testing
@testable import HubCore

@Suite("Secrets : aucune cle dans les logs, erreurs, descriptions")
struct SecretsTests {
    @Test("APIKey masquee partout")
    func apiKeyRedacted() throws {
        let key = try #require(APIKey(Fixtures.anthropicKey))
        var dumped = ""
        dump(key, to: &dumped)
        let renderings = ["\(key)", String(describing: key), String(reflecting: key), dumped, "\(Mirror(reflecting: key).children.count)"]
        for text in renderings { #expect(!text.contains("SECRET1234567890")) }
        #expect(key.last4 == "abcd")
    }

    @Test("APIKey : refuse vide et espaces internes")
    func apiKeyValidation() {
        #expect(APIKey("") == nil)
        #expect(APIKey("   \n") == nil)
        #expect(APIKey("a b") == nil)
        #expect(APIKey("  sk-1234  ")?.last4 == "1234")
    }

    @Test("Un corps d'erreur serveur qui echo la cle est nettoye (Anthropic)")
    func serverEchoesKeyAnthropic() async {
        let echo = #"{"type":"error","error":{"type":"invalid_request_error","message":"bad header x-api-key: \#(Fixtures.anthropicKey) rejected"}}"#
        let sink = CapturingLogSink()
        let provider = await Fixtures.makeAnthropic(ScriptedTransport([.body(status: 400, text: echo)]), sink: sink)
        let error = await streamError(provider.streamChat(sampleRequest))
        assertClean(error: error, secret: Fixtures.anthropicKey, logs: sink.messages)
    }

    @Test("Un corps d'erreur serveur qui echo la cle est nettoye (Gemini, y compris 5xx)")
    func serverEchoesKeyGemini() async {
        for status in [400, 500] {
            let echo = #"{"error":{"code":\#(status),"message":"key=\#(Fixtures.geminiKey) is bad"}}"#
            let sink = CapturingLogSink()
            let provider = await Fixtures.makeGemini(ScriptedTransport([.body(status: status, text: echo)]), sink: sink)
            let error = await streamError(provider.streamChat(sampleRequest))
            assertClean(error: error, secret: Fixtures.geminiKey, logs: sink.messages)
        }
    }

    @Test("Cle echoee dans un evenement d'erreur de flux")
    func echoInStream() async {
        let lines = [#"data: {"type":"error","error":{"type":"api_error","message":"oops \#(Fixtures.anthropicKey)"}}"#]
        let sink = CapturingLogSink()
        let provider = await Fixtures.makeAnthropic(ScriptedTransport([.stream(status: 200, lines: lines)]), sink: sink)
        assertClean(error: await streamError(provider.streamChat(sampleRequest)), secret: Fixtures.anthropicKey, logs: sink.messages)
    }

    @Test("Le journal ne contient jamais la cle, meme sur un flux reussi")
    func successLogs() async throws {
        let sink = CapturingLogSink()
        let provider = await Fixtures.makeAnthropic(ScriptedTransport([.stream(status: 200, lines: Fixtures.anthropicOK)]), sink: sink)
        _ = try await collect(provider.streamChat(sampleRequest))
        #expect(!sink.messages.isEmpty)
        #expect(sink.messages.allSatisfy { !$0.contains(Fixtures.anthropicKey) })
    }

    @Test("HubLogger nettoie meme un message qui contient une cle")
    func loggerScrubs() {
        let sink = CapturingLogSink()
        let logger = HubLogger(sink: sink, category: "t")
        logger.log(.info, "cle \(Fixtures.anthropicKey) et \(Fixtures.geminiKey) et AIzaSyOtherKeyOtherKeyOtherKey12")
        let line = sink.messages.joined()
        #expect(!line.contains("SECRET1234567890"))
        #expect(!line.contains("TestKeyABCDEFGH"))
        #expect(!line.contains("OtherKeyOtherKey"))
    }

    @Test("Descriptions localisees des erreurs : sans detail technique")
    func errorDescriptions() {
        let errors: [AIError] = [.network("URLError -1009"), .rateLimited(retryAfter: 3), .quotaExceeded, .invalidAPIKey, .missingAPIKey,
                                 .malformedResponse("x"), .serverError(status: 500, message: "boom"), .invalidRequest("y"), .keyNotScopedToWorkspace, .cancelled]
        for error in errors {
            let text = error.localizedDescription
            #expect(!text.isEmpty)
            #expect(!text.contains("boom") && !text.contains("URLError"))
        }
    }

    private func assertClean(error: AIError?, secret: String, logs: [String]) {
        #expect(error != nil)
        let rendered = [error.map { "\($0)" }, error?.localizedDescription, error?.technicalDetail, error.map { String(reflecting: $0) }]
            .compactMap { $0 }.joined(separator: "\n")
        let marker = String(secret.dropFirst(secret.count / 2)) // moitie de la cle : detecte aussi une fuite partielle
        #expect(!rendered.contains(secret) && !rendered.contains(marker), "fuite dans l'erreur : \(rendered)")
        #expect(logs.allSatisfy { !$0.contains(secret) && !$0.contains(marker) }, "fuite dans les journaux")
    }
}
