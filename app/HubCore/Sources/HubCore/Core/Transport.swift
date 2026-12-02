import Foundation

/// Entete de reponse HTTP (noms d'en-tetes en minuscules).
public struct HTTPResponseHead: Sendable, Hashable {
    public let status: Int
    public let headers: [String: String]
    public init(status: Int, headers: [String: String] = [:]) {
        self.status = status
        self.headers = headers
    }
}

/// Abstraction reseau injectable : `URLSessionTransport` en production, un transport scripte dans les tests.
///
/// `lines` renvoie les lignes du corps au fil de l'eau. Mettre fin a l'iteration du flux
/// (ou annuler la tache consommatrice) DOIT annuler la requete sous-jacente.
public protocol HTTPTransport: Sendable {
    func data(for request: URLRequest) async throws -> (Data, HTTPResponseHead)
    func lines(for request: URLRequest) async throws -> (HTTPResponseHead, AsyncThrowingStream<String, any Error>)
}

public struct URLSessionTransport: HTTPTransport {
    private let session: URLSession

    public init(session: URLSession = URLSession(configuration: .ephemeral)) {
        self.session = session
    }

    public func data(for request: URLRequest) async throws -> (Data, HTTPResponseHead) {
        let (data, response) = try await session.data(for: request)
        return (data, try Self.head(of: response))
    }

    public func lines(for request: URLRequest) async throws -> (HTTPResponseHead, AsyncThrowingStream<String, any Error>) {
        let (bytes, response) = try await session.bytes(for: request)
        let head = try Self.head(of: response)
        let (stream, continuation) = AsyncThrowingStream<String, any Error>.makeStream()
        let task = Task {
            do {
                // NB : `bytes.lines` omet les lignes vides ; les deux API lues ne s'en servent pas
                // (chaque ligne `data:` est un JSON complet, voir `SSE`).
                for try await line in bytes.lines {
                    continuation.yield(line)
                }
                continuation.finish()
            } catch {
                continuation.finish(throwing: error)
            }
        }
        continuation.onTermination = { _ in task.cancel() }
        return (head, stream)
    }

    private static func head(of response: URLResponse) throws -> HTTPResponseHead {
        guard let http = response as? HTTPURLResponse else { throw URLError(.badServerResponse) }
        var headers: [String: String] = [:]
        for (key, value) in http.allHeaderFields {
            if let k = key as? String, let v = value as? String { headers[k.lowercased()] = v }
        }
        return HTTPResponseHead(status: http.statusCode, headers: headers)
    }
}

/// Decodage minimal du format Server-Sent Events : on ne retient que les lignes `data:`.
enum SSE {
    static func payload(of line: String) -> String? {
        guard line.hasPrefix("data:") else { return nil }
        var payload = line.dropFirst(5)
        if payload.first == " " { payload = payload.dropFirst() }
        let text = String(payload)
        return text.isEmpty || text == "[DONE]" ? nil : text
    }
}
