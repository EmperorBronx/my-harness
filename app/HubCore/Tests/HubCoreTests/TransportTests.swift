import Testing
@testable import HubCore

@Suite("SSE")
struct SSETests {
    @Test("Seules les lignes data: sont retenues")
    func payloads() {
        #expect(SSE.payload(of: "data: {\"a\":1}") == "{\"a\":1}")
        #expect(SSE.payload(of: "data:{\"a\":1}") == "{\"a\":1}")
        #expect(SSE.payload(of: "event: ping") == nil)
        #expect(SSE.payload(of: ": commentaire") == nil)
        #expect(SSE.payload(of: "data: [DONE]") == nil)
        #expect(SSE.payload(of: "") == nil)
    }
}
