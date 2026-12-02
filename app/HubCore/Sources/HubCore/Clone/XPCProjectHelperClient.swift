import Foundation
import Synchronization
import HubShared

/// Helper dont la connexion peut etre refaite a la demande (« Reessayer la connexion »). Le contrat `ProjectHelper` n'a pas de methode
/// de relance (11 methodes figees) : `reconnect()` ferme la connexion courante ; le prochain appel en ouvre une neuve, et launchd relance
/// l'instance du service si elle est morte (une instance vivante mais bloquee ne peut pas etre tuee depuis l'app : voir CONTRAT.md).
public protocol ReconnectableHelper: ProjectHelper {
    func reconnect()
}

/// Adaptateur XPC cote app du contrat `ProjectHelper` (lot 4a-3). Classe finale `Sendable` ; l'etat partage est dans un `Mutex`.
///
/// - Connexion paresseuse a `HubXPC.serviceIdentifier` (service embarque `Contents/XPCServices`), exigence de signature du SERVICE posee
///   par `NSXPCConnection.setCodeSigningRequirement` AVANT `resume()` (F-09). Pas d'exigence possible (equipe inconnue : build ad hoc) =
///   `unauthorizedClient`, jamais de connexion sans verification.
/// - Interruption (service mort) : appels en vol = `connectionLost`, flux d'observation termines SANS issue (l'app y lit `interrupted`) ;
///   la connexion reste utilisable, launchd relance le service au prochain message. Invalidation : etat remis a zero, connexion refaite.
/// - Version : chaque reponse porte la version du protocole ; majeure differente = `incompatibleProtocol`.
/// - Delais : chaque appel a un delai ; depasse = `connectionLost` (le contrat n'a pas de cause `timeout`).
/// - Le jeton GitHub voyage comme `Data` separe (jamais dans la requete JSON) et sa copie locale est effacee apres l'envoi.
public final class XPCProjectHelperClient: ReconnectableHelper {
    public struct Timeouts: Sendable {
        public var call: Duration
        public var startClone: Duration
        public init(call: Duration = .seconds(10), startClone: Duration = .seconds(30)) {
            self.call = call
            self.startClone = startClone
        }
    }

    /// `@unchecked Sendable` JUSTIFIE : `NSXPCConnection` est documentee comme utilisable depuis n'importe quel fil (Apple, « NSXPCConnection »)
    /// mais n'est pas annotee `Sendable` ; ce conteneur immuable est le seul moyen de la passer a travers le `Mutex`.
    private struct ConnectionBox: @unchecked Sendable {
        let value: NSXPCConnection
    }

    private struct State {
        var connection: ConnectionBox?
        var generation = 0
        var streams: [CloneID: AsyncStream<CloneEvent>.Continuation] = [:]
    }

    private let makeConnection: @Sendable () -> NSXPCConnection
    private let requirement: String?
    private let appVersion: HelperProtocolVersion
    private let timeouts: Timeouts
    private let state = Mutex(State())

    /// Production : service embarque, exigence derivee de la configuration de build (`HubTeamIdentifier`) et de la signature de l'app.
    public convenience init(timeouts: Timeouts = Timeouts()) {
        let requirement = SigningRequirement.configuredTeam().flatMap { SigningRequirement.requirement(identifier: HubXPC.serviceIdentifier, team: $0) }
        self.init(requirement: requirement, timeouts: timeouts) { NSXPCConnection(serviceName: HubXPC.serviceIdentifier) }
    }

    /// Variante injectable (tests : serveur XPC en processus via un listener anonyme).
    public init(requirement: String?, appVersion: HelperProtocolVersion = .current, timeouts: Timeouts = Timeouts(),
                makeConnection: @escaping @Sendable () -> NSXPCConnection) {
        self.requirement = requirement
        self.appVersion = appVersion
        self.timeouts = timeouts
        self.makeConnection = makeConnection
    }

    // MARK: Connexion

    private func connection() throws(HelperError) -> (NSXPCConnection, Int) {
        guard let requirement, SigningRequirement.isWellFormed(requirement) else { throw .unauthorizedClient }
        let existing = state.withLock { s in s.connection.map { ($0, s.generation) } }
        if let existing { return (existing.0.value, existing.1) }
        let created = makeConnection()
        created.remoteObjectInterface = NSXPCInterface(with: (any HubHelperXPCProtocol).self)
        created.exportedInterface = NSXPCInterface(with: (any HubHelperEventSink).self)
        created.exportedObject = EventReceiver(owner: self)
        created.setCodeSigningRequirement(requirement)    // AVANT resume()
        let (winnerBox, generation) = state.withLock { s -> (ConnectionBox, Int) in
            if let current = s.connection { return (current, s.generation) }
            s.generation += 1
            let box = ConnectionBox(value: created)
            s.connection = box
            return (box, s.generation)
        }
        let winner = winnerBox.value
        guard winner === created else {
            created.invalidate()       // un autre appel concurrent a ouvert la connexion le premier
            return (winner, generation)
        }
        let token = generation
        created.interruptionHandler = { [weak self] in self?.serviceInterrupted(generation: token) }
        created.invalidationHandler = { [weak self] in self?.connectionInvalidated(generation: token) }
        created.resume()
        return (created, generation)
    }

    /// Service mort ou perdu : les observations se terminent sans issue ; la connexion elle-meme reste valide.
    private func serviceInterrupted(generation: Int) {
        let streams = state.withLock { s -> [AsyncStream<CloneEvent>.Continuation] in
            guard s.generation == generation else { return [] }
            defer { s.streams.removeAll() }
            return Array(s.streams.values)
        }
        streams.forEach { $0.finish() }
    }

    private func connectionInvalidated(generation: Int) {
        let streams = state.withLock { s -> [AsyncStream<CloneEvent>.Continuation] in
            guard s.generation == generation else { return [] }
            s.connection = nil
            defer { s.streams.removeAll() }
            return Array(s.streams.values)
        }
        streams.forEach { $0.finish() }
    }

    /// Ferme la connexion courante ; la suivante est ouverte au prochain appel.
    public func reconnect() {
        let old = state.withLock { s -> ConnectionBox? in
            let c = s.connection
            s.connection = nil
            s.generation += 1
            return c
        }
        old?.value.invalidate()
        let streams = state.withLock { s -> [AsyncStream<CloneEvent>.Continuation] in
            defer { s.streams.removeAll() }
            return Array(s.streams.values)
        }
        streams.forEach { $0.finish() }
    }

    // MARK: Appel

    private func send(_ call: WireCall, credential: Data? = nil, timeout: Duration? = nil) async throws(HelperError) -> WireReply {
        guard let payload = WireCodec.encode(WireRequest(protocolVersion: appVersion, call: call)) else { throw .invalidRequest }
        let (connection, _) = try self.connection()
        let limit = timeout ?? timeouts.call
        let outcome: Result<Data, HelperError> = await withCheckedContinuation { continuation in
            let gate = Mutex(false)
            let timer = Mutex<Task<Void, Never>?>(nil)
            @Sendable func finish(_ result: Result<Data, HelperError>) {
                let first = gate.withLock { done -> Bool in
                    if done { return false }
                    done = true
                    return true
                }
                guard first else { return }
                timer.withLock { $0?.cancel() }
                continuation.resume(returning: result)
            }
            let proxy = connection.remoteObjectProxyWithErrorHandler { _ in finish(.failure(.connectionLost)) } as? any HubHelperXPCProtocol
            guard let proxy else { finish(.failure(.unavailable)); return }
            proxy.perform(payload, credential: credential) { finish(.success($0)) }
            let deadline = Task {
                try? await Task.sleep(for: limit)
                if !Task.isCancelled { finish(.failure(.connectionLost)) }
            }
            timer.withLock { $0 = deadline }
        }
        let data: Data
        switch outcome {
        case .success(let reply): data = reply
        case .failure(let error): throw error
        }
        guard let response = WireCodec.decode(WireResponse.self, from: data) else { throw .connectionLost }
        guard appVersion.isCompatible(with: response.protocolVersion) else {
            throw .incompatibleProtocol(helper: response.protocolVersion.major, app: appVersion.major)
        }
        if case .failure(let error) = response.reply { throw error }
        return response.reply
    }

    private func expectDone(_ reply: WireReply) throws(HelperError) {
        guard case .done = reply else { throw .connectionLost }
    }

    // MARK: ProjectHelper

    public func handshake(app: HelperProtocolVersion) async throws(HelperError) -> HelperInfo {
        guard case .info(let info) = try await send(.handshake(app)) else { throw .connectionLost }
        guard app.isCompatible(with: info.protocolVersion) else { throw .incompatibleProtocol(helper: info.protocolVersion.major, app: app.major) }
        return info
    }

    public func gitAvailability() async throws(HelperError) -> GitAvailability {
        guard case .git(let state) = try await send(.gitAvailability) else { throw .connectionLost }
        return state
    }

    public func registerProject(_ registration: ProjectRegistration) async throws(HelperError) -> RegisteredProject {
        guard case .project(let project) = try await send(.registerProject(registration)) else { throw .connectionLost }
        return project
    }

    public func startClone(_ request: CloneRequest) async throws(HelperError) {
        // Copie locale des octets du jeton, envoyee comme argument `Data` SEPARE puis effacee des le retour (l'appelant efface le sien).
        var credential: Data? = request.credential?.withBytes { Data($0) }
        defer {
            if credential != nil {
                credential?.withUnsafeMutableBytes { raw in if let base = raw.baseAddress, raw.count > 0 { _ = memset_s(base, raw.count, 0, raw.count) } }
                credential = nil
            }
        }
        try expectDone(try await send(.startClone(WireCloneRequest(request)), credential: credential, timeout: timeouts.startClone))
    }

    public func cancelClone(_ id: CloneID) async throws(HelperError) {
        try expectDone(try await send(.cancelClone(id)))
    }

    public func observeClone(_ id: CloneID) async throws(HelperError) -> AsyncStream<CloneEvent> {
        let (stream, continuation) = AsyncStream<CloneEvent>.makeStream(bufferingPolicy: .unbounded)
        // Enregistre AVANT l'appel : le helper peut pousser des evenements avant que la reponse n'arrive.
        state.withLock { $0.streams[id] = continuation }
        continuation.onTermination = { [weak self] _ in self?.state.withLock { $0.streams[id] = nil } }
        do throws(HelperError) {
            try expectDone(try await send(.observeClone(id)))
        } catch {
            state.withLock { $0.streams[id] = nil }
            continuation.finish()
            throw error
        }
        return stream
    }

    public func configuration() async throws(HelperError) -> HelperConfiguration {
        guard case .configuration(let configuration) = try await send(.configuration) else { throw .connectionLost }
        return configuration
    }

    public func tightenConfiguration(_ proposed: HelperConfiguration) async throws(HelperError) {
        try expectDone(try await send(.tightenConfiguration(proposed)))
    }

    public func requestWeakeningConfirmation(for proposed: HelperConfiguration) async throws(HelperError) -> ConfirmationToken {
        // Le helper affiche SA confirmation hors de l'app : delai long.
        guard case .token(let token) = try await send(.requestWeakeningConfirmation(proposed), timeout: .seconds(90)) else { throw .connectionLost }
        return token
    }

    public func weakenConfiguration(_ proposed: HelperConfiguration, confirmation: ConfirmationToken) async throws(HelperError) {
        try expectDone(try await send(.weakenConfiguration(proposed, confirmation)))
    }

    public func startAgent(_ request: AgentLaunchRequest) async throws(HelperError) -> AgentLaunchReceipt {
        guard case .receipt(let receipt) = try await send(.startAgent(request)) else { throw .connectionLost }
        return receipt
    }

    // MARK: Evenements pousses par le helper

    fileprivate func deliver(_ data: Data) {
        guard let event = WireCodec.decode(WireEvent.self, from: data) else { return }
        let continuation = state.withLock { $0.streams[event.clone] }
        continuation?.yield(event.event)
        if case .finished = event.event {
            continuation?.finish()
            state.withLock { $0.streams[event.clone] = nil }
        }
    }
}

/// Objet exporte par l'app sur la connexion : recoit les evenements de clonage. `@unchecked Sendable` JUSTIFIE : sous-classe de
/// `NSObject` imposee par `@objc`, un seul champ `weak let` vers l'adaptateur (qui est `Sendable`).
private final class EventReceiver: NSObject, HubHelperEventSink, @unchecked Sendable {
    private weak var owner: XPCProjectHelperClient?
    init(owner: XPCProjectHelperClient) { self.owner = owner }
    func deliver(_ event: Data) { owner?.deliver(event) }
}
