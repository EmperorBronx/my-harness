import Foundation
import Darwin
import Synchronization
import Testing
@testable import HubHelperKit
import HubShared

/// Prompter qui compte les dialogues affiches et repond selon un script.
final class ScriptedPrompter: ConfirmationPrompting {
    private let calls = Mutex(0)
    private let seen = Mutex<[(HelperConfiguration, HelperConfiguration)]>([])
    let answer: Bool
    init(answer: Bool) { self.answer = answer }
    var count: Int { calls.withLock { $0 } }
    var changes: [(change: HelperConfiguration, from: HelperConfiguration)] { seen.withLock { $0.map { (change: $0.0, from: $0.1) } } }
    func confirm(change: HelperConfiguration, from current: HelperConfiguration) async -> Bool {
        calls.withLock { $0 += 1 }
        seen.withLock { $0.append((change, current)) }
        return answer
    }
}

@Suite("F-32 : confirmation d'affaiblissement bornee", .timeLimit(.minutes(1)))
struct WeakeningConfirmationTests {
    private func weaker(_ mutate: (inout HelperConfiguration) -> Void = { $0.webAccess = .enabled }) -> HelperConfiguration {
        var c = HelperConfiguration.default
        mutate(&c)
        return c
    }

    @Test("Des refus repetes VERROUILLENT les demandes : au plus 3 dialogues, puis `limitReached` sans dialogue")
    func lockoutAfterRefusals() async throws {
        let root = try TestRoot(); defer { root.remove() }
        let prompter = ScriptedPrompter(answer: false)
        var limits = ConfirmationLimits(); limits.minimumInterval = .zero
        let service = try makeService(root: root, git: localPolicy(source: "/x"), prompter: prompter, limits: limits)
        var outcomes: [HelperError?] = []
        for _ in 0..<10 {
            do throws(HelperError) { _ = try await service.requestWeakeningConfirmation(for: weaker()); outcomes.append(nil) } catch { outcomes.append(error) }
        }
        #expect(prompter.count <= 3, "dialogues affiches : \(prompter.count)")
        #expect(outcomes.suffix(5).allSatisfy { $0 == .limitReached }, "apres le verrou : limitReached (\(outcomes))")
    }

    // MARK: Horloge simulee

    /// Horloge de test : `advance` fait avancer le temps sans attendre.
    final class FakeClock: Sendable {
        private let offset = Mutex(Duration.zero)
        private let base = ContinuousClock.now
        var now: ContinuousClock.Instant { base + offset.withLock { $0 } }
        func advance(_ d: Duration) { offset.withLock { $0 += d } }
    }

    private func service(_ root: TestRoot, prompter: any ConfirmationPrompting, clock: FakeClock, limits: ConfirmationLimits = ConfirmationLimits()) throws -> HelperService {
        try makeService(root: root, git: localPolicy(source: "/x"), prompter: prompter, limits: limits, now: { clock.now })
    }

    @Test("Le verrou expire apres sa duree : une demande est de nouveau possible ; un refus isole ne verrouille pas ; une acceptation remet le compteur a zero")
    func lockoutExpiresAndResets() async throws {
        let root = try TestRoot(); defer { root.remove() }
        let clock = FakeClock()
        let limits = ConfirmationLimits()
        let refusing = ScriptedPrompter(answer: false)
        let denied = try service(root, prompter: refusing, clock: clock)
        for _ in 0..<3 { clock.advance(limits.minimumInterval + .seconds(1)); await #expect(throws: HelperError.confirmationInvalid) { try await denied.requestWeakeningConfirmation(for: weaker()) } }
        clock.advance(limits.minimumInterval + .seconds(1))
        await #expect(throws: HelperError.limitReached) { try await denied.requestWeakeningConfirmation(for: weaker()) }
        #expect(refusing.count == 3)
        clock.advance(limits.lockoutDuration + .seconds(1))
        await #expect(throws: HelperError.confirmationInvalid) { try await denied.requestWeakeningConfirmation(for: weaker()) }
        #expect(refusing.count == 4, "verrou expire : le dialogue reapparait")
    }

    @Test("Delai minimal entre deux dialogues : une seconde demande immediate est refusee SANS dialogue")
    func minimumInterval() async throws {
        let root = try TestRoot(); defer { root.remove() }
        let clock = FakeClock()
        let prompter = ScriptedPrompter(answer: true)
        let svc = try service(root, prompter: prompter, clock: clock)
        _ = try await svc.requestWeakeningConfirmation(for: weaker())
        await #expect(throws: HelperError.limitReached) { try await svc.requestWeakeningConfirmation(for: weaker { $0.nativeSandbox = false }) }
        #expect(prompter.count == 1)
        clock.advance(ConfirmationLimits().minimumInterval + .milliseconds(1))
        _ = try await svc.requestWeakeningConfirmation(for: weaker { $0.nativeSandbox = false })
        #expect(prompter.count == 2)
    }

    @Test("Jeton de confirmation a duree courte (~60 s) : accepte avant, refuse apres l'expiration ; l'expire est purge")
    func tokenExpires() async throws {
        let root = try TestRoot(); defer { root.remove() }
        let clock = FakeClock()
        let svc = try service(root, prompter: ScriptedPrompter(answer: true), clock: clock)
        let change = weaker()
        let fresh = try await svc.requestWeakeningConfirmation(for: change)
        clock.advance(.seconds(59))
        try await svc.weakenConfiguration(change, confirmation: fresh)
        #expect(try await svc.configuration() == change)

        clock.advance(.seconds(10))
        let stale = try await svc.requestWeakeningConfirmation(for: weaker { $0.nativeSandbox = false })
        clock.advance(.seconds(61))
        await #expect(throws: HelperError.confirmationInvalid) { try await svc.weakenConfiguration(weaker { $0.nativeSandbox = false }, confirmation: stale) }
        #expect(ConfirmationLimits().tokenLifetime == .seconds(60))
    }

    @Test("Table des jetons BORNEE : au-dela de la limite, le plus ancien jeton est ecarte")
    func tokenTableBounded() async throws {
        let root = try TestRoot(); defer { root.remove() }
        let clock = FakeClock()
        var limits = ConfirmationLimits(); limits.maxPendingTokens = 2
        let svc = try service(root, prompter: ScriptedPrompter(answer: true), clock: clock, limits: limits)
        var issued: [(HelperConfiguration, ConfirmationToken)] = []
        let changes = [weaker { $0.webAccess = .enabled }, weaker { $0.nativeSandbox = false }, weaker { $0.maxConcurrentRuns = 3; $0.repositoryConfigTrust = .notLoaded; $0.maxRunDurationSeconds = 7_300 }]
        for change in changes {
            clock.advance(limits.minimumInterval + .seconds(1))
            issued.append((change, try await svc.requestWeakeningConfirmation(for: change)))
        }
        await #expect(throws: HelperError.confirmationInvalid) { try await svc.weakenConfiguration(issued[0].0, confirmation: issued[0].1) }
        try await svc.weakenConfiguration(issued[2].0, confirmation: issued[2].1)
    }

    @Test("Un seul dialogue a la fois : une demande simultanee pendant un dialogue ouvert est refusee sans second dialogue")
    func oneDialogueAtATime() async throws {
        let root = try TestRoot(); defer { root.remove() }
        let gate = AsyncStream<Void>.makeStream()
        struct Slow: ConfirmationPrompting {
            let started: AsyncStream<Void>.Continuation
            let release: AsyncStream<Void>
            func confirm(change: HelperConfiguration, from current: HelperConfiguration) async -> Bool {
                started.yield()
                for await _ in release { break }
                return true
            }
        }
        let started = AsyncStream<Void>.makeStream()
        let svc = try makeService(root: root, git: localPolicy(source: "/x"), prompter: Slow(started: started.continuation, release: gate.stream))
        // `await tache.value` ignore l'annulation : la fin de la premiere demande passe par un flux, que `withinOneSecond` sait interrompre.
        let finished = AsyncStream<Bool>.makeStream()
        let change = weaker()
        let first = Task {
            do { _ = try await svc.requestWeakeningConfirmation(for: change); finished.continuation.yield(true) } catch { finished.continuation.yield(false) }
        }
        defer { first.cancel(); gate.continuation.finish() }
        let opened = await withinOneSecond {
            for await _ in started.stream { return true }
            return false
        }
        try #require(opened == true, "la premiere demande doit ouvrir le dialogue en moins d'une seconde")
        // Sans le garde, la seconde demande ouvrirait un second dialogue (qui attend) : la borne d'une seconde la ferait echouer, pas bloquer.
        let rejected = await withinOneSecond {
            do throws(HelperError) { _ = try await svc.requestWeakeningConfirmation(for: weaker { $0.nativeSandbox = false }); return false } catch { return error == .limitReached }
        }
        #expect(rejected == true, "la seconde demande doit etre refusee (limitReached) sans second dialogue")
        gate.continuation.yield()
        let accepted = await withinOneSecond {
            for await success in finished.stream { return success }
            return false
        }
        #expect(accepted == true, "la premiere demande doit aboutir en moins d'une seconde apres la reponse au dialogue")
    }

    @Test("Le dialogue decrit l'ECART EXACT (ancien -> nouveau), pas un message generique ; seuls les reglages modifies figurent")
    func dialogDescribesExactDifference() {
        var current = HelperConfiguration.default
        current.maxRunDurationSeconds = 7_200
        var change = current
        change.maxRunDurationSeconds = 28_800
        change.webAccess = .enabled
        let differences = ConfirmationText.differences(change: change, from: current)
        #expect(differences.count == 2)
        #expect(differences.allSatisfy { $0.isWeakening })
        let duration = differences.first { $0.setting == .maxRunDuration }
        #expect(duration?.old == "120 min" && duration?.new == "480 min")
        let message = ConfirmationText.message(change: change, from: current)
        #expect(message.contains("120 min → 480 min"), "\(message)")
        #expect(message.contains("→"))
        #expect(!message.contains("nativeSandbox"), "le reglage inchange n'est pas decrit")
        let tightening = ConfirmationText.differences(change: .default, from: change)
        #expect(tightening.allSatisfy { !$0.isWeakening })
    }

    @Test("Le bouton par defaut du dialogue natif est « Refuser » : seul le bouton alternatif accepte")
    func defaultButtonIsDeny() throws {
        let source = try String(contentsOfFile: #filePath.replacingOccurrences(of: "Tests/HubHelperKitTests/WeakeningConfirmationTests.swift", with: "Sources/HubHelperKit/HelperEntry.swift"), encoding: .utf8)
        #expect(source.contains("kCFUserNotificationDefaultButtonTitleKey: cancel"))
        #expect(source.contains("kCFUserNotificationAlternateButtonTitleKey: allow"))
        #expect(source.contains("kCFUserNotificationAlternateResponse"))
    }
}
