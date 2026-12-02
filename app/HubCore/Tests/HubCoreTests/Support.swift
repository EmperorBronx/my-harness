import Foundation
import Synchronization
@testable import HubCore

/// Transport scripte : aucune connexion reseau. Enregistre les requetes et signale la terminaison du flux.
final class ScriptedTransport: HTTPTransport {
    enum Reply: Sendable {
        case stream(status: Int, headers: [String: String] = [:], lines: [String], hangAfter: Bool = false, failure: URLError? = nil)
        case body(status: Int, headers: [String: String] = [:], text: String)
        case failure(URLError)
    }

    private let replies: Mutex<[Reply]>
    private let recorded = Mutex<[URLRequest]>([])
    private let terminatedFlag = FlagBox()

    init(_ replies: [Reply]) { self.replies = Mutex(replies) }

    var requests: [URLRequest] { recorded.withLock { $0 } }
    var streamWasTerminated: Bool { terminatedFlag.value.withLock { $0 } }

    private func next(_ request: URLRequest) -> Reply {
        recorded.withLock { $0.append(request) }
        return replies.withLock { $0.count > 1 ? $0.removeFirst() : ($0.first ?? .failure(URLError(.badServerResponse))) }
    }

    func data(for request: URLRequest) async throws -> (Data, HTTPResponseHead) {
        switch next(request) {
        case .body(let status, let headers, let text): return (Data(text.utf8), HTTPResponseHead(status: status, headers: headers))
        case .stream(let status, let headers, let lines, _, _): return (Data(lines.joined(separator: "\n").utf8), HTTPResponseHead(status: status, headers: headers))
        case .failure(let error): throw error
        }
    }

    func lines(for request: URLRequest) async throws -> (HTTPResponseHead, AsyncThrowingStream<String, any Error>) {
        switch next(request) {
        case .failure(let error): throw error
        case .body(let status, let headers, let text):
            return (HTTPResponseHead(status: status, headers: headers), Self.stream(lines: text.components(separatedBy: "\n"), hang: false, failure: nil, onTerminate: {}))
        case .stream(let status, let headers, let lines, let hang, let failure):
            let flag = terminatedFlag
            return (HTTPResponseHead(status: status, headers: headers), Self.stream(lines: lines, hang: hang, failure: failure, onTerminate: { flag.value.withLock { $0 = true } }))
        }
    }

    private static func stream(lines: [String], hang: Bool, failure: URLError?, onTerminate: @escaping @Sendable () -> Void) -> AsyncThrowingStream<String, any Error> {
        let (stream, continuation) = AsyncThrowingStream<String, any Error>.makeStream()
        let task = Task {
            for line in lines { continuation.yield(line) }
            if let failure { continuation.finish(throwing: failure); return }
            if hang { try? await Task.sleep(for: .seconds(60)) }
            continuation.finish()
        }
        continuation.onTermination = { _ in
            task.cancel()
            onTerminate()
        }
        return stream
    }
}

final class FlagBox: Sendable { let value = Mutex(false) }

/// Puits de journal qui conserve tout ce qui est ecrit.
final class CapturingLogSink: HubLogSink {
    private let storage = Mutex<[String]>([])
    var messages: [String] { storage.withLock { $0 } }
    func write(_ level: HubLogLevel, category: String, message: String) { storage.withLock { $0.append("[\(category)] \(message)") } }
}

enum Fixtures {
    static let anthropicKey = "sk-ant-test-SECRET1234567890abcd"
    static let geminiKey = "AIzaSyTestKeyABCDEFGHIJKLMNOP1234"
    static let openAIKey = "sk-proj-test-SECRET1234567890abcdefgh"

    static let openAIOK: [String] = [
        "event: response.created",
        #"data: {"type":"response.created","response":{"id":"resp_1","status":"in_progress","output":[]},"sequence_number":0}"#,
        "event: response.output_item.added",
        #"data: {"type":"response.output_item.added","output_index":0,"item":{"id":"msg_1","type":"message","role":"assistant","content":[]},"sequence_number":1}"#,
        "event: response.output_text.delta",
        #"data: {"type":"response.output_text.delta","item_id":"msg_1","output_index":0,"content_index":0,"delta":"Bonjour","sequence_number":2,"logprobs":[]}"#,
        "event: response.output_text.delta",
        #"data: {"type":"response.output_text.delta","item_id":"msg_1","output_index":0,"content_index":0,"delta":" monde","sequence_number":3,"logprobs":[]}"#,
        "event: response.output_text.done",
        #"data: {"type":"response.output_text.done","item_id":"msg_1","text":"Bonjour monde","sequence_number":4}"#,
        "event: response.completed",
        #"data: {"type":"response.completed","response":{"id":"resp_1","status":"completed","usage":{"input_tokens":5,"output_tokens":7,"total_tokens":12}},"sequence_number":5}"#
    ]

    static func makeOpenAI(_ transport: ScriptedTransport, sink: any HubLogSink = NullLogSink(), storeKey: Bool = true) async -> OpenAIProvider {
        let store = InMemoryCredentialStore()
        if storeKey { await store.save(APIKey(openAIKey)!, for: OpenAIProvider.providerID) }
        return OpenAIProvider(credentials: store, transport: transport, logSink: sink)
    }

    static let anthropicOK: [String] = [
        "event: message_start",
        #"data: {"type":"message_start","message":{"id":"msg_1","role":"assistant","content":[]}}"#,
        "event: content_block_start",
        #"data: {"type":"content_block_start","index":0,"content_block":{"type":"text","text":""}}"#,
        "event: ping",
        #"data: {"type": "ping"}"#,
        "event: content_block_delta",
        #"data: {"type":"content_block_delta","index":0,"delta":{"type":"text_delta","text":"Bonjour"}}"#,
        "event: content_block_delta",
        #"data: {"type":"content_block_delta","index":0,"delta":{"type":"text_delta","text":" monde"}}"#,
        "event: content_block_stop",
        #"data: {"type":"content_block_stop","index":0}"#,
        "event: message_delta",
        #"data: {"type":"message_delta","delta":{"stop_reason":"end_turn","stop_sequence":null},"usage":{"output_tokens":7}}"#,
        "event: message_stop",
        #"data: {"type":"message_stop"}"#
    ]

    static let geminiOK: [String] = [
        #"data: {"candidates":[{"content":{"parts":[{"text":"Bonjour"}],"role":"model"},"index":0}]}"#,
        #"data: {"candidates":[{"content":{"parts":[{"text":" monde"}],"role":"model"},"finishReason":"STOP","index":0}],"usageMetadata":{"candidatesTokenCount":7}}"#
    ]

    static func makeAnthropic(_ transport: ScriptedTransport, sink: any HubLogSink = NullLogSink()) async -> AnthropicProvider {
        let store = InMemoryCredentialStore()
        await store.save(APIKey(anthropicKey)!, for: AnthropicProvider.providerID)
        return AnthropicProvider(credentials: store, transport: transport, logSink: sink)
    }

    static func makeGemini(_ transport: ScriptedTransport, sink: any HubLogSink = NullLogSink()) async -> GeminiProvider {
        let store = InMemoryCredentialStore()
        await store.save(APIKey(geminiKey)!, for: GeminiProvider.providerID)
        return GeminiProvider(credentials: store, transport: transport, logSink: sink)
    }
}

/// Consomme un flux et renvoie (texte concatene, info de fin).
func collect(_ stream: AsyncThrowingStream<ChatStreamEvent, any Error>) async throws -> (text: String, finish: FinishInfo?) {
    var text = ""
    var finish: FinishInfo?
    for try await event in stream {
        switch event {
        case .delta(let piece): text += piece
        case .finished(let info): finish = info
        }
    }
    return (text, finish)
}

/// Retourne l'erreur `AIError` levee par un flux (ou nil s'il se termine sans erreur).
func streamError(_ stream: AsyncThrowingStream<ChatStreamEvent, any Error>) async -> AIError? {
    do { _ = try await collect(stream); return nil } catch { return AIError.normalize(error) }
}

let sampleRequest = ChatRequest(model: "test-model", messages: [ChatMessage(role: .user, text: "Salut")])

/// Decode le corps JSON d'une requete enregistree.
func jsonBody(of request: URLRequest) throws -> [String: Any] {
    guard let body = request.httpBody, let object = try JSONSerialization.jsonObject(with: body) as? [String: Any] else {
        throw URLError(.cannotParseResponse)
    }
    return object
}
