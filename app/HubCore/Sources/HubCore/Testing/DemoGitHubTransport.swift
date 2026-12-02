#if DEBUG
import Foundation
import Synchronization

/// Transport de demonstration et de test pour le test du jeton GitHub : AUCUN reseau. Absent de Release (`#if DEBUG`).
/// Le scenario depend d'un mot-cle dans le jeton FACTICE saisi (jamais journalise ni renvoye) :
/// `invalide` : refuse (401) ; `reseau` : hors ligne ; `lent` : ne repond pas (delai de 10 s) ; `ecriture` : valide, portee d'ecriture
/// detectee (avertissement non bloquant) ; `indisponible` : erreur GitHub (503) ; `revoque` : valide au PREMIER test (enregistrement),
/// refuse ensuite (etat « Invalide ») ; `coupure` : valide au premier test, hors ligne ensuite (etat « Non verifie ») ;
/// tout autre jeton : valide, droits non detectables (comme un jeton « a granularite fine »).
final class DemoGitHubTransport: HTTPTransport {
    private let calls = Mutex<[String: Int]>([:])

    private func callNumber(for authorization: String) -> Int {
        calls.withLock { counts in
            counts[authorization, default: 0] += 1
            return counts[authorization] ?? 1
        }
    }

    func data(for request: URLRequest) async throws -> (Data, HTTPResponseHead) {
        let authorization = request.value(forHTTPHeaderField: "Authorization")?.lowercased() ?? ""
        let call = callNumber(for: authorization)
        if authorization.contains("revoque"), call > 1 { return (Data(#"{"message":"Bad credentials"}"#.utf8), HTTPResponseHead(status: 401)) }
        if authorization.contains("coupure"), call > 1 { throw URLError(.notConnectedToInternet) }
        if authorization.contains("reseau") { throw URLError(.notConnectedToInternet) }
        if authorization.contains("lent") {
            try await Task.sleep(for: .seconds(60))
            throw URLError(.timedOut)
        }
        if authorization.contains("invalide") { return (Data(#"{"message":"Bad credentials"}"#.utf8), HTTPResponseHead(status: 401)) }
        if authorization.contains("indisponible") { return (Data("{}".utf8), HTTPResponseHead(status: 503)) }
        if authorization.contains("ecriture") {
            return (Data("{}".utf8), HTTPResponseHead(status: 200, headers: ["x-oauth-scopes": "repo, read:org"]))
        }
        return (Data("{}".utf8), HTTPResponseHead(status: 200))
    }

    func lines(for request: URLRequest) async throws -> (HTTPResponseHead, AsyncThrowingStream<String, any Error>) {
        throw URLError(.unsupportedURL)
    }
}
#endif
