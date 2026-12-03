import Foundation
import OSLog
import Testing
@testable import HubCore

// Messages des fournisseurs (texte NON FIABLE) : masquage de la cle utilisee, aucun extrait d'un corps sans message, journal du
// test de cle lisible. Cles FICTIVES, transport scripte, magasin de cles en memoire : aucun reseau, aucun Trousseau.

private let providerIDs = [AnthropicProvider.providerID, GeminiProvider.providerID, OpenAIProvider.providerID]

/// Forme inconnue des motifs de `SecretScrubber` : seule la cle UTILISEE permet de la masquer.
private let unknownShapeKey = "zzz-forme-inconnue-9999-ABCDEFGHIJ"

/// Ce qu'un serveur peut glisser au milieu d'une cle qu'il recopie (une cle n'en contient aucun).
private let separators = ["\n", "\r\n", "\t", "\u{000B}", "\u{0000}", "\u{0007}", "\u{200B}", "\u{2028}", "\u{0085}", "\n    ", "\u{FE0F}", "\u{034F}"]

private func provider(_ id: ProviderID, store: InMemoryCredentialStore, transport: ScriptedTransport,
                      sink: any HubLogSink = NullLogSink()) -> any AIProvider {
    if id == AnthropicProvider.providerID { return AnthropicProvider(credentials: store, transport: transport, logSink: sink) }
    if id == GeminiProvider.providerID { return GeminiProvider(credentials: store, transport: transport, logSink: sink) }
    return OpenAIProvider(credentials: store, transport: transport, logSink: sink)
}

private func service(_ id: ProviderID, _ reply: ScriptedTransport.Reply) -> CredentialsService {
    let store = InMemoryCredentialStore()
    let registry = ProviderRegistry(providers: [provider(id, store: store, transport: ScriptedTransport([reply]))])
    return CredentialsService(store: store, registry: registry)
}

/// Erreur levee par un envoi, la cle fictive `key` etant celle enregistree (donc utilisee).
private func chatError(_ id: ProviderID, _ reply: ScriptedTransport.Reply, key: String = unknownShapeKey) async -> AIError? {
    let store = InMemoryCredentialStore()
    guard let apiKey = APIKey(key) else { return nil }
    await store.save(apiKey, for: id)
    return await streamError(provider(id, store: store, transport: ScriptedTransport([reply])).streamChat(sampleRequest))
}

private func json(_ object: [String: Any]) -> String {
    String(decoding: (try? JSONSerialization.data(withJSONObject: object)) ?? Data(), as: UTF8.self)
}

private func detail(_ error: AIError?) -> String? {
    switch error {
    case .invalidRequest(let text), .modelNotFound(let text): text
    case .serverError(_, let text): text
    default: nil
    }
}

private func split(_ key: String, with separator: String) -> String { String(key.prefix(10)) + separator + String(key.dropFirst(10)) }

/// La cle ne se relit pas : ni entiere, ni recollee en retirant blancs, controles et formats.
private func expectMasked(_ text: String, key: String, _ context: String) {
    let significant = String(String.UnicodeScalarView(text.unicodeScalars.filter {
        !$0.properties.isWhitespace && ![.control, .format].contains($0.properties.generalCategory)
    }))
    #expect(!significant.contains(key) && !significant.contains(key.suffix(12)) && !significant.contains(key.prefix(10)), "\(context) : « \(text) »")
    #expect(text.contains(SecretScrubber.placeholder), "\(context) : « \(text) »")
    #expect(!text.unicodeScalars.contains { [.control, .format, .lineSeparator, .paragraphSeparator].contains($0.properties.generalCategory) },
            "\(context) : « \(text) »")
}

/// Un cas d'erreur recue PENDANT le flux, par fournisseur et par chemin de classement.
struct StreamLeak: Sendable, CustomTestStringConvertible {
    let name: String
    let providerID: ProviderID
    let lines: @Sendable (String) -> [String]
    var testDescription: String { name }
}

private let streamLeaks: [StreamLeak] = {
    func anthropic(_ type: String) -> StreamLeak {
        StreamLeak(name: "Anthropic \(type)", providerID: AnthropicProvider.providerID) { message in
            ["data: " + json(["type": "error", "error": ["type": type, "message": message]])]
        }
    }
    func openAIEvent(_ code: String) -> StreamLeak {
        StreamLeak(name: "OpenAI error \(code)", providerID: OpenAIProvider.providerID) { message in
            ["data: " + json(["type": "error", "code": code, "message": message])]
        }
    }
    func gemini(_ code: Int) -> StreamLeak {
        StreamLeak(name: "Gemini error \(code)", providerID: GeminiProvider.providerID) { message in
            ["data: " + json(["error": ["code": code, "message": message, "status": "X"]])]
        }
    }
    return [
        anthropic("invalid_request_error"), anthropic("not_found_error"), anthropic("overloaded_error"), anthropic("api_error"),
        openAIEvent("invalid_prompt"), openAIEvent("model_not_found"), openAIEvent("server_error"),
        StreamLeak(name: "OpenAI response.failed", providerID: OpenAIProvider.providerID) { message in
            ["data: " + json(["type": "response.failed", "response": ["status": "failed", "error": ["code": "invalid_prompt", "message": message]]])]
        },
        gemini(400), gemini(404), gemini(500),
        StreamLeak(name: "Gemini blockReason", providerID: GeminiProvider.providerID) { message in
            ["data: " + json(["promptFeedback": ["blockReason": message]])]
        },
    ]
}()

/// Corps sans `error.message` decode : page d'un mandataire, JSON d'une autre forme.
private let bodiesWithoutMessage = [
    "<html><body><h1>Proxy</h1>Utilisateur jdoe, hote interne 10.0.0.1</body></html>",
    "texte brut du mandataire jdoe",
    #"{"detail":"jdoe interne"}"#,
    #"{"error":"jdoe interne"}"#,
    #"{"error":{"type":"invalid_request_error","code":"jdoe"}}"#,
    #"{"error":{"message":42},"jdoe":true}"#,
]

// `.serialized` (herite par les suites imbriquees) : un seul cas a la fois, pour ne pas charger l'execution, qui contient des tests a
// delais courts (client XPC).
@Suite("Messages des fournisseurs et journal du test de cle", .serialized)
enum ProviderMessageTests {
    @Suite("Message du fournisseur : la cle utilisee est masquee, meme coupee")
    struct ProviderMessageMaskingTests {
        @Test("Erreur recue pendant le flux : meme nettoyage que les erreurs HTTP, avec la cle utilisee", arguments: streamLeaks)
        func streamErrors(leak: StreamLeak) async throws {
            // Tous les separateurs sont couverts par le test HTTP (meme nettoyage) ; ici, le chemin du flux.
            let variants = [unknownShapeKey] + ["\n", "\u{0007}", "\u{FE0F}"].map { split(unknownShapeKey, with: $0) }
            for variant in variants {
                let message = "Echo \(variant) fin\u{202E}\u{001B}[31m " + String(repeating: "x", count: 400)
                let error = await chatError(leak.providerID, .stream(status: 200, lines: leak.lines(message)))
                let text = try #require(detail(error), "\(String(describing: error))")
                expectMasked(text, key: unknownShapeKey, "\(leak.name) \(variant.unicodeScalars.map(\.value))")
                #expect(text.unicodeScalars.count <= 300 + "requête bloquée : ".unicodeScalars.count)
            }
        }

        @Test("Erreur HTTP au test d'une cle : cle coupee par un retour a la ligne ou un controle, masquee", arguments: providerIDs)
        func httpErrors(id: ProviderID) async throws {
            for separator in separators {
                let body = json(["error": ["type": "invalid_request_error", "message": "Cle \(split(unknownShapeKey, with: separator)) refusee"]])
                let outcome = await service(id, .body(status: 400, text: body)).verify(provider: id, candidateKey: unknownShapeKey)
                guard case .refused(let message) = outcome else {
                    Issue.record("refus attendu : \(outcome)")
                    continue
                }
                #expect(message == "Cle [redacted] refusee", "\(id.rawValue) \(separator.unicodeScalars.map(\.value)) : « \(message) »")
            }
        }

        @Test("Plusieurs occurrences coupees : toutes masquees, le reste du message intact")
        func severalOccurrences() {
            let text = "A \(split(unknownShapeKey, with: "\n")) B\n\(split(unknownShapeKey, with: "\u{0007}"))\nC"
            #expect(ProviderSupport.displayableMessage(text, secrets: [unknownShapeKey]) == "A [redacted] B [redacted] C")
            #expect(ProviderSupport.displayableMessage("Aucune cle\nici", secrets: [unknownShapeKey]) == "Aucune cle ici")
            #expect(ProviderSupport.displayableMessage("abc", secrets: ["", "a"]) == "abc", "un « secret » trop court ne masque rien")
        }
    }

    @Suite("Corps d'erreur sans message : aucun extrait du corps")
    struct BodyWithoutMessageTests {
        @Test("Test d'une cle : refus sans message, aucun extrait", arguments: providerIDs)
        func keyTest(id: ProviderID) async {
            for body in bodiesWithoutMessage {
                let outcome = await service(id, .body(status: 400, text: body)).verify(provider: id, candidateKey: unknownShapeKey)
                #expect(outcome == .refused(message: ""), "\(id.rawValue) : \(outcome)")
            }
        }

        @Test("Envoi : modele introuvable, refus et erreur serveur sans extrait", arguments: providerIDs)
        func sending(id: ProviderID) async {
            for body in bodiesWithoutMessage {
                #expect(await chatError(id, .body(status: 404, text: body)) == .modelNotFound(""), "\(id.rawValue)")
                #expect(await chatError(id, .body(status: 400, text: body)) == .invalidRequest(""), "\(id.rawValue)")
                #expect(await chatError(id, .body(status: 500, text: body)) == .serverError(status: 500, message: ""), "\(id.rawValue)")
            }
        }

        @Test("Les classements qui lisent le corps restent justes")
        func bodyClassifications() async {
            let openAI = OpenAIProvider.providerID
            let country = "Country, region, or territory not supported"
            // 403 « pays » : la cle n'est pas en cause, que le message soit decode ou non.
            #expect(await chatError(openAI, .body(status: 403, text: json(["error": ["message": country]]))) == .invalidRequest(country))
            for body in ["<html>\(country)</html>", json(["detail": country])] {
                #expect(await chatError(openAI, .body(status: 403, text: body)) == .invalidRequest(""), "\(body)")
            }
            #expect(await chatError(openAI, .body(status: 403, text: "<html>Forbidden</html>")) == .invalidAPIKey)
            #expect(await chatError(AnthropicProvider.providerID, .body(status: 429, text: "enforced_spend_limit_reached")) == .quotaExceeded)
            for body in ["<html>API key not valid</html>", #"{"details":[{"reason":"API_KEY_INVALID"}]}"#] {
                #expect(await chatError(GeminiProvider.providerID, .body(status: 400, text: body)) == .invalidAPIKey, "\(body)")
            }
        }
    }

    @Suite("Journal du test de cle : statut et type lisibles, le reste prive")
    struct SystemLogPrivacyTests {
        /// Entrees du journal systeme de CE processus pour un sous-systeme unique, telles qu'elles se lisent (`<private>` compris).
        /// Lecture BLOQUANTE : faite hors du pool cooperatif, pour ne pas retarder les autres tests.
        private func entries(subsystem: String, since start: Date, count: Int) async throws -> [String] {
            try await withCheckedThrowingContinuation { continuation in
                DispatchQueue.global(qos: .utility).async {
                    continuation.resume(with: Result {
                        let store = try OSLogStore(scope: .currentProcessIdentifier)
                        var found: [String] = []
                        for _ in 0..<50 {
                            found = try store.getEntries(at: store.position(date: start),
                                                         matching: NSPredicate(format: "subsystem == %@", subsystem))
                                .map(\.composedMessage)
                            if found.count >= count { break }
                            Thread.sleep(forTimeInterval: 0.1)
                        }
                        return found
                    })
                }
            }
        }

        @Test("Echec du test : « status » et « type » en clair ; tout autre message du journal reste masque")
        func modelsFailureIsReadable() async throws {
            let subsystem = "com.bricecourault.luinaharness.tests.journal.\(UUID().uuidString)"
            let start = Date().addingTimeInterval(-1)
            let sink = OSLogSink(subsystem: subsystem)
            let body = #"{"type":"error","error":{"type":"invalid_request_error","message":"message-du-serveur"}}"#
            let provider = AnthropicProvider(credentials: InMemoryCredentialStore(), transport: ScriptedTransport([.body(status: 400, text: body)]),
                                             logSink: sink)
            _ = try? await provider.testConnection(apiKey: try #require(APIKey(unknownShapeKey)))
            HubLogger(sink: sink, category: "temoin").log(.error, "message-general")
            let lines = try await entries(subsystem: subsystem, since: start, count: 2)
            #expect(lines.contains("[anthropic] models failed status=400 type=invalid_request_error"), "\(lines)")
            #expect(lines.contains("[temoin] <private>"), "le puits general reste prive : \(lines)")
            #expect(!lines.joined().contains("message-du-serveur") && !lines.joined().contains(unknownShapeKey))
        }

        @Test("Un « type » qui reprendrait la cle utilisee n'est jamais ecrit en clair")
        func typeEchoingTheKey() async throws {
            let lettersOnly = "cleFictiveSansChiffre_abcdefghij"
            let body = json(["error": ["type": lettersOnly, "message": "m"]])
            let sink = CapturingLogSink()
            let provider = AnthropicProvider(credentials: InMemoryCredentialStore(), transport: ScriptedTransport([.body(status: 400, text: body)]),
                                             logSink: sink)
            _ = try? await provider.testConnection(apiKey: try #require(APIKey(lettersOnly)))
            #expect(!sink.messages.joined().contains(lettersOnly), "\(sink.messages)")
            #expect(sink.messages == ["[anthropic] models failed status=400 type=unknown"], "\(sink.messages)")
        }
    }
}
