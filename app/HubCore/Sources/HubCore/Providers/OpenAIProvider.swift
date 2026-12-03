import Foundation

/// Fournisseur OpenAI : API **Responses** (`POST /v1/responses`, flux SSE) et `GET /v1/models`.
///
/// Choix de l'API (documentation officielle consultee le 2026-11-30, developers.openai.com) :
/// - La page « Migrate to the Responses API » indique que Chat Completions reste supporte mais que Responses est recommandee
///   pour tout nouveau projet ; la page des modeles ne decrit les modeles recents que via Responses.
/// - Authentification : `Authorization: Bearer <cle>` (reference « Overview »). Aucun en-tete d'organisation/projet n'est envoye.
/// - Flux : evenements semantiques types (`response.output_text.delta` -> `delta`, `response.completed`, `response.incomplete`,
///   `response.failed`, `error`). Seules les lignes `data:` sont lues ; chacune est un JSON complet portant `type`.
/// - `store: false` : la reponse n'est pas conservee cote OpenAI (le defaut documente est `true`, 30 jours au moins).
/// - Ni `temperature` ni `top_p` ni `reasoning` ne sont envoyes (certains modeles recents refusent des reglages).
///   `max_output_tokens` n'est envoye que si l'appelant le demande (minimum documente : 16).
/// - Codes d'erreur : table « Error codes » (401, 403 pays non supporte, 429 debit / `credit_balance_exhausted` /
///   `*_spend_limit_exceeded` / `organization_usage_limit_exceeded`, 500, 503).
///
/// NON confirme par la documentation lue (a valider avec une vraie cle) : la forme exacte du corps d'erreur HTTP
/// (`{"error":{"message","type","code"}}`, lue de facon tolerante), le code renvoye pour un modele inconnu (le 404 sur
/// `/v1/responses` et le code `model_not_found` sont traites comme « modele introuvable »), le prefixe `sk-` des cles
/// (indice non bloquant) et le filtrage des modeles non conversationnels de `GET /v1/models` (la reference ne documente
/// que `id`, `created`, `owned_by` : aucune capacite), fait donc par une liste d'exclusion heuristique.
public struct OpenAIProvider: AIProvider {
    public static let providerID = ProviderID("openai")
    public let descriptor = ProviderDescriptor(
        id: OpenAIProvider.providerID,
        displayName: "OpenAI",
        // Page citee par la table « Error codes » de la documentation OpenAI.
        keyHelpURL: URL(string: "https://platform.openai.com/settings/organization/api-keys"),
        keyPrefix: "sk-",
        keyHelpTitle: String(localized: "Créer une clé sur la plateforme OpenAI", bundle: .module),
        billingNote: String(localized: "L’API OpenAI est facturée à l’usage ; une clé d’API est distincte d’un abonnement ChatGPT.", bundle: .module)
    )

    /// Identifiants verifies sur les pages de modeles (« Model ID » : `gpt-6.2-astra`, `gpt-6.2-sol`, `gpt-6-luna`), 2026-11-30.
    /// La liste reelle vient de `GET /v1/models` ; celle-ci ne sert que si l'API ne repond pas.
    public var fallbackModels: [ModelInfo] {
        [("gpt-6.2-astra", "GPT-6.2 Astra"), ("gpt-6.2-sol", "GPT-6.2 Sol"), ("gpt-6-luna", "GPT-6 Luna")]
            .map { ModelInfo(id: $0.0, displayName: $0.1, providerID: OpenAIProvider.providerID) }
    }

    private let credentials: any CredentialStore
    private let transport: any HTTPTransport
    private let baseURL: URL
    private let logger: HubLogger

    package init(
        credentials: any CredentialStore,
        transport: any HTTPTransport,
        baseURL: URL = ProviderSupport.constantURL("https://api.openai.com"),
        logSink: any HubLogSink = NullLogSink()
    ) {
        self.credentials = credentials
        self.transport = transport
        self.baseURL = baseURL
        self.logger = HubLogger(sink: logSink, category: "openai")
    }

    // MARK: AIProvider

    public func listModels() async throws(AIError) -> [ModelInfo] {
        let key = try await requireKey()
        return try await fetchModels(apiKey: key)
    }

    /// Appel authentifie sans cout : `GET /v1/models`.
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

    private func makeRequest(path: String, key: APIKey, body: Data? = nil) throws -> URLRequest {
        var request = URLRequest(url: baseURL.appending(path: path))
        request.httpMethod = body == nil ? "GET" : "POST"
        request.setValue("Bearer \(key.reveal())", forHTTPHeaderField: "Authorization")
        if let body {
            request.httpBody = body
            request.setValue("application/json", forHTTPHeaderField: "content-type")
            request.setValue("text/event-stream", forHTTPHeaderField: "accept")
        }
        return request
    }

    /// Fragments d'identifiant qui designent un modele non conversationnel (heuristique, voir l'en-tete du type).
    private static let nonChatMarkers = [
        "embedding", "whisper", "tts", "dall-e", "moderation", "transcribe", "image", "realtime", "audio",
        "sora", "babbage", "davinci", "-live"
    ]

    private func fetchModels(apiKey: APIKey) async throws(AIError) -> [ModelInfo] {
        try await AIError.wrapping {
            struct List: Decodable {
                struct Item: Decodable { let id: String; let created: Int? }
                let data: [Item]
            }
            let request = try makeRequest(path: "v1/models", key: apiKey)
            let (data, head) = try await transport.data(for: request)
            guard (200..<300).contains(head.status) else {
                let errorBody = String(decoding: data, as: UTF8.self)
                logger.logModelsFailure(status: head.status, type: ProviderSupport.errorType(from: errorBody), secrets: [apiKey.reveal()])
                throw classify(status: head.status, headers: head.headers, body: errorBody, key: apiKey, forChat: false)
            }
            let list: List
            do { list = try JSONDecoder().decode(List.self, from: data) } catch {
                logger.logModelsFailure(status: head.status, type: ProviderErrorType("malformed_response"), secrets: [apiKey.reveal()])
                throw AIError.malformedResponse("liste de modèles illisible")
            }
            // Les plus recents d'abord (`created`, documente) : l'ordre de la reponse n'est pas specifie.
            let sorted = list.data.sorted { ($0.created ?? 0) > ($1.created ?? 0) }
            let chat = sorted.filter { item in
                let id = item.id.lowercased()
                return !Self.nonChatMarkers.contains { id.contains($0) }
            }
            return (chat.isEmpty ? sorted : chat).map { ModelInfo(id: $0.id, displayName: $0.id, providerID: descriptor.id) }
        }
    }

    private struct Body: Encodable {
        struct Message: Encodable { let role: String; let content: String }
        let model: String
        let input: [Message]
        let instructions: String?
        let stream = true
        let store = false
        let maxOutputTokens: Int?
        enum CodingKeys: String, CodingKey { case model, input, instructions, stream, store, maxOutputTokens = "max_output_tokens" }
    }

    private func run(
        _ request: ChatRequest,
        key: APIKey,
        continuation: AsyncThrowingStream<ChatStreamEvent, any Error>.Continuation
    ) async throws {
        guard !request.model.isEmpty else { throw AIError.invalidRequest("identifiant de modèle vide") }
        let systemParts = ([request.systemPrompt].compactMap { $0 } + request.messages.filter { $0.role == .system }.map(\.text))
        let body = Body(
            model: request.model,
            input: request.messages.filter { $0.role != .system }.map { .init(role: $0.role.rawValue, content: $0.text) },
            instructions: systemParts.isEmpty ? nil : systemParts.joined(separator: "\n\n"),
            maxOutputTokens: request.maxOutputTokens.map { max(16, $0) }
        )
        let urlRequest = try makeRequest(path: "v1/responses", key: key, body: try JSONEncoder().encode(body))

        logger.log(.info, "stream start model=\(request.model) messages=\(request.messages.count)", secrets: [key.reveal()])
        let (head, lines) = try await transport.lines(for: urlRequest)
        guard (200..<300).contains(head.status) else {
            let errorBody = await ProviderSupport.collectBody(lines)
            let error = classify(status: head.status, headers: head.headers, body: errorBody, key: key, forChat: true)
            logger.log(.error, "http status=\(head.status) \(error.technicalDetail)", secrets: [key.reveal()])
            throw error
        }

        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        for try await line in lines {
            guard let payload = SSE.payload(of: line) else { continue }
            let event: StreamEvent
            do { event = try decoder.decode(StreamEvent.self, from: Data(payload.utf8)) } catch {
                throw AIError.malformedResponse("événement de flux illisible")
            }
            switch event.type {
            case "response.output_text.delta", "response.refusal.delta":
                if let text = event.delta, !text.isEmpty { continuation.yield(.delta(text)) }
            case "response.completed":
                continuation.yield(.finished(FinishInfo(stopReason: "completed", outputTokens: event.response?.usage?.outputTokens)))
                return
            case "response.incomplete":
                // Reponse tronquee (plafond de jetons, filtre de contenu) : le texte recu est valide, la raison est exposee.
                let reason = event.response?.incompleteDetails?.reason ?? "incomplete"
                continuation.yield(.finished(FinishInfo(stopReason: reason, outputTokens: event.response?.usage?.outputTokens)))
                return
            case "response.failed":
                throw classifyFailure(code: event.response?.error?.code, message: event.response?.error?.message, key: key)
            case "error":
                throw classifyFailure(code: event.code, message: event.message, key: key)
            default:
                break // response.created, in_progress, output_item.*, content_part.*, output_text.done, types futurs
            }
        }
        throw AIError.malformedResponse("flux interrompu avant response.completed")
    }

    private struct StreamEvent: Decodable {
        struct Failure: Decodable { let code: String?; let message: String? }
        struct Incomplete: Decodable { let reason: String? }
        struct Usage: Decodable { let outputTokens: Int? }
        struct Response: Decodable {
            let error: Failure?
            let incompleteDetails: Incomplete?
            let usage: Usage?
        }
        let type: String
        let delta: String?
        let response: Response?
        let code: String?
        let message: String?
    }

    // MARK: Classification des erreurs

    private static let quotaCodes: Set<String> = [
        "credit_balance_exhausted", "insufficient_quota", "organization_spend_limit_exceeded",
        "project_spend_limit_exceeded", "organization_usage_limit_exceeded"
    ]

    /// Erreur survenue dans le flux (`response.failed`, `error`).
    private func classifyFailure(code: String?, message: String?, key: APIKey) -> AIError {
        let clean = ProviderSupport.displayableMessage(message ?? "", secrets: [key.reveal()])
        switch code {
        case "rate_limit_exceeded": return .rateLimited(retryAfter: nil)
        case .some(let c) where Self.quotaCodes.contains(c): return .quotaExceeded
        case "model_not_found": return .modelNotFound(clean)
        case "server_error": return .serverError(status: 500, message: clean)
        case nil: return .serverError(status: 500, message: clean)
        default: return .invalidRequest(clean)
        }
    }

    /// Corps d'erreur HTTP, lu de facon tolerante (forme non confirmee par la documentation lue).
    private struct ErrorBody: Decodable {
        struct Inner: Decodable {
            let message: String?
            let type: String?
            let code: String?
            init(from decoder: any Decoder) throws {
                let c = try decoder.container(keyedBy: Keys.self)
                message = try? c.decode(String.self, forKey: .message)
                type = try? c.decode(String.self, forKey: .type)
                code = try? c.decode(String.self, forKey: .code)
            }
            enum Keys: String, CodingKey { case message, type, code }
        }
        let error: Inner?
    }

    private func classify(status: Int, headers: [String: String], body: String, key: APIKey, forChat: Bool) -> AIError {
        let message = ProviderSupport.errorMessage(from: body, secrets: [key.reveal()])
        let parsed = body.data(using: .utf8).flatMap { try? JSONDecoder().decode(ErrorBody.self, from: $0) }?.error
        let code = parsed?.code ?? ""
        let type = parsed?.type ?? ""
        if code == "model_not_found" { return .modelNotFound(message) }
        if Self.quotaCodes.contains(code) || type == "insufficient_quota" { return .quotaExceeded }
        switch status {
        case 401: return .invalidAPIKey
        case 403:
            // « Country, region, or territory not supported » : la cle n'est pas en cause. Lu dans le message decode, sinon dans le
            // corps brut (le message affichable, lui, est vide sans `error.message`).
            if (parsed?.message ?? body).localizedCaseInsensitiveContains("country, region, or territory") { return .invalidRequest(message) }
            return .invalidAPIKey
        case 402: return .quotaExceeded
        case 404: return forChat ? .modelNotFound(message) : .invalidRequest(message)
        case 429: return .rateLimited(retryAfter: ProviderSupport.retryAfter(HTTPResponseHead(status: status, headers: headers)))
        case 400, 413, 422: return .invalidRequest(message)
        default: return .serverError(status: status, message: message)
        }
    }
}
