import Foundation
import Security
import Synchronization
import Testing
@testable import HubHelperKit
import HubShared

/// Identifiant de signature de CE processus de test (adhoc) : sert de temoin positif pour l'exigence.
private func ownIdentifier() -> String? {
    var code: SecCode?
    guard SecCodeCopySelf(SecCSFlags(), &code) == errSecSuccess, let code else { return nil }
    var staticCode: SecStaticCode?
    guard SecCodeCopyStaticCode(code, SecCSFlags(), &staticCode) == errSecSuccess, let staticCode else { return nil }
    var info: CFDictionary?
    guard SecCodeCopySigningInformation(staticCode, SecCSFlags(rawValue: kSecCSSigningInformation), &info) == errSecSuccess,
          let dict = info as? [String: Any] else { return nil }
    return dict[kSecCodeInfoIdentifier as String] as? String
}

private final class Gate: Sendable {
    private let state = Mutex<Bool>(false)
    func openOnce() -> Bool { state.withLock { if $0 { return false }; $0 = true; return true } }
}

/// Client XPC EN PROCESSUS (listener anonyme) : un appel, soit une reponse decodee, soit une erreur de connexion.
private enum XPCOutcome: Sendable, Equatable {
    case response(WireResponse)
    case connectionError
    case timeout
}

private func call(_ request: WireRequest, requirement: String?, service: HelperService, credential: Data? = nil, rawRequest: Data? = nil) async -> XPCOutcome {
    let listener = NSXPCListener.anonymous()
    let delegate = HelperListenerDelegate(service: service, requirement: requirement)
    listener.delegate = delegate
    listener.resume()
    let connection = NSXPCConnection(listenerEndpoint: listener.endpoint)
    connection.remoteObjectInterface = NSXPCInterface(with: (any HubHelperXPCProtocol).self)
    connection.resume()
    defer { connection.invalidate(); listener.invalidate(); withExtendedLifetime(delegate) {} }
    let data = rawRequest ?? WireCodec.encode(request) ?? Data()
    return await withCheckedContinuation { (continuation: CheckedContinuation<XPCOutcome, Never>) in
        let gate = Gate()
        let proxy = connection.remoteObjectProxyWithErrorHandler { _ in
            if gate.openOnce() { continuation.resume(returning: .connectionError) }
        } as? any HubHelperXPCProtocol
        proxy?.perform(data, credential: credential) { reply in
            guard gate.openOnce() else { return }
            if let response = WireCodec.decode(WireResponse.self, from: reply) { continuation.resume(returning: .response(response)) }
            else { continuation.resume(returning: .connectionError) }
        }
        DispatchQueue.global().asyncAfter(deadline: .now() + 8) { if gate.openOnce() { continuation.resume(returning: .timeout) } }
    }
}

@Suite("XPC : exigence de signature de l'appelant, version de protocole, hygiene des messages")
struct XPCTests {
    private func service() throws -> (HelperService, TestRoot) {
        let root = try TestRoot()
        return (try makeService(root: root, git: localPolicy(source: "/x")), root)
    }

    private let handshake = WireRequest(call: .handshake(.current))

    @Test("TEMOIN : une exigence que l'appelant satisfait est acceptee (le montage de test fonctionne)")
    func acceptsSatisfiedRequirement() async throws {
        let (service, root) = try service(); defer { root.remove() }
        guard let id = ownIdentifier() else { Issue.record("identifiant du processus de test illisible"); return }
        let outcome = await call(handshake, requirement: "identifier \"\(id)\"", service: service)
        guard case .response(let response) = outcome, case .info = response.reply else { Issue.record("resultat : \(outcome)"); return }
    }

    @Test("Un appelant NON signe par la bonne equipe est refuse, meme avec le bon identifiant (S6 : l'identifiant seul ne suffit pas)")
    func rejectsCallerFromWrongTeam() async throws {
        let (service, root) = try service(); defer { root.remove() }
        guard let id = ownIdentifier(), let requirement = SigningRequirement.requirement(identifier: id, team: "ABCDE12345") else { Issue.record("exigence"); return }
        #expect(requirement == "identifier \"\(id)\" and anchor apple generic and certificate leaf[subject.OU] = \"ABCDE12345\"")
        #expect(SigningRequirement.isWellFormed(requirement))
        let outcome = await call(handshake, requirement: requirement, service: service)
        #expect(outcome == .connectionError, "l'appelant ad hoc aurait du etre refuse : \(outcome)")
        // Idem avec l'exigence reelle de l'application (identifiant de l'app) : refuse.
        if let real = SigningRequirement.requirement(identifier: HubXPC.appIdentifier, team: "ABCDE12345") {
            #expect(await call(handshake, requirement: real, service: service) == .connectionError)
        }
    }

    @Test("Echec ferme : exigence absente (equipe inconnue) ou mal formee (qui ferait un abort) = connexion refusee")
    func failsClosed() async throws {
        let (service, root) = try service(); defer { root.remove() }
        #expect(await call(handshake, requirement: nil, service: service) == .connectionError)
        for bad in ["", "identifier", "identifier \"x\" and and", "anchor apple generic and certificate leaf[subject.OU] = ", "((("] {
            #expect(!SigningRequirement.isWellFormed(bad), "« \(bad) » est mal forme")
            #expect(await call(handshake, requirement: bad, service: service) == .connectionError)
        }
    }

    @Test("Construction de l'exigence : equipe et identifiant valides seulement ; aucune injection ; jamais ad hoc ni cdhash")
    func requirementBuilder() {
        #expect(SigningRequirement.requirement(identifier: "com.bricecourault.luinaharness", team: testTeamID) != nil)
        for team in ["", "short", testTeamID + "\"", testTeamID.lowercased(), testTeamID + "X", String(testTeamID.dropLast()) + "\" or anchor apple or \""] {
            #expect(SigningRequirement.requirement(identifier: "a.b", team: team) == nil, "equipe « \(team) »")
        }
        for id in ["", "a\" or true or \"", "a b", "a\nb"] {
            #expect(SigningRequirement.requirement(identifier: id, team: testTeamID) == nil, "identifiant « \(id) »")
        }
        let requirement = SigningRequirement.requirement(identifier: "com.bricecourault.luinaharness", team: testTeamID)!
        #expect(!requirement.contains("cdhash") && !requirement.lowercased().contains("adhoc") && requirement.contains("anchor apple generic")
                && requirement.contains("certificate leaf[subject.OU]"))
        #expect(SigningRequirement.isWellFormed(requirement))
    }

    @Test("Equipe de configuration : absente, mal formee, ou differente de la signature reelle = nil (echec ferme)")
    func configuredTeamFailsClosed() throws {
        let bundle = try makeBundle(infoKey: nil)
        #expect(SigningRequirement.configuredTeam(bundle: bundle, ownTeam: { testTeamID }) == nil)
        let good = try makeBundle(infoKey: testTeamID)
        #expect(SigningRequirement.configuredTeam(bundle: good, ownTeam: { testTeamID }) == testTeamID)
        #expect(SigningRequirement.configuredTeam(bundle: good, ownTeam: { "ZZZZZZZZZZ" }) == nil, "discordance")
        #expect(SigningRequirement.configuredTeam(bundle: good, ownTeam: { nil }) == nil, "signature ad hoc")
        #expect(SigningRequirement.configuredTeam(bundle: try makeBundle(infoKey: "bad"), ownTeam: { "bad" }) == nil)
        #expect(SigningRequirement.ownTeamIdentifier() == nil, "le processus de test est ad hoc : aucune equipe")
    }

    private func makeBundle(infoKey: String?) throws -> Bundle {
        let dir = FileManager.default.temporaryDirectory.appending(path: "b-\(UUID().uuidString).bundle/Contents")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        var info: [String: Any] = ["CFBundleIdentifier": "test.bundle", "CFBundlePackageType": "BNDL"]
        if let infoKey { info["HubTeamIdentifier"] = infoKey }
        try (info as NSDictionary).write(to: dir.appending(path: "Info.plist"))
        return Bundle(path: dir.deletingLastPathComponent().path)!
    }

    @Test("Version de protocole incompatible (majeure differente) : refusee pour la poignee de main ET pour tout autre appel")
    func incompatibleProtocol() async throws {
        let root = try TestRoot(); defer { root.remove() }
        let service = try makeService(root: root, git: localPolicy(source: "/x"), protocolVersion: HelperProtocolVersion(major: 2, minor: 0))
        let id = ownIdentifier()!
        let requirement = "identifier \"\(id)\""
        let hello = await call(WireRequest(call: .handshake(.current)), requirement: requirement, service: service)
        guard case .response(let r1) = hello, case .failure(.incompatibleProtocol(let helper, let app)) = r1.reply else { Issue.record("\(hello)"); return }
        #expect(helper == 2 && app == 1)
        let other = await call(WireRequest(call: .gitAvailability), requirement: requirement, service: service)
        guard case .response(let r2) = other, case .failure(.incompatibleProtocol) = r2.reply else { Issue.record("\(other)"); return }
        // Cote direct (sans XPC) : meme refus par le contrat.
        await #expect(throws: HelperError.incompatibleProtocol(helper: 2, app: 1)) { try await service.handshake(app: .current) }
        // Une mineure differente reste compatible.
        let minor = try makeService(root: root, support: root.path + "/s2", git: localPolicy(source: "/x"), protocolVersion: HelperProtocolVersion(major: 1, minor: 0))
        _ = try await minor.handshake(app: HelperProtocolVersion(major: 1, minor: 9))
    }

    @Test("Messages hors forme : JSON invalide, trop gros, jeton sur un autre appel, jeton mal forme : invalidRequest")
    func malformedMessages() async throws {
        let (service, root) = try service(); defer { root.remove() }
        let requirement = "identifier \"\(ownIdentifier()!)\""
        func reply(_ raw: Data? = nil, request: WireRequest = WireRequest(call: .gitAvailability), credential: Data? = nil) async -> WireReply? {
            if case .response(let r) = await call(request, requirement: requirement, service: service, credential: credential, rawRequest: raw) { return r.reply }
            return nil
        }
        #expect(await reply(Data("pas du json".utf8)) == .failure(.invalidRequest))
        #expect(await reply(Data(repeating: 0x20, count: HubXPC.maxMessageBytes + 1)) == .failure(.invalidRequest))
        #expect(await reply(credential: Data("ghp_abcdefghijklmnop".utf8)) == .failure(.invalidRequest), "un jeton n'accompagne que startClone")
        let clone = WireRequest(call: .startClone(WireCloneRequest(CloneRequest(repository: sampleRepository, parent: ProjectLocation(path: root.path)!, folderName: FolderName("x")!))))
        #expect(await reply(request: clone, credential: Data("jeton avec espace".utf8)) == .failure(.invalidRequest))
        #expect(WireCodec.encode(Data(repeating: 1, count: HubXPC.maxMessageBytes)) == nil, "un message de plus de 256 Kio n'est pas emis")
    }

    @Test("Le contrat complet passe par XPC (en processus) : poignee de main, outils, enregistrement, configuration")
    func contractOverXPC() async throws {
        let (service, root) = try service(); defer { root.remove() }
        let requirement = "identifier \"\(ownIdentifier()!)\""
        let folder = try makeSourceRepository(in: root, name: "depot")
        let cfg = folder + "/.git/config"
        try (try String(contentsOfFile: cfg, encoding: .utf8) + "[remote \"origin\"]\n\turl = https://github.com/octo/hello\n").write(toFile: cfg, atomically: true, encoding: .utf8)
        func reply(_ call_: WireCall) async -> WireReply? {
            if case .response(let r) = await call(WireRequest(call: call_), requirement: requirement, service: service) { return r.reply }
            return nil
        }
        if case .info(let info)? = await reply(.handshake(.current)) { #expect(info.protocolVersion == .current) } else { Issue.record("handshake") }
        #expect(await reply(.gitAvailability) == .git(.available))
        let registered = await reply(.registerProject(ProjectRegistration(location: ProjectLocation(path: folder)!)))
        if case .project(let project)? = registered { #expect(project.repository == sampleRepository) } else { Issue.record("register : \(String(describing: registered))") }
        #expect(await reply(.configuration) == .configuration(.default))
        #expect(await reply(.cancelClone(CloneID())) == .failure(.unknownClone))
        #expect(await reply(.registerProject(ProjectRegistration(location: ProjectLocation(path: "/usr/bin")!))) == .failure(.folderUnavailable))
    }
}
