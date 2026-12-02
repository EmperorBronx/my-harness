import Foundation
import Testing
import HubCore
import HubShared
@testable import Hub

// Lot 4a-3 : test d'integration app <-> helper REEL (service XPC embarque, signe, non sandboxe), en local.
//
// Prerequis (voir `scripts/xpc-integration-test.sh`, qui prepare tout) :
//  - build signe avec une identite d'equipe (`Config/Local.xcconfig`) : sans equipe, l'exigence de signature n'existe pas et ces tests
//    sont IGNORES (affiches « skipped », jamais « reussis ») ;
//  - dossier de fixtures cree PAR LE SCRIPT (hors du conteneur de l'app, que le service non sandboxe peut lire) et passe par
//    `TEST_RUNNER_HUB_XPC_FIXTURE` : l'app sandboxee n'ecrit ni ne lit ces dossiers, elle n'en envoie que le chemin au helper.
//
// Limite assumee : le helper livre n'accepte QUE `https://github.com` (aucune variante `file://` dans le binaire livre) ; le clonage
// local bout en bout est teste dans HubHelperKit (vrai git, depots locaux). Ici : poignee de main, outils, enregistrement idempotent,
// refus de dossiers sensibles, destination existante, configuration, version.

private let fixture = ProcessInfo.processInfo.environment["HUB_XPC_FIXTURE"]
private let signedWithTeam = SigningRequirement.configuredTeam() != nil

@Suite("Helper XPC reel (signe, non sandboxe)", .enabled(if: signedWithTeam && fixture != nil, "build signe avec equipe + HUB_XPC_FIXTURE requis"), .serialized)
struct HelperXPCIntegrationTests {
    private func client() -> XPCProjectHelperClient { XPCProjectHelperClient() }
    private func path(_ relative: String) -> String { (fixture ?? "") + "/" + relative }

    @Test("Poignee de main : le vrai service repond, meme version de contrat ; les Outils en ligne de commande sont detectes")
    func handshakeAndTools() async throws {
        let helper = client()
        let info = try await helper.handshake(app: .current)
        #expect(info.protocolVersion == .current)
        #expect(try await helper.gitAvailability() == .available)
    }

    @Test("Version de contrat incompatible : refusee par le vrai service (majeure differente)")
    func incompatibleVersion() async throws {
        let helper = XPCProjectHelperClient(requirement: SigningRequirement.configuredTeam().flatMap { SigningRequirement.requirement(identifier: HubXPC.serviceIdentifier, team: $0) },
                                            appVersion: HelperProtocolVersion(major: 9, minor: 0)) { NSXPCConnection(serviceName: HubXPC.serviceIdentifier) }
        await #expect(throws: HelperError.incompatibleProtocol(helper: 1, app: 9)) { _ = try await helper.handshake(app: HelperProtocolVersion(major: 9, minor: 0)) }
    }

    @Test("registerProject sur le vrai helper : idempotent (meme ProjectID, depot lu depuis .git/config), refus des dossiers sensibles")
    func registerIsIdempotent() async throws {
        let helper = client()
        let repo = try #require(ProjectLocation(path: path("depot")))
        let first = try await helper.registerProject(ProjectRegistration(location: repo))
        let second = try await helper.registerProject(ProjectRegistration(location: repo))
        let third = try await helper.registerProject(ProjectRegistration(location: repo))
        #expect(first == second && second == third, "meme projet, meme identifiant, meme identite")
        #expect(first.repository == (try RepositoryReference(owner: "octo", name: "hello")))
        // Dossier sans depot : inspection seulement, repository nil.
        let plain = try await helper.registerProject(ProjectRegistration(location: try #require(ProjectLocation(path: path("simple")))))
        #expect(plain.repository == nil)
        // Refus : sensible, systeme, inexistant, lien symbolique.
        for refused in ["/usr/bin", "/System/Library", CloneService.userHomeDirectory() + "/Library", path("absent"), path("lien")] {
            let location = try #require(ProjectLocation(path: refused))
            await #expect(throws: HelperError.folderUnavailable) { _ = try await helper.registerProject(ProjectRegistration(location: location)) }
        }
    }

    @Test("Clonage : destination existante refusee par le vrai helper AVANT tout acces reseau ; le dossier existant est intact")
    func destinationExists() async throws {
        let helper = client()
        let parent = try #require(ProjectLocation(path: path("parent")))
        let id = CloneID()
        try await helper.startClone(CloneRequest(id: id, repository: try RepositoryReference(owner: "octo", name: "hello"), parent: parent,
                                                 folderName: try #require(FolderName("existant"))))
        let stream = try await helper.observeClone(id)
        var events: [CloneEvent] = []
        for await event in stream { events.append(event) }
        #expect(events.last == .finished(.failed(.destinationExists)))
        #expect(events.contains(.cleanup(.confirmed)))
        // Un identifiant inconnu est refuse, une annulation tardive n'a aucun effet.
        await #expect(throws: HelperError.unknownClone) { try await helper.cancelClone(CloneID()) }
        try await helper.cancelClone(id)
    }

    @Test("Parent refuse (sensible, inexistant) : folderUnavailable ; le service reste utilisable")
    func refusedParent() async throws {
        let helper = client()
        for refused in ["/usr/bin", path("absent")] {
            let parent = try #require(ProjectLocation(path: refused))
            await #expect(throws: HelperError.folderUnavailable) {
                try await helper.startClone(CloneRequest(repository: try RepositoryReference(owner: "octo", name: "hello"), parent: parent, folderName: try #require(FolderName("x"))))
            }
        }
        #expect(try await helper.gitAvailability() == .available)
    }

    @Test("Configuration : lue telle quelle ; re-appliquer l'identique est accepte ; affaiblir sans jeton est refuse (aucun etat persistant modifie)")
    func configuration() async throws {
        let helper = client()
        let current = try await helper.configuration()
        #expect(current.isWithinBounds)
        try await helper.tightenConfiguration(current)            // aucun changement : l'etat du helper de l'utilisateur n'est pas modifie
        #expect(try await helper.configuration() == current)
        var weaker = current
        weaker.webAccess = .enabled
        weaker.maxConcurrentRuns = HelperConfiguration.concurrencyRange.upperBound
        weaker.maxRunDurationSeconds = HelperConfiguration.durationRange.upperBound
        weaker.nativeSandbox = false
        await #expect(throws: HelperError.confirmationRequired) { try await helper.tightenConfiguration(weaker) }
        #expect(try await helper.configuration() == current)
    }

    @Test("Un agent ne peut pas etre lance (4b non livre) mais les validations du contrat sont reelles : projet inconnu refuse")
    func agentValidations() async throws {
        let helper = client()
        let hash = try #require(ConsentTextHash(hex: String(repeating: "0", count: 64)))
        let key = try #require(RepositoryKey(owner: "octo", name: "hello"))
        let proof = ConsentProof(textVersion: 1, textHash: hash, folder: FolderIdentity(device: 1, inode: 1), repoKey: key)
        let request = AgentLaunchRequest(projectID: ProjectID(), prompt: try #require(AgentPrompt("bonjour")), consent: proof)
        await #expect(throws: HelperError.unknownProject) { _ = try await helper.startAgent(request) }
    }

    @Test("Service perdu : apres reconnect(), une connexion neuve reprend (le service est relance a la demande)")
    func reconnect() async throws {
        let helper = client()
        _ = try await helper.handshake(app: .current)
        helper.reconnect()
        _ = try await helper.handshake(app: .current)
    }
}
