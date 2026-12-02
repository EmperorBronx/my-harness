import Foundation
import Darwin
import Synchronization
import Testing
@testable import HubHelperKit
import HubShared

/// Execute `body` sur un fil dedie et rend `nil` si elle n'a pas fini apres `limit` (un gel ECHOUE le test au lieu de le bloquer).
func finishesWithin<T: Sendable>(_ limit: Duration, _ body: @escaping @Sendable () -> T) -> T? {
    let result = Mutex<T?>(nil)
    let done = DispatchSemaphore(value: 0)
    Thread.detachNewThread { result.withLock { $0 = body() }; done.signal() }
    let seconds = Double(limit.components.seconds) + Double(limit.components.attoseconds) / 1e18
    guard done.wait(timeout: .now() + seconds) == .success else { return nil }
    return result.withLock { $0 }
}

/// Resultat de `body` s'il arrive en moins d'une seconde, sinon `nil` (le test echoue au lieu de se bloquer).
func withinOneSecond<T: Sendable>(_ body: @escaping @Sendable () async -> T) async -> T? {
    await withTaskGroup(of: T?.self) { group -> T? in
        group.addTask { await body() }
        group.addTask { try? await Task.sleep(for: .seconds(1)); return nil }
        let first = await group.next() ?? nil
        group.cancelAll()
        return first
    }
}

@Suite("F-31 : `.git/config` non regulier (FIFO) ne gele pas le helper")
struct FifoGitConfigTests {
    private func repositoryWithFifoConfig(_ root: TestRoot, name: String = "piege") throws -> String {
        let dir = try root.directory(name)
        _ = try root.directory(name + "/.git")
        #expect(mkfifo(dir + "/.git/config", 0o600) == 0)
        return dir
    }

    @Test("Lecture directe : un FIFO est refuse (`unsafe`) en moins d'une seconde, sans bloquer")
    func readerRefusesFifo() throws {
        let root = try TestRoot(); defer { root.remove() }
        let dir = try repositoryWithFifoConfig(root)
        let handle = try root.policy.open(ProjectLocation(path: dir)!)
        let outcome = finishesWithin(.seconds(1)) { GitConfigReader.inspect(in: handle) }
        #expect(outcome == .unsafe, "FIFO : refus attendu, sans gel (obtenu : \(String(describing: outcome)))")
    }

    @Test("registerProject sur un depot dont `.git/config` est un FIFO : repond « refuse » en moins d'une seconde, l'acteur reste libre")
    func registerRefusesFifo() async throws {
        let root = try TestRoot(); defer { root.remove() }
        let dir = try repositoryWithFifoConfig(root)
        let healthy = try makeSourceRepository(in: root, name: "sain")
        try runGit(["remote", "add", "origin", "https://github.com/octo/hello.git"], in: healthy)
        let service = try makeService(root: root, git: localPolicy(source: "/x"))
        let started = ContinuousClock.now
        let refused = await withinOneSecond {
            do throws(HelperError) { _ = try await service.registerProject(ProjectRegistration(location: ProjectLocation(path: dir)!)); return false } catch { return error == .folderUnavailable }
        }
        #expect(refused == true, "refus `folderUnavailable` attendu dans la seconde")
        #expect(ContinuousClock.now - started < .seconds(2))
        // L'acteur n'est pas gele : un autre appel aboutit immediatement.
        let other = await withinOneSecond { try? await service.registerProject(ProjectRegistration(location: ProjectLocation(path: healthy)!)) }
        #expect(other??.repository != nil, "l'acteur doit rester disponible")
    }

    @Test("Fichier appartenant a un autre utilisateur, trop gros, lien symbolique : refuses ; fichier sain : lu")
    func ownerSizeAndLinkChecks() throws {
        let root = try TestRoot(); defer { root.remove() }
        let dir = try root.directory("depot"); _ = try root.directory("depot/.git")
        try "[remote \"origin\"]\n\turl = https://github.com/octo/hello.git\n".write(toFile: dir + "/.git/config", atomically: true, encoding: .utf8)
        let handle = try root.policy.open(ProjectLocation(path: dir)!)
        #expect(GitConfigReader.inspect(in: handle) == .repository(sampleRepository))
        #expect(GitConfigReader.inspect(in: handle, owner: getuid() &+ 1) == .unsafe, "proprietaire different : refuse")
        #expect(SafeFileSystem.readRegularFile([".git", "config"], in: handle, limit: 8) == .unsafe, "trop gros")
        #expect(SafeFileSystem.readRegularFile([".git", "absent"], in: handle) == .absent)
        let other = try root.directory("depot2"); _ = try root.directory("depot2/.git")
        #expect(symlink(dir + "/.git/config", other + "/.git/config") == 0)
        #expect(GitConfigReader.inspect(in: try root.policy.open(ProjectLocation(path: other)!)) == .unsafe, "lien symbolique")
    }
}
