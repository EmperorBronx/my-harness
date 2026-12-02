import Testing
import Foundation
@testable import HubShared

@Suite("Lot 4a-3 : confirmation de nettoyage, transport XPC, exigence de signature, nettoyeur de secrets")
struct WireAndCleanupTests {
    @Test("CloneEvent.cleanup : sans effet sur l'etat, memorise pour l'issue, remis a zero par reset ; absent = non confirme")
    func cleanupEvent() {
        var machine = CloneStateMachine()
        machine.apply(.begin)
        machine.apply(.started)
        #expect(machine.failureCleanup == nil)
        #expect(machine.apply(.cleanup(.confirmed)) == .unchanged)
        #expect(machine.state == .running(.connecting))
        machine.apply(.outcome(.failed(.network)))
        #expect(machine.state == .failed(.network) && machine.failureCleanup == .confirmed)
        machine.apply(.cleanup(.notConfirmed))
        #expect(machine.failureCleanup == .confirmed, "etat terminal : une confirmation tardive est ignoree")
        #expect(machine.state == .failed(.network))
        machine.reset()
        #expect(machine.failureCleanup == nil)
    }

    @Test("Le mock emet la confirmation AVANT l'issue d'un echec ; un helper « 1.0 » (failureCleanup nil) n'en emet aucune")
    func mockEmitsCleanup() async throws {
        for (script, expected) in [(MockProjectHelper.CloneScript(ending: .failure(.network), failureCleanup: .confirmed), CloneCleanup.confirmed),
                                   (.init(ending: .failure(.network), failureCleanup: .notConfirmed), .notConfirmed)] {
            let mock = makeMock(script: script)
            var machine = CloneStateMachine()
            try await runClone(mock, machine: &machine)
            #expect(machine.state == .failed(.network) && machine.failureCleanup == expected)
        }
        let legacy = makeMock(script: .init(ending: .failure(.network), failureCleanup: nil))
        var machine = CloneStateMachine()
        try await runClone(legacy, machine: &machine)
        #expect(machine.state == .failed(.network) && machine.failureCleanup == nil, "sans confirmation : jamais « supprime »")
    }

    @Test("Contrat 1.1 : meme majeure que 1.0 (compatible), la mineure change")
    func protocolVersion() {
        #expect(HelperProtocolVersion.current == HelperProtocolVersion(major: 1, minor: 1))
        #expect(HelperProtocolVersion.current.isCompatible(with: HelperProtocolVersion(major: 1, minor: 0)))
        #expect(!HelperProtocolVersion.current.isCompatible(with: HelperProtocolVersion(major: 2, minor: 0)))
    }

    @Test("Transport : chaque appel du contrat se code et se decode a l'identique ; un message de plus de 256 Kio est refuse")
    func wireRoundTrip() throws {
        let calls: [WireCall] = [
            .handshake(.current), .gitAvailability, .registerProject(ProjectRegistration(location: location())),
            .startClone(WireCloneRequest(cloneRequest())), .cancelClone(CloneID()), .observeClone(CloneID()), .configuration,
            .tightenConfiguration(.default), .requestWeakeningConfirmation(.default),
            .weakenConfiguration(.default, ConfirmationToken(rawValue: Data(repeating: 9, count: 32))!),
            .startAgent(AgentLaunchRequest(projectID: ProjectID(), prompt: AgentPrompt("x")!,
                                           consent: ConsentProof(textVersion: 1, textHash: goodHash, folder: projectFolder, repoKey: repo().key)))
        ]
        for call in calls {
            let data = try #require(WireCodec.encode(WireRequest(call: call)))
            #expect(WireCodec.decode(WireRequest.self, from: data)?.call == call)
        }
        #expect(WireCodec.decode(WireRequest.self, from: Data(repeating: 0x20, count: HubXPC.maxMessageBytes + 1)) == nil)
        #expect(WireCodec.decode(WireRequest.self, from: Data("{}".utf8)) == nil)
        for reply in [WireReply.done, .failure(.busy), .git(.available), .configuration(.default)] {
            let data = try #require(WireCodec.encode(WireResponse(reply: reply)))
            #expect(WireCodec.decode(WireResponse.self, from: data)?.reply == reply)
        }
        let event = WireEvent(clone: CloneID(), event: .cleanup(.confirmed))
        #expect(WireCodec.decode(WireEvent.self, from: try #require(WireCodec.encode(event))) == event)
    }

    @Test("Le jeton n'est PAS encodable dans une requete : WireCloneRequest ne contient aucun champ de jeton")
    func wireCloneRequestHasNoToken() throws {
        let request = cloneRequest(credential: fakeCredential())
        let json = String(decoding: try #require(WireCodec.encode(WireCloneRequest(request))), as: UTF8.self)
        #expect(!json.contains(fakeTokenString) && !json.lowercased().contains("credential") && !json.lowercased().contains("token"))
        let names = Mirror(reflecting: WireCloneRequest(request)).children.compactMap(\.label).sorted()
        #expect(names == ["folderName", "id", "parent", "repository"])
    }

    @Test("Le nettoyeur de secrets vit dans HubShared (partage avec le helper) et masque un jeton coupe entre deux morceaux")
    func scrubberIsShared() {
        #expect(SecretScrubber.scrub("x \(fakeTokenString) y") == "x [redacted] y")
        var stream = SecretStreamScrubber()
        let half = fakeTokenString.count / 2
        let out = stream.push("a " + fakeTokenString.prefix(half)) + stream.push(String(fakeTokenString.dropFirst(half)) + " b") + stream.finish()
        #expect(!out.contains(fakeTokenString) && out.contains("[redacted]"))
    }

    @Test("SigningRequirement : forme exacte validee au spike S6, equipe et identifiant valides seulement, jamais d'injection")
    func signingRequirement() {
        #expect(SigningRequirement.requirement(identifier: "com.bricecourault.luinaharness.helper", team: testTeamID)
                == "identifier \"com.bricecourault.luinaharness.helper\" and anchor apple generic and certificate leaf[subject.OU] = \"\(testTeamID)\"")
        #expect(SigningRequirement.isWellFormed(SigningRequirement.requirement(identifier: HubXPC.serviceIdentifier, team: testTeamID)!))
        for team in ["", String(testTeamID.dropLast()), testTeamID + "1", testTeamID.lowercased(), String(testTeamID.dropLast()) + "\""] { #expect(SigningRequirement.requirement(identifier: "a", team: team) == nil) }
        for id in ["", "a b", "a\"b", String(repeating: "a", count: 200)] { #expect(SigningRequirement.requirement(identifier: id, team: testTeamID) == nil) }
        #expect(!SigningRequirement.isWellFormed("identifier \"x\" and"))
        #expect(HubXPC.serviceIdentifier == "com.bricecourault.luinaharness.helper" && HubXPC.appIdentifier == "com.bricecourault.luinaharness")
    }
}
