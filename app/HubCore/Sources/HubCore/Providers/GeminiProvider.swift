import Foundation

/// Fournisseur Google Gemini : `POST /v1beta/models/{model}:streamGenerateContent?alt=sse` et `GET /v1beta/models`.
///
/// Verifie contre la documentation du 2026-11-30 : endpoints et en-tete `x-goog-api-key` (la cle n'est PAS dans l'URL).
/// Les parametres `temperature`/`top_p`/`top_k` ne sont pas envoyes (ignores par les modeles recents).
/// Non verifie en conditions reelles (pas de cle) : le parametre `alt=sse` vient de la documentation REST usuelle de Gemini.
public struct GeminiProvider: AIProvider {
    public static let providerID = ProviderID("gemini")
    public let descriptor = ProviderDescriptor(
        id: GeminiProvider.providerID,
        displayName: "Gemini (Google)",
        keyHelpURL: URL(string: "https://aistudio.google.com/apikey"),
        keyPrefix: "AIza",
        keyHelpTitle: String(localized: "Créer une clé dans Google AI Studio", bundle: .module)
    )

    /// Codes de modele de la page « Models » de l'API Gemini (consultee le 2026-11-30). `gemini-2.5-*` y est marque obsolete.
    /// La liste reelle vient de `GET /v1beta/models` ; celle-ci ne sert que si l'API ne repond pas.
    public var fallbackModels: [ModelInfo] {
        [("gemini-4-carbon", "Gemini 4 Carbon"), ("gemini-4-neon", "Gemini 4 Neon"), ("gemini-3.8-flash", "Gemini 3.8 Flash")]
            .map { ModelInfo(id: $0.0, displayName: $0.1, providerID: GeminiProvider.providerID) }
    }

    private let credentials: any CredentialStore
    private let transport: any HTTPTransport
    private let baseURL: URL
    private let logger: HubLogger

    package init(
        credentials: any CredentialStore,
        transport: any HTTPTransport,
        baseURL: URL = ProviderSupport.constantURL("https://generativelanguage.googleapis.com"),
        logSink: any HubLogSink = NullLogSink()
    ) {
        self.credentials = credentials
        self.transport = transport
        self.baseURL = baseURL
        self.logger = HubLogger(sink: logSink, category: "gemini")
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
        request.setValue(key.reveal(), forHTTPHeaderField: "x-goog-api-key")
        if let body {
            request.httpBody = body
            request.setValue("application/json", forHTTPHeaderField: "content-type")
        }
        return request
    }

    private func fetchModels(apiKey: APIKey) async throws(AIError) -> [ModelInfo] {
        try await AIError.wrapping {
            struct Page: Decodable {
                struct Item: Decodable {
                    let name: String
                    let displayName: String?
                    let supportedGenerationMethods: [String]?
                }
                let models: [Item]?
                let nextPageToken: String?
            }
            var result: [ModelInfo] = []
            var pageToken: String?
            for _ in 0..<10 { // borne de securite sur la pagination
                var query = [URLQueryItem(name: "pageSize", value: "200")]
                if let pageToken { query.append(URLQueryItem(name: "pageToken", value: pageToken)) }
                let request = try makeRequest(path: "v1beta/models", query: query, key: apiKey)
                let (data, head) = try await transport.data(for: request)
                guard (200..<300).contains(head.status) else {
                    let errorBody = String(decoding: data, as: UTF8.self)
                    logger.logModelsFailure(status: head.status, type: ProviderSupport.errorType(from: errorBody), secrets: [apiKey.reveal()])
                    throw classify(head: head, body: errorBody, key: apiKey)
                }
                let page: Page
                do { page = try JSONDecoder().decode(Page.self, from: data) } catch {
                    logger.logModelsFailure(status: head.status, type: ProviderErrorType("malformed_response"), secrets: [apiKey.reveal()])
                    throw AIError.malformedResponse("liste de modèles illisible")
                }
                for item in page.models ?? [] where item.supportedGenerationMethods?.contains("generateContent") ?? true {
                    let id = item.name.hasPrefix("models/") ? String(item.name.dropFirst(7)) : item.name
                    result.append(ModelInfo(id: id, displayName: item.displayName ?? id, providerID: descriptor.id))
                }
                guard let next = page.nextPageToken, !next.isEmpty else { break }
                pageToken = next
            }
            return result
        }
    }

    private struct Body: Encodable {
        struct Part: Encodable { let text: String }
        struct Content: Encodable { let role: String?; let parts: [Part] }
        struct GenerationConfig: Encodable { let maxOutputTokens: Int }
        let contents: [Content]
        let systemInstruction: Content?
        let generationConfig: GenerationConfig?
    }

    private func run(
        _ request: ChatRequest,
        key: APIKey,
        continuation: AsyncThrowingStream<ChatStreamEvent, any Error>.Continuation
    ) async throws {
        guard !request.model.isEmpty, request.model.allSatisfy({ $0.isLetter || $0.isNumber || "._-".contains($0) }) else {
            throw AIError.invalidRequest("identifiant de modèle invalide")
        }
        let systemParts = ([request.systemPrompt].compactMap { $0 } + request.messages.filter { $0.role == .system }.map(\.text))
        let body = Body(
            contents: request.messages.filter { $0.role != .system }.map {
                .init(role: $0.role == .assistant ? "model" : "user", parts: [.init(text: $0.text)])
            },
            systemInstruction: systemParts.isEmpty ? nil : .init(role: nil, parts: [.init(text: systemParts.joined(separator: "\n\n"))]),
            generationConfig: request.maxOutputTokens.map { .init(maxOutputTokens: $0) }
        )
        let urlRequest = try makeRequest(
            path: "v1beta/models/\(request.model):streamGenerateContent",
            query: [URLQueryItem(name: "alt", value: "sse")],
            key: key,
            body: try JSONEncoder().encode(body)
        )

        logger.log(.info, "stream start model=\(request.model) messages=\(request.messages.count)", secrets: [key.reveal()])
        let (head, lines) = try await transport.lines(for: urlRequest)
        guard (200..<300).contains(head.status) else {
            let errorBody = await ProviderSupport.collectBody(lines)
            var error = classify(head: head, body: errorBody, key: key)
            // Sur l'envoi d'un message, la seule ressource nommee est le modele : 404 = modele introuvable.
            if head.status == 404, case .invalidRequest(let detail) = error { error = .modelNotFound(detail) }
            logger.log(.error, "http status=\(head.status) \(error.technicalDetail)", secrets: [key.reveal()])
            throw error
        }

        var stopReason: String?
        var outputTokens: Int?
        var sawFinish = false

        for try await line in lines {
            guard let payload = SSE.payload(of: line) else { continue }
            let chunk: Chunk
            do { chunk = try JSONDecoder().decode(Chunk.self, from: Data(payload.utf8)) } catch {
                throw AIError.malformedResponse("fragment de flux illisible")
            }
            if let failure = chunk.error {
                let mapped = classifyChunkError(failure, key: key)
                if failure.code == 404, case .invalidRequest(let detail) = mapped { throw AIError.modelNotFound(detail) }
                throw mapped
            }
            if let blocked = chunk.promptFeedback?.blockReason {
                throw AIError.invalidRequest("requête bloquée : \(ProviderSupport.displayableMessage(blocked, secrets: [key.reveal()]))")
            }
            if let tokens = chunk.usageMetadata?.candidatesTokenCount { outputTokens = tokens }
            for candidate in chunk.candidates ?? [] {
                for part in candidate.content?.parts ?? [] where part.thought != true {
                    if let text = part.text, !text.isEmpty { continuation.yield(.delta(text)) }
                }
                if let reason = candidate.finishReason {
                    stopReason = reason
                    sawFinish = true
                }
            }
        }
        guard sawFinish else { throw AIError.malformedResponse("flux interrompu avant finishReason") }
        continuation.yield(.finished(FinishInfo(stopReason: stopReason, outputTokens: outputTokens)))
    }

    private struct Chunk: Decodable {
        struct Part: Decodable { let text: String?; let thought: Bool? }
        struct Content: Decodable { let parts: [Part]? }
        struct Candidate: Decodable { let content: Content?; let finishReason: String? }
        struct Feedback: Decodable { let blockReason: String? }
        struct Usage: Decodable { let candidatesTokenCount: Int? }
        struct Failure: Decodable { let code: Int?; let message: String?; let status: String? }
        let candidates: [Candidate]?
        let promptFeedback: Feedback?
        let usageMetadata: Usage?
        let error: Failure?
    }

    // MARK: Classification des erreurs

    private func classifyChunkError(_ failure: Chunk.Failure, key: APIKey) -> AIError {
        let message = ProviderSupport.displayableMessage(failure.message ?? "", secrets: [key.reveal()])
        return mapStatus(failure.code ?? 500, googleStatus: failure.status, message: message, retryAfter: nil, rawBody: failure.message ?? "")
    }

    private func classify(head: HTTPResponseHead, body: String, key: APIKey) -> AIError {
        mapStatus(
            head.status,
            googleStatus: nil,
            message: ProviderSupport.errorMessage(from: body, secrets: [key.reveal()]),
            retryAfter: ProviderSupport.retryAfter(head),
            rawBody: body
        )
    }

    /// 429 `RESOURCE_EXHAUSTED` couvre debit ET quota sans moyen fiable de les distinguer : traite comme `rateLimited`.
    private func mapStatus(_ status: Int, googleStatus: String?, message: String, retryAfter: TimeInterval?, rawBody: String) -> AIError {
        if rawBody.contains("API_KEY_INVALID") || rawBody.localizedCaseInsensitiveContains("API key not valid")
            || rawBody.localizedCaseInsensitiveContains("API key expired") {
            return .invalidAPIKey
        }
        switch status {
        case 401, 403: return .invalidAPIKey
        case 402: return .quotaExceeded
        case 429: return .rateLimited(retryAfter: retryAfter)
        case 400, 404, 413, 422: return .invalidRequest(message)
        default: return .serverError(status: status, message: message)
        }
    }
}
