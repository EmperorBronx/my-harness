import Foundation
import HubShared

/// Orchestration du clonage cote application : `CloneStateMachine` + un `ProjectHelper` injecte + `ProjectService` + `GitHubAccount`.
///
/// Garanties (verifiees sur le mock) :
/// - UN seul clonage a la fois : la decision est prise avant tout `await` ; un second appel leve `busy`, ne cree aucune tache.
/// - Issue unique : terminee OU annulee, jamais les deux, annulation tardive comprise (la machine absorbe toute entree apres l'issue).
/// - Aucun texte brut git : le helper ne renvoie que des causes typees ; ce module n'en invente aucune.
/// - Ce module ne supprime JAMAIS un dossier. Le dossier partiel appartient au helper ; apres un arret brutal, il est SIGNALE au
///   helper (voir `recoverInterruptedClones`), qui decide et agit seul.
/// - Premiere tentative TOUJOURS sans jeton. Pour `CloneAccess.storedToken`, une seconde tentative AVEC jeton n'a lieu que si la premiere
///   echoue en `notFoundOrPrivate` ; le jeton est alors remis au helper en `GitHubCredential` (octets) puis efface des le retour de
///   `startClone` (le transport doit avoir copie les octets avant de retourner).
///
/// Cycle du projet : reserve a l'appel de `start` (etat `cloning`, doublons de depot et de dossier refuses AVANT de cloner, nom par
/// defaut = nom du depot), finalise a la fin (`ready` + identite du dossier fournie par le helper), retire en cas d'echec ou d'annulation
/// nettoyee, laisse `interrupted` si le helper ou l'app s'arrete.
public actor CloneService {
    private struct Current {
        let id: CloneID
        let projectID: UUID
        let repositoryKey: RepositoryKey
        /// Identifiant de la tentative en cours cote helper (change a la seconde tentative, avec jeton).
        var helperID: CloneID
        var helperStarted = false
        /// Present tant qu'une seconde tentative AVEC jeton reste permise (acces `storedToken`, premiere tentative sans jeton).
        var tokenRetry: TokenRetryContext?
        var continuation: AsyncStream<CloneUpdate>.Continuation?
    }

    /// Ce qu'il faut pour rejouer la demande avec le jeton apres un echec « introuvable ou prive ».
    private struct TokenRetryContext {
        let repository: RepositoryReference
        let parent: ProjectLocation
        let folderName: FolderName
    }

    private enum TokenRetry {
        case notRetried
        case restarted(AsyncStream<CloneEvent>?)
    }

    private let helper: any ProjectHelper
    private let projects: ProjectService
    private let github: GitHubAccount
    private let log: HubLogger
    private let homeDirectory: String

    private var machine = CloneStateMachine()
    private var current: Current?

    /// Derniere issue (conservee pour une interface qui aurait manque le flux).
    public private(set) var lastResult: CloneResult?
    /// Nombre de taches de clonage creees depuis la creation du service (tests : « une seule tache »).
    private(set) var startedTaskCount = 0

    package init(helper: any ProjectHelper, projects: ProjectService, github: GitHubAccount,
                 logSink: any HubLogSink = NullLogSink(), homeDirectory: String = CloneService.userHomeDirectory()) {
        self.helper = helper
        self.projects = projects
        self.github = github
        self.log = HubLogger(sink: logSink, category: "Clone")
        self.homeDirectory = homeDirectory
    }

    public var state: CloneState { machine.state }

    // MARK: Demarrage

    /// Demarre un clonage. Retourne le flux d'avancement ; ITERER n'est pas facultatif : terminer l'iteration, annuler la tache qui itere
    /// ou abandonner le flux annule le clonage (comme `ChatService.stream`). `cancel()` reste disponible.
    public func start(_ request: CloneStartRequest) async throws(CloneStartError) -> AsyncStream<CloneUpdate> {
        // 1. Une seule operation a la fois : decide AVANT tout `await` (l'acteur est reentrant aux suspensions).
        if machine.state.isTerminal { machine.reset() }
        guard case .changed = machine.apply(.begin) else { throw .busy }

        let cloneID = CloneID()
        let reservation: ProjectSnapshot
        let cloneRequest: CloneRequest
        let resumed = request.restarting != nil
        do throws(CloneStartError) {
            let destination = try Self.destination(for: request, cloneID: cloneID)
            try await requireGit()
            // Premiere tentative TOUJOURS sans jeton (un depot public n'a pas besoin du jeton). Pour `storedToken`, on verifie seulement
            // qu'un jeton est lisible (sinon `tokenRequired` / `tokenUnreadable`, comportement inchange) puis on l'efface aussitot ;
            // il sera relu seulement si la premiere tentative echoue en `notFoundOrPrivate`.
            try await requireStoredTokenIfRequested(request.access)
            cloneRequest = CloneRequest(id: cloneID, repository: request.repository, parent: request.parent,
                                        folderName: destination.folderName, credential: nil)
            do throws(ProjectError) {
                if let restarting = request.restarting {
                    // Reprise : la ligne `interrupted` existante passe a `cloning` (jamais supprimee avant que la relance ait demarre).
                    reservation = try await projects.resumeClone(
                        restarting, repository: request.repository, folderPath: destination.path, partialPath: destination.partialPath)
                } else {
                    reservation = try await projects.beginClone(
                        repository: request.repository, name: request.projectName, folderPath: destination.path,
                        folderLabel: Self.label(for: destination.path, home: homeDirectory), partialPath: destination.partialPath)
                }
            } catch { throw .project(error) }
        } catch {
            machine.reset()
            throw error
        }
        current = Current(
            id: cloneID, projectID: reservation.id, repositoryKey: request.repository.key, helperID: cloneID,
            tokenRetry: request.access == .storedToken
                ? TokenRetryContext(repository: request.repository, parent: request.parent, folderName: cloneRequest.folderName) : nil)

        // 2. Le helper (premiere tentative : jamais de jeton).
        do throws(CloneStartError) {
            guard machine.state != .cancelling else { throw .cancelled }
            do throws(HelperError) { try await helper.startClone(cloneRequest) } catch { throw .from(error) }
        } catch {
            // La relance n'a pas demarre : une ligne reprise redevient `interrupted` (elle n'a jamais ete supprimee), une reservation neuve est retiree.
            if resumed { try? await projects.markClone(reservation.id, state: .interrupted, keepPartialPath: false) } else { await release(reservation.id) }
            current = nil
            machine.reset()
            throw error
        }

        current?.helperStarted = true
        machine.apply(.started)
        log.log(.info, "clonage demarre id=\(cloneID.rawValue.uuidString) acces=\(request.access)")

        // Observer TOUT DE SUITE : un clonage rapide peut finir avant une observation tardive (flux vide = « helper mort » a tort).
        let observed: AsyncStream<CloneEvent>?
        do throws(HelperError) { observed = try await helper.observeClone(cloneID) } catch {
            log.log(.info, "observation impossible : \(error.code)")
            observed = nil
        }

        let (stream, continuation) = AsyncStream<CloneUpdate>.makeStream(bufferingPolicy: .bufferingNewest(64))
        current?.continuation = continuation
        if machine.state == .cancelling { continuation.yield(.cancelling) }
        continuation.onTermination = { [weak self] _ in
            Task { await self?.consumerEnded(cloneID) }
        }
        startedTaskCount += 1
        Task { await self.run(cloneID, observing: observed) }
        // Une annulation arrivee pendant la preparation est transmise maintenant que le helper connait le clonage.
        if machine.state == .cancelling { await forwardCancel(cloneID) }
        return stream
    }

    // MARK: Annulation

    /// Demande l'annulation. L'issue (annulee, ou terminee si c'est trop tard) arrive par le flux ; jamais les deux.
    public func cancel() async {
        guard machine.state.isActive else { return }
        guard case .changed = machine.apply(.cancelRequested) else { return }   // deja en annulation : sans effet
        guard let current else { return }          // encore en preparation : `start` verifie l'etat avant d'appeler le helper
        current.continuation?.yield(.cancelling)
        if current.helperStarted { await forwardCancel(current.helperID) }
    }

    private func forwardCancel(_ id: CloneID) async {
        do throws(HelperError) { try await helper.cancelClone(id) } catch {
            // Le flux d'evenements dira la suite (fin sans issue = `interrupted`).
            log.log(.info, "annulation non transmise : \(error.code)")
        }
    }

    private func consumerEnded(_ id: CloneID) async {
        guard current?.id == id, machine.state.isActive else { return }
        await cancel()
    }

    // MARK: Deroulement

    private func run(_ id: CloneID, observing observed: AsyncStream<CloneEvent>?) async {
        var observed = observed
        while true {
            publishProgress()
            if let observed {
                for await event in observed {
                    switch event {
                    case .progress(let progress): machine.apply(.progress(progress))
                    case .cleanup(let cleanup): machine.apply(.cleanup(cleanup))
                    case .finished(let outcome): machine.apply(.outcome(outcome))
                    }
                    if machine.state.isTerminal { break }
                    publishProgress()
                }
            }
            // Flux termine sans issue : le helper est mort.
            if machine.state.isActive { machine.apply(.connectionLost) }
            // Introuvable ou prive apres une tentative SANS jeton : une seule seconde tentative, avec le jeton enregistre.
            guard case .failed(.notFoundOrPrivate) = machine.state, case .restarted(let next) = await retryWithToken(id) else { break }
            observed = next
        }
        await finish(id)
    }

    /// Seconde tentative avec le jeton. La machine est remise en etat actif AVANT tout `await` (une annulation de l'utilisateur
    /// reste donc prise en compte) ; sans jeton lisible, l'echec d'origine est conserve (l'interface propose d'en ajouter un).
    private func retryWithToken(_ id: CloneID) async -> TokenRetry {
        guard let running = current, running.id == id, let context = running.tokenRetry else { return .notRetried }
        current?.tokenRetry = nil
        current?.helperStarted = false
        machine.reset()
        machine.apply(.begin)

        var credential: GitHubCredential?
        do throws(GitHubAccountError) { credential = try await github.credentialForClone() } catch { credential = nil }
        guard let token = credential, machine.state != .cancelling else {
            credential?.zeroize()
            restoreAfterNoRetry()
            return .notRetried
        }

        let newID = CloneID()
        let request = CloneRequest(id: newID, repository: context.repository, parent: context.parent,
                                   folderName: context.folderName, credential: token)
        // Trace du dossier partiel de CETTE tentative (reprise apres arret brutal) ; ne supprime rien.
        try? await projects.updateClonePartialPath(
            running.projectID, partialPath: Self.join(context.parent.path, Self.partialFolderName(for: newID)))
        do throws(HelperError) { try await helper.startClone(request) } catch {
            token.zeroize()
            log.log(.info, "seconde tentative impossible : \(error.code)")
            if case .connectionLost = error { machine.apply(.connectionLost) } else { restoreAfterNoRetry() }
            return .notRetried
        }
        token.zeroize()
        current?.helperID = newID
        current?.helperStarted = true
        machine.apply(.started)
        log.log(.info, "clonage rejoue avec jeton id=\(running.id.rawValue.uuidString)")
        let observed: AsyncStream<CloneEvent>?
        do throws(HelperError) { observed = try await helper.observeClone(newID) } catch { observed = nil }
        if machine.state == .cancelling { await forwardCancel(newID) }
        return .restarted(observed)
    }

    /// Pas de seconde tentative : retour a l'etat terminal d'origine (ou annule si l'utilisateur l'a demande entre-temps).
    private func restoreAfterNoRetry() {
        let outcome: CloneOutcome = machine.state == .cancelling ? .failed(.cancelled(cleaned: true)) : .failed(.notFoundOrPrivate)
        machine.apply(.outcome(outcome))
    }

    private func publishProgress() {
        if case .running(let progress) = machine.state { current?.continuation?.yield(.progress(progress)) }
    }

    private func finish(_ id: CloneID) async {
        guard let running = current, running.id == id else { return }
        let result = await settle(running)
        lastResult = result
        log.log(.info, "clonage termine id=\(id.rawValue.uuidString) issue=\(Self.code(of: result))")
        running.continuation?.yield(.finished(result))
        running.continuation?.finish()
        current = nil
    }

    /// Traduit l'etat terminal de la machine en resultat et met le projet a jour. Un seul passage par clonage.
    private func settle(_ running: Current) async -> CloneResult {
        switch machine.state {
        case .completed(let cloned):
            // Le depot reellement clone (lu par le helper) doit etre celui demande : sinon l'accord par depot serait trompeur.
            if let actual = cloned.project.repository, actual.key != running.repositoryKey {
                try? await projects.markClone(running.projectID, state: .failed, keepPartialPath: false)
                return .failed(.other, cleanup: .notConfirmed)
            }
            do throws(ProjectError) {
                let snapshot = try await projects.finishClone(running.projectID, folderIdentity: cloned.project.folder)
                return .completed(snapshot)
            } catch {
                return .completedUnregistered(error)
            }
        case .failed(let kind):
            await release(running.projectID)
            // « Supprime » n'est affirme que si le helper a CONFIRME le nettoyage ; sans confirmation (helper 1.0, flux perdu) : non confirme.
            return .failed(kind, cleanup: machine.failureCleanup ?? .notConfirmed)
        case .cancelled(let cleaned):
            if cleaned {
                await release(running.projectID)
            } else {
                // Le helper n'a pas confirme la suppression : on garde la trace (`failed`) plutot que de laisser croire a un nettoyage.
                try? await projects.markClone(running.projectID, state: .failed, keepPartialPath: true)
            }
            return .cancelled(cleaned: cleaned)
        case .interrupted, .idle, .preparing, .running, .cancelling:
            try? await projects.markClone(running.projectID, state: .interrupted, keepPartialPath: true)
            return .interrupted
        }
    }

    /// Retire la reservation (le projet n'existera pas). N'efface AUCUN dossier.
    private func release(_ projectID: UUID) async {
        _ = try? await projects.remove(projectID)
    }

    // MARK: Relancement : clonages interrompus

    /// A appeler au demarrage de l'application. Tout projet reste `cloning` devient `interrupted` (visible : « Clonage interrompu ») ;
    /// le helper est informe du clonage (`cancelClone`, seule voie du contrat) pour qu'il nettoie SON dossier partiel selon son propre
    /// journal et ses propres controles. Ce module ne supprime ni ne designe aucun chemin. Idempotent : un helper injoignable laisse la
    /// trace pour le prochain demarrage.
    @discardableResult
    public func recoverInterruptedClones() async throws(ProjectError) -> [CloneRecovery] {
        let pending = try await projects.pendingCloneRecoveries()
        var recoveries: [CloneRecovery] = []
        for item in pending where item.projectID != current?.projectID {
            if item.wasCloning {
                try await projects.markClone(item.projectID, state: .interrupted, keepPartialPath: true)
            }
            guard let cloneID = item.partialPath.flatMap(Self.cloneID(fromPartialPath:)) else {
                try await projects.markClone(item.projectID, state: .interrupted, keepPartialPath: false)
                recoveries.append(CloneRecovery(projectID: item.projectID, name: item.name, cleanup: .nothingToSignal))
                continue
            }
            let status: CloneCleanupStatus
            do throws(HelperError) {
                try await helper.cancelClone(cloneID)
                status = .signaled
            } catch {
                switch error {
                case .unknownClone: status = .helperHasNoRecord
                default: status = .helperUnavailable
                }
            }
            if status != .helperUnavailable {
                try await projects.markClone(item.projectID, state: .interrupted, keepPartialPath: false)
            }
            log.log(.info, "reprise clonage projet=\(item.projectID.uuidString) signal=\(status)")
            recoveries.append(CloneRecovery(projectID: item.projectID, name: item.name, cleanup: status))
        }
        return recoveries
    }

    // MARK: Aides

    private func requireGit() async throws(CloneStartError) {
        let availability: GitAvailability
        do throws(HelperError) { availability = try await helper.gitAvailability() } catch { throw .from(error) }
        guard availability == .available else { throw .commandLineToolsMissing }
    }

    /// `storedToken` : un jeton doit EXISTER maintenant (sinon refus immediat). Requete d'attributs seule : la valeur n'est PAS lue ici
    /// (F-37) ; elle ne l'est que pour la seconde tentative, apres un echec `notFoundOrPrivate`. Erreur du Trousseau = `tokenUnreadable`.
    private func requireStoredTokenIfRequested(_ access: CloneAccess) async throws(CloneStartError) {
        guard access == .storedToken else { return }
        let exists: Bool
        do throws(GitHubAccountError) { exists = try await github.storedTokenExists() } catch { throw .tokenUnreadable }
        guard exists else { throw .tokenRequired }
    }

    private struct Destination {
        let folderName: FolderName
        let path: String
        let partialPath: String
    }

    private static func destination(for request: CloneStartRequest, cloneID: CloneID) throws(CloneStartError) -> Destination {
        guard let folderName = request.folderName ?? FolderName(request.repository.name) else { throw .invalidDestination }
        return Destination(
            folderName: folderName,
            path: join(request.parent.path, folderName.rawValue),
            partialPath: join(request.parent.path, partialFolderName(for: cloneID)))
    }

    /// Nom du dossier partiel cree par le helper (architecture §4.3) : `.hub-partial-<cloneID>`.
    static func partialFolderName(for id: CloneID) -> String { ".hub-partial-" + id.rawValue.uuidString }

    static func cloneID(fromPartialPath path: String) -> CloneID? {
        let last = path.split(separator: "/").last.map(String.init) ?? path
        let prefix = ".hub-partial-"
        guard last.hasPrefix(prefix), let uuid = UUID(uuidString: String(last.dropFirst(prefix.count))) else { return nil }
        return CloneID(rawValue: uuid)
    }

    private static func join(_ parent: String, _ name: String) -> String {
        parent.hasSuffix("/") ? parent + name : parent + "/" + name
    }

    /// Libelle abrege (`~/Developer/depot`) : le chemin complet n'est jamais affiche par defaut.
    static func label(for path: String, home: String) -> String {
        guard !home.isEmpty, home != "/", path == home || path.hasPrefix(home + "/") else { return path }
        return "~" + path.dropFirst(home.count)
    }

    /// Libelle abrege d'un chemin pour l'AFFICHAGE (`~/Developer`), calcule sur le vrai dossier personnel. L'interface n'abrege jamais elle-meme.
    public static func abbreviatedLabel(for path: String) -> String { label(for: path, home: userHomeDirectory()) }

    /// Dossier personnel REEL de l'utilisateur (`NSHomeDirectory()` donnerait le conteneur d'une app sandboxee).
    public static func userHomeDirectory() -> String {
        if let entry = getpwuid(getuid()), let dir = entry.pointee.pw_dir { return String(cString: dir) }
        return NSHomeDirectory()
    }

    private static func code(of result: CloneResult) -> String {
        switch result {
        case .completed: "completed"
        case .completedUnregistered: "completedUnregistered"
        case .failed(let kind, let cleanup): "failed.\(kind).cleanup=\(cleanup)"
        case .cancelled(let cleaned): "cancelled.cleaned=\(cleaned)"
        case .interrupted: "interrupted"
        }
    }
}
