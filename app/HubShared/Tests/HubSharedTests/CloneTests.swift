import Testing
import Foundation
@testable import HubShared

@Suite("Machine a etats et clonage via le mock")
struct CloneTests {
    @Test("Les 7 causes d'echec sont toutes mappees (mock + machine)", arguments: CloneFailureKind.allRepresentatives + [.cancelled(cleaned: false)])
    func allFailureKinds(kind: CloneFailureKind) async throws {
        let mock = makeMock(script: .init(ending: .failure(kind)))
        var machine = CloneStateMachine()
        try await runClone(mock, machine: &machine)
        switch kind {
        case .cancelled(let cleaned): #expect(machine.state == .cancelled(cleaned: cleaned))
        default: #expect(machine.state == .failed(kind))
        }
        #expect(machine.terminalTransitions == 1)
    }

    @Test("Il y a exactement 7 causes representees")
    func sevenCauses() {
        #expect(CloneFailureKind.allRepresentatives.count == 7)
        #expect(Set(CloneFailureKind.allRepresentatives).count == 7)
    }

    @Test("Succes : progression monotone puis termine")
    func success() async throws {
        let mock = makeMock()
        var machine = CloneStateMachine()
        try await runClone(mock, machine: &machine)
        guard case .completed(let repository) = machine.state else { Issue.record("attendu completed"); return }
        #expect(repository.folderName.rawValue == "Hello-World")
        #expect(machine.terminalTransitions == 1)
    }

    @Test("Progression : le pourcentage ne recule pas, valeurs bornees")
    func monotoneProgress() {
        var m = CloneStateMachine()
        m.apply(.begin); m.apply(.started)
        m.apply(.progress(.downloading(60)))
        #expect(m.apply(.progress(.downloading(40))) == .unchanged)
        #expect(m.state == .running(.downloading(60)))
        #expect(m.apply(.progress(.connecting)) == .unchanged)
        #expect(CloneProgress.downloading(250).percent == 100)
        #expect(CloneProgress.downloading(-3).percent == 0)
        #expect(CloneProgress.preparing.percent == nil)
        #expect(CloneProgress(stage: .connecting, percent: 50).percent == nil)
    }

    @Test("Annulation tardive trop tard : termine, jamais mixte")
    func lateCancelTooLate() async throws {
        let mock = makeMock(script: .init(ending: .success, lateCancel: .tooLate))
        var machine = CloneStateMachine()
        let request = cloneRequest()
        machine.apply(.begin)
        try await mock.startClone(request)
        machine.apply(.started)
        let stream = try await mock.observeClone(request.id)
        await mock.step()
        try await mock.cancelClone(request.id)
        machine.apply(.cancelRequested)
        #expect(machine.state == .cancelling)
        await mock.runToEnd()
        await machine.consume(stream)
        guard case .completed = machine.state else { Issue.record("attendu completed, obtenu \(machine.state)"); return }
        #expect(machine.terminalTransitions == 1)
        #expect(await mock.terminalEventCount == 1)
        // Un second signal apres l'etat terminal n'altere rien.
        #expect(machine.apply(.outcome(.failed(.cancelled(cleaned: true)))) == .unchanged)
        #expect(machine.apply(.cancelRequested) == .unchanged)
        guard case .completed = machine.state else { Issue.record("etat modifie apres terminal"); return }
    }

    @Test("Annulation prise en compte : annule, jamais termine")
    func lateCancelHonored() async throws {
        let mock = makeMock(script: .init(ending: .success, lateCancel: .honor, cleanedOnCancel: true))
        var machine = CloneStateMachine()
        let request = cloneRequest()
        machine.apply(.begin)
        try await mock.startClone(request)
        machine.apply(.started)
        let stream = try await mock.observeClone(request.id)
        await mock.step()
        try await mock.cancelClone(request.id)
        try await mock.cancelClone(request.id)      // idempotent
        machine.apply(.cancelRequested)
        await mock.runToEnd()
        await machine.consume(stream)
        #expect(machine.state == .cancelled(cleaned: true))
        #expect(machine.terminalTransitions == 1)
        #expect(await mock.terminalEventCount == 1)
        try await mock.cancelClone(request.id)      // apres la fin : sans effet
        #expect(await mock.terminalEventCount == 1)
    }

    @Test("Annuler un clonage inconnu : erreur typee")
    func cancelUnknown() async {
        let mock = makeMock()
        await #expect(throws: HelperError.unknownClone) { try await mock.cancelClone(CloneID()) }
    }

    @Test("Double appel : une seule tache, erreur busy")
    func doubleCall() async throws {
        let mock = makeMock()
        try await mock.startClone(cloneRequest())
        await #expect(throws: HelperError.busy) { try await mock.startClone(cloneRequest()) }
        #expect(await mock.startedCloneCount == 1)
        var m = CloneStateMachine()
        m.apply(.begin)
        #expect(m.apply(.begin) == .rejected(.busy))
        await mock.runToEnd()
        try await mock.startClone(cloneRequest())      // libre apres la fin
        #expect(await mock.startedCloneCount == 2)
    }

    @Test("Machine : un etat terminal exige reset explicite")
    func terminalNeedsReset() {
        var m = CloneStateMachine()
        m.apply(.begin); m.apply(.connectionLost)
        #expect(m.state == .interrupted)
        #expect(m.apply(.begin) == .rejected(.notIdle))
        m.reset()
        #expect(m.apply(.begin) == .changed(.preparing))
        #expect(m.terminalTransitions == 0)
    }

    @Test("Crash simule : interrompu, appels en connectionLost, reprise apres restart")
    func crashThenRecover() async throws {
        let mock = makeMock(script: .init(ending: .crash))
        var machine = CloneStateMachine()
        try await runClone(mock, machine: &machine)
        #expect(machine.state == .interrupted)
        #expect(machine.terminalTransitions == 1)
        #expect(await mock.terminalEventCount == 0)      // aucune issue emise : le flux s'arrete net
        await #expect(throws: HelperError.connectionLost) { try await mock.startClone(cloneRequest()) }
        await #expect(throws: HelperError.connectionLost) { _ = try await mock.gitAvailability() }
        // Reprise : le helper redemarre, la machine est remise a zero, un nouveau clonage reussit.
        await mock.restart()
        await mock.setCloneScript(.init(ending: .success))
        machine.reset()
        try await runClone(mock, machine: &machine)
        guard case .completed = machine.state else { Issue.record("reprise echouee : \(machine.state)"); return }
    }

    @Test("Crash pendant l'annulation : interrompu")
    func crashWhileCancelling() async throws {
        let mock = makeMock(script: .init(ending: .success))
        var machine = CloneStateMachine()
        let request = cloneRequest()
        machine.apply(.begin)
        try await mock.startClone(request)
        let stream = try await mock.observeClone(request.id)
        try await mock.cancelClone(request.id)
        machine.apply(.cancelRequested)
        await mock.simulateCrash()
        await machine.consume(stream)
        #expect(machine.state == .interrupted)
    }

    @Test("Observation tardive d'un echec : confirmation de nettoyage puis issue rejouees a chaque observateur (comme le helper reel)")
    func lateObservationReplaysFailure() async throws {
        let mock = makeMock(script: .init(ending: .failure(.network), failureCleanup: .confirmed))
        let request = cloneRequest()
        try await mock.startClone(request)
        await mock.runToEnd()                                   // termine AVANT toute observation
        for _ in 1...2 {
            var events: [CloneEvent] = []
            for await event in try await mock.observeClone(request.id) { events.append(event) }
            #expect(events == [.cleanup(.confirmed), .finished(.failed(.network))])
        }
        #expect(await mock.terminalEventCount == 1)             // un rejeu n'est pas une seconde issue
    }

    @Test("Observation tardive d'un succes deja observe : meme issue, sans la progression")
    func lateObservationReplaysSuccess() async throws {
        let mock = makeMock()
        let request = cloneRequest()
        try await mock.startClone(request)
        let first = try await mock.observeClone(request.id)
        await mock.runToEnd()
        var live: [CloneEvent] = []
        for await event in first { live.append(event) }
        let outcome = try #require(live.last)
        guard case .finished(.completed) = outcome else { Issue.record("attendu completed, obtenu \(outcome)"); return }
        var replayed: [CloneEvent] = []
        for await event in try await mock.observeClone(request.id) { replayed.append(event) }
        #expect(replayed == [outcome])
    }

    @Test("Observation apres un arret brutal : aucune issue inventee, flux vide (« helper mort »)")
    func lateObservationAfterCrashHasNoOutcome() async throws {
        let mock = makeMock(script: .init(ending: .crash))
        let request = cloneRequest()
        try await mock.startClone(request)
        await mock.runToEnd()
        await mock.restart()
        var events: [CloneEvent] = []
        for await event in try await mock.observeClone(request.id) { events.append(event) }
        #expect(events.isEmpty)
    }

    @Test("Outils en ligne de commande absents : precondition, pas un echec de clonage")
    func gitMissing() async throws {
        let mock = makeMock(git: .commandLineToolsMissing)
        #expect(try await mock.gitAvailability() == .commandLineToolsMissing)
        await #expect(throws: HelperError.gitUnavailable) { try await mock.startClone(cloneRequest()) }
    }

    @Test("Le jeton n'est pas conserve par le mock et peut etre efface")
    func credentialZeroize() async throws {
        let credential = fakeCredential()
        try await makeMock().startClone(cloneRequest(credential: credential))
        credential.zeroize()
        #expect(credential.isZeroized)
        #expect(credential.withBytes { $0.count } == 0)
    }

    @Test("Poignee de main : version compatible / incompatible")
    func handshake() async throws {
        let mock = makeMock()
        let info = try await mock.handshake(app: .current)
        #expect(info.protocolVersion == .current)
        await #expect(throws: HelperError.incompatibleProtocol(helper: 1, app: 2)) {
            _ = try await mock.handshake(app: .init(major: 2, minor: 0))
        }
        #expect(HelperProtocolVersion(major: 1, minor: 0) < HelperProtocolVersion(major: 1, minor: 1))
    }
}
