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

    /// Borne d'un message de fournisseur conserve ou affiche (en points de code).
    static let messageLimit = 300

    /// Texte d'un fournisseur destine a etre montre ou conserve : NON FIABLE. Dans cet ordre : secrets connus masques meme coupes
    /// (`maskingSplitSecrets`), caracteres de controle et de format (bidirectionnels, largeur nulle) retires, formes de secrets
    /// masquees, borne a `messageLimit`. Le retrait vient AVANT le masquage par forme : une cle coupee par un caractere invisible
    /// est ainsi reconstituee puis masquee. Vaut pour les erreurs HTTP comme pour les erreurs recues pendant le flux.
    static func displayableMessage(_ text: String, secrets: [String]) -> String {
        var flat = String.UnicodeScalarView()
        for scalar in maskingSplitSecrets(text, secrets: secrets).unicodeScalars {
            switch scalar.properties.generalCategory {
            case .control, .format, .lineSeparator, .paragraphSeparator:
                if scalar.properties.isWhitespace { flat.append(" ") } // retour a la ligne, tabulation : separent des mots
            default:
                flat.append(scalar)
            }
        }
        let cleaned = SecretScrubber.scrub(String(flat), secrets: secrets).trimmingCharacters(in: .whitespaces)
        return String(String.UnicodeScalarView(cleaned.unicodeScalars.prefix(messageLimit)))
    }

    /// Masque chaque secret connu meme coupe par des blancs, des retours a la ligne, des caracteres de controle ou de format, ou des
    /// points de code sans rendu (une cle n'en contient aucun) : la recherche se fait sans eux, et tout le passage d'origine est
    /// remplace. Sans cela, un retour a la ligne devient une espace avant le masquage et la cle reste lisible.
    private static func maskingSplitSecrets(_ text: String, secrets: [String]) -> String {
        func isFiller(_ scalar: Unicode.Scalar) -> Bool {
            if scalar.properties.isWhitespace || scalar.properties.isDefaultIgnorableCodePoint { return true }
            switch scalar.properties.generalCategory {
            case .control, .format, .lineSeparator, .paragraphSeparator: return true
            default: return false
            }
        }
        var scalars = Array(text.unicodeScalars)
        for secret in secrets {
            let needle = secret.unicodeScalars.filter { !isFiller($0) }.map { $0 }
            guard needle.count >= 4 else { continue }
            let positions = scalars.indices.filter { !isFiller(scalars[$0]) }
            var matches: [ClosedRange<Int>] = []
            var start = 0
            while start + needle.count <= positions.count {
                if needle.indices.allSatisfy({ scalars[positions[start + $0]] == needle[$0] }) {
                    matches.append(positions[start]...positions[start + needle.count - 1])
                    start += needle.count
                } else {
                    start += 1
                }
            }
            for match in matches.reversed() { scalars.replaceSubrange(match, with: SecretScrubber.placeholder.unicodeScalars) }
        }
        var result = String.UnicodeScalarView()
        result.append(contentsOf: scalars)
        return String(result)
    }

    /// Type d'erreur annonce par le fournisseur (`error.type` ; `error.status` chez Gemini), pour le journal : filtre par
    /// `ProviderErrorType`.
    static func errorType(from body: String) -> ProviderErrorType {
        struct Envelope: Decodable {
            struct Inner: Decodable {
                let type: String?
                let status: String?
            }
            let error: Inner?
        }
        let inner = (try? JSONDecoder().decode(Envelope.self, from: Data(body.utf8)))?.error
        return ProviderErrorType(inner?.type ?? inner?.status)
    }

    /// Extrait `error.message` d'un corps JSON d'erreur, nettoye et tronque. Sans ce champ (page d'un mandataire, HTML, JSON d'une
    /// autre forme), le resultat est VIDE : aucun extrait du corps n'est repris. Les classements qui lisent le corps le lisent
    /// eux-memes.
    static func errorMessage(from body: String, secrets: [String]) -> String {
        struct Envelope: Decodable {
            struct Inner: Decodable { let message: String? }
            let error: Inner?
        }
        let message = (try? JSONDecoder().decode(Envelope.self, from: Data(body.utf8)))?.error?.message
        return displayableMessage(message ?? "", secrets: secrets)
    }
}
