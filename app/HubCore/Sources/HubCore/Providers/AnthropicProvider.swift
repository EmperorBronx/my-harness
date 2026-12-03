import Foundation

/// Fournisseur Anthropic : API Messages (`POST /v1/messages`, flux SSE) et `GET /v1/models`.
///
/// Verifie contre la documentation du 2026-11-30 :
/// - en-tetes `x-api-key`, `anthropic-version` (defaut `2026-10-21`, version recommandee ; `2023-06-01` reste acceptee) ;
/// - `temperature`, `top_p`, `top_k` ne sont JAMAIS envoyes (400 des `2026-10-21`) ;
/// - evenements : `content_block_delta` (`text_delta`), `message_delta` (`stop_reason`, `usage`), `message_stop`, `error`, `ping`.
public struct AnthropicProvider: AIProvider {
    public static let providerID = ProviderID("anthropic")
    public let descriptor = ProviderDescriptor(
        id: AnthropicProvider.providerID,
        displayName: "Claude (Anthropic)",
        // Page officielle (doc « Get your Claude API key », 2026-11-30). console.anthropic.com redirige (301) vers platform.claude.com.
        keyHelpURL: URL(string: "https://platform.claude.com/settings/keys"),
        keyPrefix: "sk-ant-",
        keyHelpTitle: String(localized: "Créer une clé dans la Console Anthropic", bundle: .module),
        billingNote: String(localized: "L’API Anthropic est facturée à l’usage, séparément de l’abonnement Claude (Pro, Max…). Luina Harness utilise uniquement une clé d’API : la connexion avec un abonnement n’est pas proposée.", bundle: .module)
    )

    /// Modeles courants de la page « Models overview » (consultee le 2026-11-30) : seuls identifiants verifies.
    /// La liste reelle vient de `GET /v1/models` ; celle-ci ne sert que si l'API ne repond pas.
    public var fallbackModels: [ModelInfo] {
        [("claude-opus-5-5", "Claude Opus 5.5"), ("claude-sonnet-5-5", "Claude Sonnet 5.5"), ("claude-haiku-5-5", "Claude Haiku 5.5")]
            .map { ModelInfo(id: $0.0, displayName: $0.1, providerID: AnthropicProvider.providerID) }
    }

    private let credentials: any CredentialStore
    private let transport: any HTTPTransport
    private let baseURL: URL
    private let apiVersion: String
    private let defaultMaxTokens: Int
    private let logger: HubLogger

    package init(
        credentials: any CredentialStore,
        transport: any HTTPTransport,
        baseURL: URL = ProviderSupport.constantURL("https://api.anthropic.com"),
        apiVersion: String = "2026-10-21",
        defaultMaxTokens: Int = 16_000,
        logSink: any HubLogSink = NullLogSink()
    ) {
        self.credentials = credentials
        self.transport = transport
        self.baseURL = baseURL
        self.apiVersion = apiVersion
        self.defaultMaxTokens = defaultMaxTokens
        self.logger = HubLogger(sink: logSink, category: "anthropic")
    }

    // MARK: AIProvider

    public func listModels() async throws(AIError) -> [ModelInfo] {
        let key = try await requireKey()
        return try await fetchModels(apiKey: key)
    }

    public func testConnection(apiKey: APIKey) async throws(AIError) {
        _ = try await fetchModels(apiKey: apiKey)
    }

    public func streamChat(_ request: ChatRequest) -> AsyncThrowingStream<ChatStreamEvent, any Error> {
        ProviderSupport.makeStream { continuation in
            let key = try await requireKey()
            try await run(request, key: key, continuation: continuation)
        }
    }

    // MARK: Implementation

    private func requireKey() async throws(AIError) -> APIKey {
        let stored: APIKey?
        do { stored = try await credentials.load(for: descriptor.id) } catch { throw .missingAPIKey }
        guard let stored else { throw .missingAPIKey }
        return stored
    }

    private func makeRequest(path: String, query: [URLQueryItem] = [], key: APIKey, body: Data? = nil) throws -> URLRequest {
        var components = URLComponents(url: baseURL.appending(path: path), resolvingAgainstBaseURL: false)
        if !query.isEmpty { components?.queryItems = query }
        guard let url = components?.url else { throw AIError.invalidRequest("URL invalide") }
        var request = URLRequest(url: url)
        request.httpMethod = body == nil ? "GET" : "POST"
        request.setValue(key.reveal(), forHTTPHeaderField: "x-api-key")
        request.setValue(apiVersion, forHTTPHeaderField: "anthropic-version")
        if let body {
            request.httpBody = body
            request.setValue("application/json", forHTTPHeaderField: "content-type")
            request.setValue("text/event-stream", forHTTPHeaderField: "accept")
        }
        return request
    }

    private func fetchModels(apiKey: APIKey) async throws(AIError) -> [ModelInfo] {
        try await AIError.wrapping {
            struct Page: Decodable {
                struct Item: Decodable { let id: String; let displayName: String? }
                let data: [Item]
                let hasMore: Bool?
                let lastId: String?
            }
            let decoder = JSONDecoder()
            decoder.keyDecodingStrategy = .convertFromSnakeCase
            var result: [ModelInfo] = []
            var afterID: String?
            for _ in 0..<20 { // borne de securite sur la pagination (`has_more` / `after_id`)
                var query = [URLQueryItem(name: "limit", value: "1000")]
                if let afterID { query.append(URLQueryItem(name: "after_id", value: afterID)) }
                let request = try makeRequest(path: "v1/models", query: query, key: apiKey)
                let (data, head) = try await transport.data(for: request)
                guard (200..<300).contains(head.status) else {
                    let errorBody = String(decoding: data, as: UTF8.self)
                    logger.logModelsFailure(status: head.status, type: ProviderSupport.errorType(from: errorBody), secrets: [apiKey.reveal()])
                    throw classify(head: head, body: errorBody, key: apiKey)
                }
                let page: Page
                do { page = try decoder.decode(Page.self, from: data) } catch {
                    logger.logModelsFailure(status: head.status, type: ProviderErrorType("malformed_response"), secrets: [apiKey.reveal()])
                    throw AIError.malformedResponse("liste de modèles illisible")
                }
                result += page.data.map { ModelInfo(id: $0.id, displayName: $0.displayName ?? $0.id, providerID: descriptor.id) }
                guard page.hasMore == true, let last = page.lastId ?? page.data.last?.id, last != afterID else { break }
                afterID = last
            }
            return result
        }
    }

    private struct Body: Encodable {
        struct Message: Encodable { let role: String; let content: String }
        let model: String
        let maxTokens: Int
        let stream = true
        let system: String?
        let messages: [Message]
        enum CodingKeys: String, CodingKey { case model, maxTokens = "max_tokens", stream, system, messages }
    }

    private func run(
        _ request: ChatRequest,
        key: APIKey,
        continuation: AsyncThrowingStream<ChatStreamEvent, any Error>.Continuation
    ) async throws {
        let systemParts = ([request.systemPrompt].compactMap { $0 } + request.messages.filter { $0.role == .system }.map(\.text))
        let body = Body(
            model: request.model,
            maxTokens: request.maxOutputTokens ?? defaultMaxTokens,
            system: systemParts.isEmpty ? nil : systemParts.joined(separator: "\n\n"),
            messages: request.messages.filter { $0.role != .system }.map { .init(role: $0.role.rawValue, content: $0.text) }
        )
        let urlRequest = try makeRequest(path: "v1/messages", key: key, body: try JSONEncoder().encode(body))

        logger.log(.info, "stream start model=\(request.model) messages=\(request.messages.count)", secrets: [key.reveal()])
        let (head, lines) = try await transport.lines(for: urlRequest)
        guard (200..<300).contains(head.status) else {
            let errorBody = await ProviderSupport.collectBody(lines)
            let error = classify(head: head, body: errorBody, key: key, forChat: true)
            logger.log(.error, "http status=\(head.status) \(error.technicalDetail)", secrets: [key.reveal()])
            throw error
        }

        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        var stopReason: String?
        var outputTokens: Int?
        var finished = false

        for try await line in lines {
            guard let payload = SSE.payload(of: line) else { continue }
            let event: StreamEvent
            do { event = try decoder.decode(StreamEvent.self, from: Data(payload.utf8)) } catch {
                throw AIError.malformedResponse("événement de flux illisible")
            }
            switch event.type {
            case "content_block_delta":
                if event.delta?.type == "text_delta", let text = event.delta?.text, !text.isEmpty {
                    continuation.yield(.delta(text))
                }
            case "message_delta":
                if let reason = event.delta?.stopReason { stopReason = reason }
                if let tokens = event.usage?.outputTokens { outputTokens = tokens }
            case "message_stop":
                finished = true
            case "error":
                throw classifyStreamError(event.error, key: key)
            default:
                break // message_start, content_block_start/stop, ping, types futurs
            }
            if finished { break }
        }
        guard finished else { throw AIError.malformedResponse("flux interrompu avant message_stop") }
        continuation.yield(.finished(FinishInfo(stopReason: stopReason, outputTokens: outputTokens)))
    }

    private struct StreamEvent: Decodable {
        struct Delta: Decodable { let type: String?; let text: String?; let stopReason: String? }
        struct Usage: Decodable { let outputTokens: Int? }
        struct Failure: Decodable { let type: String?; let message: String? }
        let type: String
        let delta: Delta?
        let usage: Usage?
        let error: Failure?
    }

    // MARK: Classification des erreurs

    private func classifyStreamError(_ failure: StreamEvent.Failure?, key: APIKey) -> AIError {
        // Meme nettoyage que les erreurs HTTP : le texte vient aussi du serveur.
        let message = ProviderSupport.displayableMessage(failure?.message ?? "", secrets: [key.reveal()])
        switch failure?.type {
        case "authentication_error", "permission_error": return .invalidAPIKey
        case "rate_limit_error": return .rateLimited(retryAfter: nil)
        case "billing_error": return .quotaExceeded
        case "overloaded_error": return .serverError(status: 529, message: message)
        case "not_found_error": return .modelNotFound(message)
        case "invalid_request_error": return .invalidRequest(message)
        default: return .serverError(status: 500, message: message)
        }
    }

    private func classify(head: HTTPResponseHead, body: String, key: APIKey, forChat: Bool = false) -> AIError {
        let message = ProviderSupport.errorMessage(from: body, secrets: [key.reveal()])
        // Sur l'envoi d'un message, la seule ressource nommee est le modele : 404 = modele introuvable.
        if forChat, head.status == 404 { return .modelNotFound(message) }
        switch head.status {
        case 401, 403: return .invalidAPIKey
        case 402: return .quotaExceeded
        case 429:
            if body.contains("enforced_spend_limit_reached") { return .quotaExceeded }
            return .rateLimited(retryAfter: ProviderSupport.retryAfter(head))
        case 400 where Self.isUnscopedKeyRefusal(body): return .keyNotScopedToWorkspace
        case 400, 404, 413, 422: return .invalidRequest(message)
        default: return .serverError(status: head.status, message: message)
        }
    }

    /// Refus d'une cle qui n'est pas limitee a un espace de travail (`invalid_request_error`). Aucun code dedie n'est fourni : on
    /// exige le nom de l'en-tete que l'app n'envoie jamais ET la mention de la portee. Tout autre libelle reste un
    /// `invalidRequest`, dont le message est montre tel quel.
    private static func isUnscopedKeyRefusal(_ body: String) -> Bool {
        struct Envelope: Decodable {
            struct Inner: Decodable {
                let type: String?
                let message: String?
            }
            let error: Inner?
        }
        guard let error = (try? JSONDecoder().decode(Envelope.self, from: Data(body.utf8)))?.error,
              error.type == "invalid_request_error", let message = error.message?.lowercased() else { return false }
        return message.contains("anthropic-workspace-id") && message.contains("scoped to a workspace")
    }
}
