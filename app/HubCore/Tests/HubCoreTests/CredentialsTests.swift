import Foundation
import Testing
import Security
@testable import HubCore

@Suite("Identifiants")
struct CredentialsTests {
    @Test("CredentialsService : enregistre, ne rend que les 4 derniers caracteres, supprime")
    func serviceRoundTrip() async throws {
        let registry = ProviderRegistry(providers: [MockProvider()])
        let service = CredentialsService(store: InMemoryCredentialStore(), registry: registry)
        #expect(try await service.summary(for: "mock") == nil)
        let summary = try await service.save(rawKey: "  sk-ant-abcdef123456  ", for: "mock")
        #expect(summary.last4 == "3456")
        #expect(try await service.summary(for: "mock")?.last4 == "3456")
        #expect(!"\(summary)".contains("abcdef"))
        try await service.delete(for: "mock")
        #expect(try await service.summary(for: "mock") == nil)
    }

    @Test("CredentialsService : cle vide refusee")
    func emptyKey() async {
        let service = CredentialsService(store: InMemoryCredentialStore(), registry: ProviderRegistry())
        await #expect(throws: CredentialError.invalidKey) { try await service.save(rawKey: "   ", for: "mock") }
    }

    @Test("testConnection par fournisseur : cle candidate, cle stockee, echec, cle absente")
    func connectionTests() async throws {
        let mock = MockProvider()
        let service = CredentialsService(store: InMemoryCredentialStore(), registry: ProviderRegistry(providers: [mock]))
        try await service.testConnection(provider: "mock", candidateKey: "candidate-key-1234")          // candidate, rien de stocke
        await #expect(throws: AIError.missingAPIKey) { try await service.testConnection(provider: "mock") } // pas de cle stockee
        try await service.save(rawKey: "stored-key-5678", for: "mock")
        try await service.testConnection(provider: "mock")
        mock.setConnectionFailure(.invalidAPIKey)
        await #expect(throws: AIError.invalidAPIKey) { try await service.testConnection(provider: "mock") }
        await #expect(throws: AIError.invalidRequest("Fournisseur inconnu : nope")) { try await service.testConnection(provider: "nope") }
    }

    @Test("testConnection via les vrais fournisseurs (transport scripte) : cle invalide -> invalidAPIKey")
    func connectionWithRealProviders() async throws {
        let store = InMemoryCredentialStore()
        let anthropic = AnthropicProvider(credentials: store, transport: ScriptedTransport([.body(status: 401, text: #"{"type":"error","error":{"type":"authentication_error","message":"x"}}"#)]))
        let gemini = GeminiProvider(credentials: store, transport: ScriptedTransport([.body(status: 400, text: #"{"error":{"message":"API key not valid.","status":"INVALID_ARGUMENT"}}"#)]))
        let service = CredentialsService(store: store, registry: ProviderRegistry(providers: [anthropic, gemini]))
        await #expect(throws: AIError.invalidAPIKey) { try await service.testConnection(provider: AnthropicProvider.providerID, candidateKey: "sk-ant-bad-0000") }
        await #expect(throws: AIError.invalidAPIKey) { try await service.testConnection(provider: GeminiProvider.providerID, candidateKey: "AIzaBad0000") }
    }

    /// Test reel du Keychain (trousseau de fichiers : un binaire de test non signe n'a pas les droits « data protection »).
    @Test("Keychain reel (trousseau de fichiers) : ajout, lecture, mise a jour, suppression")
    func keychainRoundTrip() async throws {
        let service = "com.bricecourault.luinaharness.tests.\(UUID().uuidString)"
        let store = KeychainCredentialStore(service: service, dataProtection: false)
        let provider = ProviderID("kc-test")
        defer { Task { try? await store.delete(for: provider) } }

        #expect(try await store.load(for: provider) == nil)
        try await store.save(try #require(APIKey("first-key-AAAA")), for: provider)
        #expect(try await store.load(for: provider)?.reveal() == "first-key-AAAA")
        try await store.save(try #require(APIKey("second-key-BBBB")), for: provider) // mise a jour (doublon)
        #expect(try await store.load(for: provider)?.reveal() == "second-key-BBBB")
        try await store.delete(for: provider)
        #expect(try await store.load(for: provider) == nil)
        try await store.delete(for: provider) // idempotent
    }

    @Test("La cle n'est jamais ecrite dans les fichiers du processus de test (UserDefaults)")
    func notInUserDefaults() async throws {
        let store = InMemoryCredentialStore()
        await store.save(try #require(APIKey(Fixtures.anthropicKey)), for: "mock")
        let defaults = UserDefaults.standard.dictionaryRepresentation().description
        #expect(!defaults.contains("SECRET1234567890"))
    }
}
