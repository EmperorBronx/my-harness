import Foundation
import Darwin
import Synchronization
import Testing
@testable import HubHelperKit
import HubShared

@Suite("F-39 : le calcul de taille ne bloque pas l'acteur du helper")
struct SizeMonitoringTests {
    @Test("Mesureur BLOQUANT (3 s) pendant un clonage : handshake et annulation repondent vite, l'acteur reste libre")
    func slowSizerDoesNotBlockActor() async throws {
        let root = try TestRoot(); defer { root.remove() }
        let server = try LocalHTTPServer(mode: .stall)
        defer { server.stop() }
        let sizerStarted = Mutex(false)
        let sizer: @Sendable (String, Int64, @Sendable () -> Bool) -> Int64 = { _, _, _ in
            sizerStarted.withLock { $0 = true }
            Thread.sleep(forTimeInterval: 3)
            return 0
        }
        let service = try makeService(root: root, git: httpPolicy(port: server.port, timeout: .seconds(120)), partialSizer: sizer)
        let parent = try root.directory("projets")
        let id = CloneID()
        try await service.startClone(CloneRequest(id: id, repository: sampleRepository, parent: ProjectLocation(path: parent)!, folderName: FolderName("hello")!))
        #expect(await waitUntil(timeout: .seconds(10)) { sizerStarted.withLock { $0 } }, "le mesureur doit etre appele pendant le clonage")

        let started = ContinuousClock.now
        _ = try await service.handshake(app: .current)
        let handshake = ContinuousClock.now - started
        #expect(handshake < .milliseconds(500), "handshake bloque par le calcul de taille : \(handshake)")

        let cancelStart = ContinuousClock.now
        try await service.cancelClone(id)
        let cancel = ContinuousClock.now - cancelStart
        #expect(cancel < .seconds(3), "annulation ralentie par le calcul de taille : \(cancel)")
        // L'issue arrive : annule (le mesureur lent ne retient pas la fin du clonage au-dela de son propre delai).
        let stream = try await service.observeClone(id)
        var outcome: CloneOutcome?
        for await event in stream { if case .finished(let o) = event { outcome = o } }
        if case .failed(.cancelled)? = outcome {} else { Issue.record("annulation attendue, obtenu \(String(describing: outcome))") }
    }

    @Test("Le mesureur par defaut s'interrompt quand l'annulation est demandee (grand dossier) et s'arrete au plafond")
    func defaultSizerStopsOnCancellationAndLimit() throws {
        let root = try TestRoot(); defer { root.remove() }
        let big = try root.directory("gros")
        for i in 0..<3000 { FileManager.default.createFile(atPath: big + "/f\(i)", contents: Data(repeating: 1, count: 16)) }
        let full = PartialSize.measure(path: big, limit: .max) { false }
        #expect(full >= 3000 * 16)
        let visitedBeforeCancel = Mutex(0)
        let cancelled = PartialSize.measure(path: big, limit: .max) { visitedBeforeCancel.withLock { $0 += 1 }; return true }
        #expect(cancelled < full, "interrompu avant la fin du parcours")
        #expect(PartialSize.measure(path: big, limit: 1) { false } < full, "arrete des que le plafond est depasse")
    }
}
