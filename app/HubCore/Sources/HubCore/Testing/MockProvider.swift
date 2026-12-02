import Foundation
import Synchronization

/// Fournisseur scripte pour les tests et les previews. Aucun reseau.
public final class MockProvider: AIProvider {
    public enum Step: Sendable, Hashable {
        case delta(String)
        case wait(Duration)
        case fail(AIError)
    }

    public let descriptor: ProviderDescriptor
    private let script: [Step]
    private let models: [ModelInfo]
    private let responder: (@Sendable (ChatRequest) -> [Step])?
    private let keyResponder: (@Sendable (String) -> [Step])?
    private let state = Mutex(State())

    private struct State {
        var requests: [ChatRequest] = []
        var terminatedEarly = 0
        var completed = 0
        var connectionFailure: AIError?
        var listCalls = 0
    }

    /// Demonstration : `listModels` reussit une premiere fois puis echoue (reseau), pour atteindre « liste non actualisee ».
    private let listFailsAfterFirst: Bool

    public init(
        id: ProviderID = "mock",
        displayName: String = "Mock",
        script: [Step] = [.delta("Bonjour"), .delta(" le monde")],
        models: [String] = ["mock-1"]
    ) {
        self.descriptor = ProviderDescriptor(id: id, displayName: displayName)
        self.script = script
        self.models = models.map { ModelInfo(id: $0, displayName: $0, providerID: id) }
        self.responder = nil
        self.keyResponder = nil
        self.listFailsAfterFirst = false
    }

    /// Fournisseur de demonstration : scenario choisi d'apres la requete (`responder`) et d'apres la cle testee (`keyResponder`,
    /// qui recoit la cle : usage reserve aux cles factices de demonstration).
    public init(
        descriptor: ProviderDescriptor,
        models: [ModelInfo],
        responder: @escaping @Sendable (ChatRequest) -> [Step],
        keyResponder: @escaping @Sendable (String) -> [Step] = { _ in [] },
        listFailsAfterFirst: Bool = false
    ) {
        self.listFailsAfterFirst = listFailsAfterFirst
        self.descriptor = descriptor
        self.script = []
        self.models = models
        self.responder = responder
        self.keyResponder = keyResponder
    }

    public var fallbackModels: [ModelInfo] { models }

    /// Requetes recues (dans l'ordre).
    public var receivedRequests: [ChatRequest] { state.withLock { $0.requests } }
    /// Nombre de flux interrompus avant la fin (annulation).
    public var terminatedEarlyCount: Int { state.withLock { $0.terminatedEarly } }
    public var completedCount: Int { state.withLock { $0.completed } }
    /// Force un echec de `testConnection` / `listModels` (nil pour reussir).
    public func setConnectionFailure(_ error: AIError?) { state.withLock { $0.connectionFailure = error } }

    public func listModels() async throws(AIError) -> [ModelInfo] {
        if let failure = state.withLock({ $0.connectionFailure }) { throw failure }
        let calls = state.withLock { state -> Int in state.listCalls += 1; return state.listCalls }
        if listFailsAfterFirst, calls > 1 { throw AIError.network("URLError -1009") }
        return models
    }

    public func testConnection(apiKey: APIKey) async throws(AIError) {
        if let failure = state.withLock({ $0.connectionFailure }) { throw failure }
        guard let keyResponder else { return }
        do {
            for step in keyResponder(apiKey.reveal()) {
                switch step {
                case .delta: break
                case .wait(let duration): try await Task.sleep(for: duration)
                case .fail(let error): throw error
                }
            }
        } catch {
            throw AIError.normalize(error)
        }
    }

    public func streamChat(_ request: ChatRequest) -> AsyncThrowingStream<ChatStreamEvent, any Error> {
        state.withLock { $0.requests.append(request) }
        let script = responder?(request) ?? self.script
        return ProviderSupport.makeStream { [self] continuation in
            do {
                for step in script {
                    try Task.checkCancellation()
                    switch step {
                    case .delta(let text): continuation.yield(.delta(text))
                    case .wait(let duration): try await Task.sleep(for: duration)
                    case .fail(let error): throw error
                    }
                }
                continuation.yield(.finished(FinishInfo(stopReason: "end_turn")))
                state.withLock { $0.completed += 1 }
            } catch {
                if error is CancellationError { state.withLock { $0.terminatedEarly += 1 } }
                throw error
            }
        }
    }
}
