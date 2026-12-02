import Foundation
import Synchronization
import HubShared
import os

/// Traduit les appels XPC en appels du contrat `ProjectHelper` (lot 4a-3). Un objet par connexion.
///
/// `@unchecked Sendable` JUSTIFIE : sous-classe de `NSObject` imposee par le protocole `@objc` ; tous les champs sont des `let`
/// d'un type `Sendable` (l'acteur `HelperService`) ou `NSXPCConnection` (documentee sure entre fils par Apple) ; l'etat mutable
/// (taches d'observation) est dans un `Mutex`.
public final class HelperConnectionHandler: NSObject, HubHelperXPCProtocol, @unchecked Sendable {
    private let service: HelperService
    private let connection: NSXPCConnection
    private let observations = Mutex<[Task<Void, Never>]>([])

    public init(service: HelperService, connection: NSXPCConnection) {
        self.service = service
        self.connection = connection
        super.init()
    }

    /// A la fermeture de la connexion : les observations en cours sont arretees (le clonage, lui, continue : il appartient au helper).
    public func connectionClosed() {
        let tasks = observations.withLock { tasks -> [Task<Void, Never>] in
            defer { tasks.removeAll() }
            return tasks
        }
        tasks.forEach { $0.cancel() }
    }

    public func perform(_ request: Data, credential: Data?, reply: @escaping @Sendable (Data) -> Void) {
        Task {
            let response = await self.handle(request, credential: credential)
            reply(WireCodec.encode(response) ?? Data())
        }
    }

    private func respond(_ reply: WireReply) -> WireResponse { WireResponse(protocolVersion: service.protocolVersion, reply: reply) }

    func handle(_ requestData: Data, credential: Data?) async -> WireResponse {
        guard let request = WireCodec.decode(WireRequest.self, from: requestData) else { return respond(.failure(.invalidRequest)) }
        // Version : une majeure differente est refusee pour TOUT appel (pas seulement la poignee de main).
        guard service.protocolVersion.isCompatible(with: request.protocolVersion) else {
            return respond(.failure(.incompatibleProtocol(helper: service.protocolVersion.major, app: request.protocolVersion.major)))
        }
        // Le jeton n'accompagne que `startClone`.
        if credential != nil, !isStartClone(request.call) { return respond(.failure(.invalidRequest)) }
        do throws(HelperError) {
            switch request.call {
            case .handshake(let version): return respond(.info(try await service.handshake(app: version)))
            case .gitAvailability: return respond(.git(try await service.gitAvailability()))
            case .registerProject(let registration): return respond(.project(try await service.registerProject(registration)))
            case .startClone(let wire):
                var token: GitHubCredential?
                if let credential {
                    guard let parsed = GitHubCredential(bytes: credential) else { return respond(.failure(.invalidRequest)) }
                    token = parsed
                }
                defer { token?.zeroize() }
                let cloneRequest = CloneRequest(id: wire.id, repository: wire.repository, parent: wire.parent, folderName: wire.folderName, credential: token)
                try await service.startClone(cloneRequest)
                return respond(.done)
            case .cancelClone(let id):
                try await service.cancelClone(id)
                return respond(.done)
            case .observeClone(let id):
                let stream = try await service.observeClone(id)
                forward(stream, for: id)
                return respond(.done)
            case .configuration: return respond(.configuration(try await service.configuration()))
            case .tightenConfiguration(let proposed):
                try await service.tightenConfiguration(proposed)
                return respond(.done)
            case .requestWeakeningConfirmation(let proposed): return respond(.token(try await service.requestWeakeningConfirmation(for: proposed)))
            case .weakenConfiguration(let proposed, let token):
                try await service.weakenConfiguration(proposed, confirmation: token)
                return respond(.done)
            case .startAgent(let launch): return respond(.receipt(try await service.startAgent(launch)))
            }
        } catch {
            return respond(.failure(error))
        }
    }

    private func isStartClone(_ call: WireCall) -> Bool {
        if case .startClone = call { return true }
        return false
    }

    /// Pousse les evenements du clonage vers l'app (objet `HubHelperEventSink` exporte par le client).
    private func forward(_ stream: AsyncStream<CloneEvent>, for id: CloneID) {
        let connection = self.connection
        let task = Task {
            for await event in stream {
                guard !Task.isCancelled, let data = WireCodec.encode(WireEvent(clone: id, event: event)) else { return }
                let proxy = connection.remoteObjectProxyWithErrorHandler { _ in } as? any HubHelperEventSink
                proxy?.deliver(data)
            }
        }
        observations.withLock { $0.append(task) }
    }
}

/// Delegue du listener : accepte une connexion SEULEMENT si l'appelant satisfait l'exigence de signature (F-09, spike S6).
/// - `NSXPCConnection.setCodeSigningRequirement`, APPELE ICI avant `resume()` ; `NSXPCListener.setConnectionCodeSigningRequirement`
///   est proscrit (il plante, SIGSEGV, sur un listener de service) ;
/// - pas d'exigence (equipe inconnue : build ad hoc) ou exigence mal formee (abort au runtime) : connexion REFUSEE (echec ferme).
public final class HelperListenerDelegate: NSObject, NSXPCListenerDelegate, Sendable {
    private let service: HelperService
    private let requirement: String?
    private let log = Logger(subsystem: "com.bricecourault.luinaharness.helper", category: "xpc")

    public init(service: HelperService, requirement: String?) {
        self.service = service
        self.requirement = requirement
        super.init()
    }

    public func listener(_ listener: NSXPCListener, shouldAcceptNewConnection newConnection: NSXPCConnection) -> Bool {
        guard let requirement, SigningRequirement.isWellFormed(requirement) else {
            log.error("connexion refusee : exigence de signature absente ou mal formee")
            return false
        }
        newConnection.exportedInterface = NSXPCInterface(with: (any HubHelperXPCProtocol).self)
        newConnection.remoteObjectInterface = NSXPCInterface(with: (any HubHelperEventSink).self)
        let handler = HelperConnectionHandler(service: service, connection: newConnection)
        newConnection.exportedObject = handler
        newConnection.setCodeSigningRequirement(requirement)
        newConnection.invalidationHandler = { [handler] in handler.connectionClosed() }
        newConnection.resume()
        return true
    }
}
