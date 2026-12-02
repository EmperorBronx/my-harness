import Foundation
import Security
import Synchronization
import Testing
import HubShared
@testable import HubCore

/// Serveur XPC factice EN PROCESSUS (listener anonyme) : le test choisit la reponse, l'absence de reponse ou la mort du service.
private final class FakeServer: NSObject, NSXPCListenerDelegate, HubHelperXPCProtocol, @unchecked Sendable {
    // @unchecked Sendable justifie : doublure de test ; tout l'etat mutable est dans des Mutex.
    let listener = NSXPCListener.anonymous()
    private let handler: Mutex<@Sendable (WireRequest, Data?) -> WireResponse?>
    private let lock = NSLock()
    private nonisolated(unsafe) var connections: [NSXPCConnection] = []    // protege par `lock` (doublure de test)
    let requests = Mutex<[Data]>([])
    let credentials = Mutex<[Data?]>([])

    init(_ handler: @escaping @Sendable (WireRequest, Data?) -> WireResponse?) {
        self.handler = Mutex(handler)
        super.init()
        listener.delegate = self
        listener.resume()
    }

    func listener(_ listener: NSXPCListener, shouldAcceptNewConnection c: NSXPCConnection) -> Bool {
        c.exportedInterface = NSXPCInterface(with: (any HubHelperXPCProtocol).self)
        c.remoteObjectInterface = NSXPCInterface(with: (any HubHelperEventSink).self)
        c.exportedObject = self
        lock.withLock { connections.append(c) }
        c.resume()
        return true
    }

    func perform(_ request: Data, credential: Data?, reply: @escaping @Sendable (Data) -> Void) {
        requests.withLock { $0.append(request) }
        credentials.withLock { $0.append(credential) }
        guard let decoded = WireCodec.decode(WireRequest.self, from: request) else { return }
        if let response = handler.withLock({ $0 })(decoded, credential), let data = WireCodec.encode(response) { reply(data) }
    }

    func push(_ event: WireEvent) {
        guard let data = WireCodec.encode(event) else { return }
        for c in lock.withLock({ connections }) { (c.remoteObjectProxy as? any HubHelperEventSink)?.deliver(data) }
    }

    /// Mort du service : les connexions sont invalidees cote serveur.
    func kill() { lock.withLock { connections }.forEach { $0.invalidate() }; listener.invalidate() }

    func makeClient(requirement: String? = ownRequirement, timeouts: XPCProjectHelperClient.Timeouts = .init(call: .seconds(5), startClone: .seconds(5))) -> XPCProjectHelperClient {
        let endpoint = listener.endpoint
        return XPCProjectHelperClient(requirement: requirement, timeouts: timeouts) { NSXPCConnection(listenerEndpoint: endpoint) }
    }
}

private let ownRequirement: String? = {
    var code: SecCode?
    var staticCode: SecStaticCode?
    var info: CFDictionary?
    guard SecCodeCopySelf(SecCSFlags(), &code) == errSecSuccess, let code, SecCodeCopyStaticCode(code, SecCSFlags(), &staticCode) == errSecSuccess,
          let staticCode, SecCodeCopySigningInformation(staticCode, SecCSFlags(rawValue: kSecCSSigningInformation), &info) == errSecSuccess,
          let id = (info as? [String: Any])?[kSecCodeInfoIdentifier as String] as? String else { return nil }
    return "identifier \"\(id)\""
}()

private func ok(_ reply: WireReply, version: HelperProtocolVersion = .current) -> WireResponse { WireResponse(protocolVersion: version, reply: reply) }

private let sample: RepositoryReference = {
    guard let r = try? RepositoryReference.parse("https://github.com/acme/widgets") else { preconditionFailure() }
    return r
}()

@Suite("XPCProjectHelperClient : adaptateur XPC cote app (serveur factice en processus)", .timeLimit(.minutes(2)))
struct XPCProjectHelperClientTests {
    @Test("Aller-retour du contrat : poignee de main, outils, enregistrement, configuration, annulation")
    func roundTrip() async throws {
        let project = RegisteredProject(id: ProjectID(), folder: FolderIdentity(device: 1, inode: 2), repository: sample)
        let server = FakeServer { request, _ in
            switch request.call {
            case .handshake: ok(.info(HelperInfo(protocolVersion: .current, helperBuild: 7)))
            case .gitAvailability: ok(.git(.commandLineToolsMissing))
            case .registerProject: ok(.project(project))
            case .configuration: ok(.configuration(.default))
            case .cancelClone(let id): ok(.failure(.unknownClone)).withIgnoredID(id)
            default: ok(.done)
            }
        }
        let client = server.makeClient()
        #expect(try await client.handshake(app: .current).helperBuild == 7)
        #expect(try await client.gitAvailability() == .commandLineToolsMissing)
        let location = try #require(ProjectLocation(path: "/Users/test/Developer/widgets"))
        #expect(try await client.registerProject(ProjectRegistration(location: location)) == project)
        #expect(try await client.configuration() == .default)
        await #expect(throws: HelperError.unknownClone) { try await client.cancelClone(CloneID()) }
        try await client.tightenConfiguration(.default)
    }

    @Test("Le jeton voyage comme argument Data SEPARE : absent de la requete JSON ; copie locale effacee ; refus du helper propage")
    func credentialIsSeparate() async throws {
        let token = "ghp_" + String(repeating: "a1b2c3", count: 6)
        let server = FakeServer { request, _ in
            if case .startClone = request.call { return ok(.done) }
            return ok(.done)
        }
        let client = server.makeClient()
        let credential = try #require(GitHubCredential(bytes: Data(token.utf8)))
        let name = try #require(FolderName("widgets"))
        let parent = try #require(ProjectLocation(path: "/Users/test/Developer"))
        try await client.startClone(CloneRequest(repository: sample, parent: parent, folderName: name, credential: credential))
        let request = try #require(server.requests.withLock { $0.last })
        #expect(!String(decoding: request, as: UTF8.self).contains(token), "le jeton ne doit pas etre dans la requete JSON")
        #expect(!String(decoding: request, as: UTF8.self).contains("credential"))
        #expect(server.credentials.withLock { $0.last } == Data(token.utf8))
        // Sans jeton : aucun argument.
        try await client.startClone(CloneRequest(repository: sample, parent: parent, folderName: name))
        #expect(server.credentials.withLock { $0.last } == .some(nil))
        // Refus du helper : propage tel quel.
        let refusing = FakeServer { _, _ in ok(.failure(.busy)) }
        await #expect(throws: HelperError.busy) { try await refusing.makeClient().startClone(CloneRequest(repository: sample, parent: parent, folderName: name)) }
    }

    @Test("Delai depasse : connectionLost, sans bloquer ; les appels suivants fonctionnent")
    func timeout() async throws {
        let silent = Mutex(true)
        let server = FakeServer { request, _ in silent.withLock { $0 } ? nil : ok(.git(.available)) }
        let client = server.makeClient(timeouts: .init(call: .milliseconds(300), startClone: .milliseconds(300)))
        let started = ContinuousClock.now
        await #expect(throws: HelperError.connectionLost) { _ = try await client.gitAvailability() }
        #expect(ContinuousClock.now - started < .seconds(3))
        silent.withLock { $0 = false }
        #expect(try await client.gitAvailability() == .available)
    }

    @Test("Version de contrat incompatible dans la reponse : incompatibleProtocol, pour la poignee de main et pour tout appel")
    func incompatibleVersion() async throws {
        let future = HelperProtocolVersion(major: 2, minor: 0)
        let server = FakeServer { request, _ in
            if case .handshake = request.call { return ok(.info(HelperInfo(protocolVersion: future, helperBuild: 1)), version: future) }
            return ok(.git(.available), version: future)
        }
        let client = server.makeClient()
        await #expect(throws: HelperError.incompatibleProtocol(helper: 2, app: 1)) { _ = try await client.handshake(app: .current) }
        await #expect(throws: HelperError.incompatibleProtocol(helper: 2, app: 1)) { _ = try await client.gitAvailability() }
    }

    @Test("Echec ferme : sans exigence de signature (equipe inconnue) ou avec une exigence mal formee, aucune connexion n'est ouverte")
    func failsClosedWithoutRequirement() async throws {
        let opened = Mutex(0)
        for requirement in [nil, "", "identifier", "((("] as [String?] {
            let client = XPCProjectHelperClient(requirement: requirement) { opened.withLock { $0 += 1 }; return NSXPCConnection(listenerEndpoint: NSXPCListener.anonymous().endpoint) }
            await #expect(throws: HelperError.unauthorizedClient) { _ = try await client.gitAvailability() }
        }
        #expect(opened.withLock { $0 } == 0)
        // Le constructeur de production, dans un processus ad hoc : pas d'equipe => echec ferme.
        await #expect(throws: HelperError.unauthorizedClient) { _ = try await XPCProjectHelperClient().gitAvailability() }
    }

    @Test("Un service qui ne satisfait pas l'exigence est refuse par l'app (appel en echec, aucun contenu accepte)")
    func rejectsWrongService() async throws {
        let server = FakeServer { _, _ in ok(.git(.available)) }
        let client = server.makeClient(requirement: "identifier \"com.exemple.autre-service\" and anchor apple generic and certificate leaf[subject.OU] = \"ABCDE12345\"")
        await #expect(throws: HelperError.connectionLost) { _ = try await client.gitAvailability() }
    }

    @Test("Observation : evenements pousses (progression, nettoyage, issue) livres dans l'ordre ; le flux se termine a l'issue")
    func observeDeliversEvents() async throws {
        let id = CloneID()
        let server = FakeServer { _, _ in ok(.done) }
        let client = server.makeClient()
        let stream = try await client.observeClone(id)
        server.push(WireEvent(clone: id, event: .progress(.connecting)))
        server.push(WireEvent(clone: id, event: .progress(.downloading(40))))
        server.push(WireEvent(clone: id, event: .cleanup(.confirmed)))
        server.push(WireEvent(clone: id, event: .finished(.failed(.network))))
        var received: [CloneEvent] = []
        for await event in stream { received.append(event) }
        #expect(received == [.progress(.connecting), .progress(.downloading(40)), .cleanup(.confirmed), .finished(.failed(.network))])
        // Evenement d'un autre clonage : ignore.
        let other = try await client.observeClone(CloneID())
        server.push(WireEvent(clone: id, event: .progress(.connecting)))
        _ = other
    }

    @Test("Service perdu pendant un clonage : le flux se termine SANS issue (= interrompu), appel en vol = connectionLost")
    func serviceLostMidClone() async throws {
        let id = CloneID()
        let hang = Mutex(false)
        let server = FakeServer { request, _ in
            if case .gitAvailability = request.call, hang.withLock({ $0 }) { return nil }
            return ok(.done)
        }
        let client = server.makeClient()
        let stream = try await client.observeClone(id)
        server.push(WireEvent(clone: id, event: .progress(.downloading(10))))
        hang.withLock { $0 = true }
        async let inFlight: GitAvailability? = try? await client.gitAvailability()
        // Le serveur est en train de « calculer » quand il meurt : attente deterministe de l'arrivee de la requete.
        for _ in 0..<500 where server.requests.withLock({ $0.count }) < 2 { try await Task.sleep(for: .milliseconds(10)) }
        server.kill()
        var machine = CloneStateMachine()
        machine.apply(.begin)
        machine.apply(.started)
        await machine.consume(stream)
        #expect(machine.state == .interrupted, "etat : \(machine.state)")
        #expect(await inFlight == nil)
        // La connexion est perdue : les appels suivants echouent proprement.
        await #expect(throws: HelperError.self) { _ = try await client.gitAvailability() }
    }

    @Test("Relancer : reconnect() ferme la connexion ; le prochain appel en ouvre une neuve (nouvelle instance du service)")
    func reconnectOpensFreshConnection() async throws {
        let opened = Mutex(0)
        let first = FakeServer { _, _ in ok(.git(.available)) }
        let second = FakeServer { _, _ in ok(.git(.commandLineToolsMissing)) }
        let servers = [first, second]
        let client = XPCProjectHelperClient(requirement: ownRequirement) {
            let index = opened.withLock { n -> Int in defer { n += 1 }; return min(n, 1) }
            return NSXPCConnection(listenerEndpoint: servers[index].listener.endpoint)
        }
        #expect(try await client.gitAvailability() == .available)
        first.kill()
        client.reconnect()
        #expect(try await client.gitAvailability() == .commandLineToolsMissing)
        #expect(opened.withLock { $0 } == 2)
    }
}

private extension WireResponse {
    func withIgnoredID(_ id: CloneID) -> WireResponse { self }
}
