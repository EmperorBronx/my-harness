import Foundation
import Testing
import HubShared
@testable import HubCore

@Suite("HubCoreServices : branchement de GitHubAccount et CloneService", .timeLimit(.minutes(1)))
struct ServicesWiringTests {
    @Test("Production (live) : jamais de mock ; le helper par defaut est l'adaptateur XPC ; sans service signe (build ad hoc) il echoue FERME et le clonage le dit sans rien reserver")
    func liveHasNoMock() async throws {
        let services = try HubCoreServices.live(
            keychainService: "com.bricecourault.luinaharness.tests.\(UUID().uuidString)",
            githubKeychainService: "com.bricecourault.luinaharness.tests.github.\(UUID().uuidString)",
            inMemory: true)
        #expect(await services.githubAccount.status == .notConfigured)
        let location = try #require(ProjectLocation(path: "/Users/test/Developer"))
        let repository = try RepositoryReference.parse("https://github.com/acme/widgets")
        await #expect(throws: CloneStartError.helperUnreachable) {
            _ = try await services.cloneService.start(CloneStartRequest(repository: repository, parent: location))
        }
        #expect(try await services.projects.projects().isEmpty)
    }

    @Test("UnavailableProjectHelper : chaque methode du contrat echoue en `unavailable`")
    func unavailableHelper() async throws {
        let helper = UnavailableProjectHelper()
        let location = try #require(ProjectLocation(path: "/Users/test/Developer"))
        let repository = try RepositoryReference.parse("https://github.com/acme/widgets")
        let name = try #require(FolderName("widgets"))
        let unavailable = HelperError.unavailable
        await #expect(throws: unavailable) { _ = try await helper.handshake(app: .current) }
        await #expect(throws: unavailable) { _ = try await helper.gitAvailability() }
        await #expect(throws: unavailable) { _ = try await helper.registerProject(ProjectRegistration(location: location)) }
        await #expect(throws: unavailable) { try await helper.startClone(CloneRequest(repository: repository, parent: location, folderName: name)) }
        await #expect(throws: unavailable) { try await helper.cancelClone(CloneID()) }
        await #expect(throws: unavailable) { _ = try await helper.observeClone(CloneID()) }
        await #expect(throws: unavailable) { _ = try await helper.configuration() }
        await #expect(throws: unavailable) { try await helper.tightenConfiguration(.default) }
    }

    #if DEBUG
    @Test("Demonstration (DEBUG) : le helper factice est injecte, le clonage demarre, puis s'annule")
    func demoUsesMock() async throws {
        let services = try HubCoreServices.demo(slowReplies: false, draftsSuite: "com.bricecourault.luinaharness.tests.drafts.\(UUID().uuidString)")
        let location = try #require(ProjectLocation(path: "/Users/test/Developer"))
        let repository = try RepositoryReference.parse("https://github.com/acme/widgets")
        let stream = try await services.cloneService.start(CloneStartRequest(repository: repository, parent: location))
        if case .running = await services.cloneService.state {} else { Issue.record("le clonage doit etre en cours") }
        await #expect(throws: CloneStartError.busy) {
            _ = try await services.cloneService.start(CloneStartRequest(repository: repository, parent: location))
        }
        await services.cloneService.cancel()
        withExtendedLifetime(stream) {}
    }

    private func demoServices() async throws -> HubCoreServices {
        let services = try HubCoreServices.demo(slowReplies: false, draftsSuite: "com.bricecourault.luinaharness.tests.drafts.\(UUID().uuidString)")
        await services.seedDemoKeys()
        return services
    }

    private func addProject(_ services: HubCoreServices, _ name: String) async throws -> ProjectSnapshot {
        try await services.projects.add(
            repository: RepositoryReference(owner: "acme", name: name), folderPath: "/Users/test/Developer/\(name)",
            folderLabel: "~/Developer/\(name)", folderIdentity: FolderIdentity(device: 1, inode: UInt64(name.count)), createdByHub: true)
    }

    @Test("⇧⌘N : la conversation vide deja rattachee a un AUTRE projet n'est jamais deplacee ; une conversation neuve est creee")
    func newConversationDoesNotMoveAttachedEmptyConversation() async throws {
        let services = try await demoServices()
        let alpha = try await addProject(services, "alpha")
        let beta = try await addProject(services, "beta")
        let first = try await services.startNewConversation(inProject: alpha.id)
        #expect(try await services.projects.projectID(ofConversation: first.id) == alpha.id)

        let second = try await services.startNewConversation(inProject: beta.id)
        #expect(second.id != first.id, "la conversation d'alpha n'est pas reutilisee pour beta")
        #expect(try await services.projects.projectID(ofConversation: first.id) == alpha.id, "aucun deplacement")
        #expect(try await services.projects.projectID(ofConversation: second.id) == beta.id)
    }

    @Test("⇧⌘N dans le meme projet : la conversation vide deja rattachee est reutilisee, sans deplacement ni doublon")
    func newConversationReusesEmptyConversationOfSameProject() async throws {
        let services = try await demoServices()
        let alpha = try await addProject(services, "alpha")
        let first = try await services.startNewConversation(inProject: alpha.id)
        let again = try await services.startNewConversation(inProject: alpha.id)
        #expect(again.id == first.id)
        #expect(try await services.projects.conversationIDs(in: alpha.id) == [first.id])
    }

    @Test("⇧⌘N : une conversation vide NON rattachee est reutilisee et rattachee au projet courant")
    func newConversationAttachesUnattachedEmptyConversation() async throws {
        let services = try await demoServices()
        let alpha = try await addProject(services, "alpha")
        let free = try await services.startNewConversation()
        let created = try await services.startNewConversation(inProject: alpha.id)
        #expect(created.id == free.id)
        #expect(try await services.projects.projectID(ofConversation: free.id) == alpha.id)
    }
    #endif
}
