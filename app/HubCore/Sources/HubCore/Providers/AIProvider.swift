import Foundation

/// Contrat d'un fournisseur d'IA. Ajouter un fournisseur = ecrire un type conforme et l'enregistrer
/// dans le `ProviderRegistry` ; ni les vues ni `ChatService` ne changent.
///
/// Contrat de flux (`streamChat`) :
/// - emet des `.delta` puis exactement un `.finished`, ou termine en lancant une `AIError` ;
/// - mettre fin a l'iteration / annuler la tache consommatrice annule la requete reseau ;
/// - aucune cle d'API, aucun corps de requete dans les erreurs ni les journaux.
public protocol AIProvider: Sendable {
    var descriptor: ProviderDescriptor { get }
    func listModels() async throws(AIError) -> [ModelInfo]
    func streamChat(_ request: ChatRequest) -> AsyncThrowingStream<ChatStreamEvent, any Error>
    /// Verifie qu'une cle est acceptee (appel authentifie leger : liste des modeles).
    func testConnection(apiKey: APIKey) async throws(AIError)
    /// Liste de secours quand `listModels` echoue (hors ligne, quota...). Jamais la source de verite.
    var fallbackModels: [ModelInfo] { get }
}

public extension AIProvider {
    var id: ProviderID { descriptor.id }
    var fallbackModels: [ModelInfo] { [] }
}

/// Registre des fournisseurs. Point unique d'extension.
public actor ProviderRegistry {
    private var providers: [ProviderID: any AIProvider] = [:]

    public init(providers: [any AIProvider] = []) {
        for provider in providers { self.providers[provider.id] = provider }
    }

    public func register(_ provider: any AIProvider) { providers[provider.id] = provider }

    public func provider(for id: ProviderID) -> (any AIProvider)? { providers[id] }

    public func descriptors() -> [ProviderDescriptor] {
        providers.values.map(\.descriptor).sorted { $0.displayName < $1.displayName }
    }

    public func listModels(for id: ProviderID) async throws(AIError) -> [ModelInfo] {
        try await requireProvider(id).listModels()
    }

    func requireProvider(_ id: ProviderID) throws(AIError) -> any AIProvider {
        guard let provider = providers[id] else { throw .invalidRequest("Fournisseur inconnu : \(id.rawValue)") }
        return provider
    }
}

/// Aides partagees par les implementations.
enum ProviderSupport {
    /// Fabrique un flux dont la production tourne dans une tache annulee a la terminaison du flux.
    static func makeStream(
        _ body: @escaping @Sendable (AsyncThrowingStream<ChatStreamEvent, any Error>.Continuation) async throws -> Void
    ) -> AsyncThrowingStream<ChatStreamEvent, any Error> {
        let (stream, continuation) = AsyncThrowingStream<ChatStreamEvent, any Error>.makeStream()
        let task = Task {
            do {
                try await body(continuation)
                continuation.finish()
            } catch {
                continuation.finish(throwing: AIError.normalize(error))
            }
        }
        continuation.onTermination = { _ in task.cancel() }
        return stream
    }

    /// Lit au plus ~8 Ko du corps d'une reponse d'erreur.
    static func collectBody(_ lines: AsyncThrowingStream<String, any Error>) async -> String {
        var body = ""
        do {
            for try await line in lines {
                body += line + "\n"
                if body.utf8.count > 8_192 { break }
            }
        } catch {}
        return body
    }

    static func constantURL(_ string: StaticString) -> URL {
        guard let url = URL(string: "\(string)") else { preconditionFailure("URL constante invalide") }
        return url
    }

    static func retryAfter(_ head: HTTPResponseHead) -> TimeInterval? {
        head.headers["retry-after"].flatMap { TimeInterval($0.trimmingCharacters(in: .whitespaces)) }
    }

    /// Extrait `error.message` d'un corps JSON d'erreur, nettoye et tronque.
    static func errorMessage(from body: String, secrets: [String]) -> String {
        struct Envelope: Decodable {
            struct Inner: Decodable { let message: String? }
            let error: Inner?
        }
        var text = body.trimmingCharacters(in: .whitespacesAndNewlines)
        if let data = body.data(using: .utf8), let env = try? JSONDecoder().decode(Envelope.self, from: data),
           let message = env.error?.message {
            text = message
        }
        let cleaned = SecretScrubber.scrub(text, secrets: secrets)
        return String(cleaned.prefix(300))
    }
}
