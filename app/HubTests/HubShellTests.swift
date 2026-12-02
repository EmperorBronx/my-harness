import Foundation
import Testing
import HubCore
@testable import Hub

@Suite("Coquille de l'app")
struct HubShellTests {
    @Test("La navigation compte 4 sections")
    func fourSections() {
        #expect(AppSection.allCases.count == 4)
    }

    @Test("La composition HubCore s'assemble (base en memoire)")
    func compositionRoot() async throws {
        let services = try HubCoreServices.live(inMemory: true)
        let descriptors = await services.providers.descriptors()
        #expect(descriptors.map(\.id.rawValue).sorted() == ["anthropic", "gemini", "openai"])
        #expect(try await services.chat.conversations().isEmpty)
    }
}

@Suite("Trousseau sous App Sandbox")
struct SandboxKeychainTests {
    @Test("Enregistrer, lire (4 derniers caracteres), supprimer une cle dans le sandbox de l'app")
    func keychainInSandbox() async throws {
        let services = try HubCoreServices.live(keychainService: "com.bricecourault.luinaharness.tests.\(UUID().uuidString)", inMemory: true)
        let id = ProviderID("anthropic")
        defer { Task { try? await services.credentials.delete(for: id) } }
        let saved = try await services.credentials.save(rawKey: "sk-ant-sandbox-test-9876", for: id)
        #expect(saved.last4 == "9876")
        #expect(try await services.credentials.summary(for: id)?.last4 == "9876")
        try await services.credentials.delete(for: id)
        #expect(try await services.credentials.summary(for: id) == nil)
    }
}

@Suite("Liste des conversations réductible")
@MainActor
struct CollapsibleListTests {
    private func makeDefaults() -> UserDefaults {
        let name = "com.bricecourault.luinaharness.tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    private func makeState(_ defaults: UserDefaults) throws -> AppState {
        AppState(services: try HubCoreServices.live(inMemory: true), defaults: defaults)
    }

    @Test("Par défaut la liste est développée")
    func defaultsToExpanded() throws {
        #expect(try makeState(makeDefaults()).isConversationListCollapsed == false)
    }

    @Test("La bascule alterne réduit/développé et l'état est restauré au relancement")
    func toggleAndPersist() throws {
        let defaults = makeDefaults()
        let state = try makeState(defaults)
        state.toggleConversationList()
        #expect(state.isConversationListCollapsed)
        #expect(try makeState(defaults).isConversationListCollapsed)
        state.toggleConversationList()
        #expect(!state.isConversationListCollapsed)
        #expect(try makeState(defaults).isConversationListCollapsed == false)
    }

    @Test("Rechercher rouvre la liste et demande le focus du champ")
    func revealSearchExpands() throws {
        let state = try makeState(makeDefaults())
        state.isConversationListCollapsed = true
        let tick = state.chat.searchFocusTick
        state.revealSearch()
        #expect(!state.isConversationListCollapsed)
        #expect(state.chat.searchFocusTick == tick + 1)
    }

    @Test("Le texte de recherche est conservé à la réduction")
    func searchTextKept() throws {
        let state = try makeState(makeDefaults())
        state.chat.searchText = "abc"
        state.toggleConversationList()
        #expect(state.chat.searchText == "abc")
    }

    @Test("Largeurs : bande de 56 pt, colonne 260/300/360")
    func widths() {
        #expect(ConversationListLayout.collapsedWidth == 56)
        #expect(ConversationListLayout.badgeSize == 32)
        #expect(ConversationListLayout.minWidth == 260 && ConversationListLayout.idealWidth == 300 && ConversationListLayout.maxWidth == 360)
    }

    @Test("Initiale de la pastille")
    func initials() {
        #expect(ConversationBadgeText.initial(of: "bonjour") == "B")
        #expect(ConversationBadgeText.initial(of: "  «élan»") == "É")
        #expect(ConversationBadgeText.initial(of: "…") == "?")
    }

    @Test("Libellés accessibles des pastilles (SPEC 8.1)")
    func badgeLabels() {
        #expect(ConversationBadgeText.accessibilityLabel(title: "Plan", modelName: "Claude", date: "hier", state: .normal) == "Plan, Claude, hier")
        #expect(ConversationBadgeText.accessibilityLabel(title: "Plan", modelName: "Claude", date: "hier", state: .generating) == "Plan, réponse en cours")
        #expect(ConversationBadgeText.accessibilityLabel(title: "Plan", modelName: "Claude", date: "hier", state: .failed) == "Plan, erreur")
    }

    @Test("Sans génération ni échec, la pastille est normale")
    func badgeStateDefault() throws {
        #expect(try makeState(makeDefaults()).chat.badgeState(for: UUID()) == .normal)
    }
}
