import Foundation
import HubShared

/// Etat du service d'assistance (helper), tel que l'interface doit le presenter. Aucune valeur associee : jamais de chemin ni de texte brut.
public enum ProjectServiceStatus: Sendable, Hashable {
    /// Le service repond et les Outils en ligne de commande d'Apple sont presents.
    case available
    /// Le service repond mais `git` est absent : cloner est impossible, ajouter un dossier existant reste possible.
    case commandLineToolsMissing
    /// Aucun service dans cette version (`UnavailableProjectHelper`, avant l'adaptateur XPC du lot 4a-3).
    case notInstalled
    /// Connexion perdue, client non autorise : le service existe mais ne repond pas.
    case unreachable
    /// Version de protocole incompatible (mise a jour pendant que l'app etait ouverte).
    case incompatible
}

/// Dossier inspecte par le helper : le depot d'origine et l'identite sont calcules PAR LE HELPER (jamais declares par l'app).
public struct FolderInspection: Sendable, Hashable {
    public let path: String
    /// Libelle abrege (`~/...`) ; le chemin complet n'est jamais affiche par defaut.
    public let label: String
    public let repository: RepositoryReference
    public let identity: FolderIdentity
}

public enum ProjectFolderError: Error, Sendable, Hashable {
    case serviceNotInstalled, serviceUnreachable, serviceIncompatible
    /// Chemin non conforme au contrat (`ProjectLocation`).
    case invalidFolder
    /// Le helper refuse ce dossier (dossier sensible `PathPolicy`, introuvable, illisible) : « Ce dossier ne peut pas etre ajoute » (PJ-12).
    case folderRefused
    /// Le dossier ne contient pas de depot Git (ou son origine n'est pas lisible).
    case notAGitRepository
    /// Relocalisation : le dossier contient un autre depot.
    case differentRepository(RepositoryReference)
    case project(ProjectError)

    static func from(_ error: HelperError) -> ProjectFolderError {
        switch error {
        case .unavailable: .serviceNotInstalled
        case .connectionLost, .unauthorizedClient: .serviceUnreachable
        case .incompatibleProtocol: .serviceIncompatible
        default: .folderRefused
        }
    }
}

/// Ajout d'un dossier existant, relocalisation et verification de l'etat du dossier, via le helper (contrat `HubShared`).
/// Les refus (pas de depot Git, autre depot, doublon, dossier refuse) sont decides ICI et par le helper, jamais par l'interface.
///
/// [ECART DE CONTRAT, a trancher au lot 4a-3] `ProjectHelper` n'a pas de methode « inspecter / verifier un dossier » (`inspectFolder` est
/// reserve a 4b) : l'inspection et la verification reutilisent `registerProject` sur un chemin DEJA choisi par l'utilisateur (idempotent
/// cote helper pour une meme identite de dossier). `registerProject` n'est donc jamais appele avec un chemin que l'utilisateur n'a pas choisi
/// (panneau systeme, ou chemin enregistre a l'ajout du projet).
public actor ProjectFolderService {
    private let helper: any ProjectHelper
    private let projects: ProjectService
    private let homeDirectory: String

    package init(helper: any ProjectHelper, projects: ProjectService, homeDirectory: String = CloneService.userHomeDirectory()) {
        self.helper = helper
        self.projects = projects
        self.homeDirectory = homeDirectory
    }

    // MARK: Etat du service

    public func status() async -> ProjectServiceStatus {
        do throws(HelperError) { _ = try await helper.handshake(app: .current) } catch {
            switch error {
            case .unavailable: return .notInstalled
            case .incompatibleProtocol: return .incompatible
            default: return .unreachable
            }
        }
        do throws(HelperError) {
            return try await helper.gitAvailability() == .available ? .available : .commandLineToolsMissing
        } catch {
            if case .incompatibleProtocol = error { return .incompatible }
            if case .unavailable = error { return .notInstalled }
            return .unreachable
        }
    }

    // MARK: Ajout d'un dossier existant

    /// Inspecte un dossier choisi par l'utilisateur. Refuse : pas de depot Git, doublon de depot ou de dossier.
    public func inspect(path: String) async throws(ProjectFolderError) -> FolderInspection {
        let registered = try await register(path: path)
        guard let repository = registered.repository else { throw .notAGitRepository }
        let all: [ProjectSummary]
        do throws(ProjectError) { all = try await projects.projects() } catch { throw .project(error) }
        if let same = all.first(where: { $0.project.repoKey == repository.repoKey }) {
            throw .project(.duplicateRepository(existingID: same.project.id, existingName: same.project.name))
        }
        if let same = all.first(where: { $0.project.folderPath == path }) {
            throw .project(.duplicateFolder(existingID: same.project.id, existingName: same.project.name))
        }
        return FolderInspection(path: path, label: CloneService.label(for: path, home: homeDirectory), repository: repository, identity: registered.folder)
    }

    /// Ajoute le projet (nom vide = nom du depot ; 1 a 60 caracteres).
    public func add(_ inspection: FolderInspection, name: String?) async throws(ProjectFolderError) -> ProjectSnapshot {
        do throws(ProjectError) {
            return try await projects.add(
                repository: inspection.repository, name: name, folderPath: inspection.path, folderLabel: inspection.label,
                folderIdentity: inspection.identity, createdByHub: false)
        } catch { throw .project(error) }
    }

    // MARK: Relocalisation et verification

    /// Pointe le projet vers un autre dossier du MEME depot d'origine (jamais vers un autre depot).
    public func relocate(projectID: UUID, to path: String) async throws(ProjectFolderError) -> ProjectSnapshot {
        let current: ProjectSnapshot
        do throws(ProjectError) {
            guard let found = try await projects.project(id: projectID) else { throw ProjectError.projectNotFound }
            current = found
        } catch { throw .project(error) }
        let registered = try await register(path: path)
        guard let repository = registered.repository else { throw .notAGitRepository }
        guard repository.repoKey == current.repoKey else { throw .differentRepository(repository) }
        do throws(ProjectError) {
            return try await projects.relocate(
                projectID, folderPath: path, folderLabel: CloneService.label(for: path, home: homeDirectory), folderIdentity: registered.folder)
        } catch { throw .project(error) }
    }

    /// Recalcule l'etat du dossier enregistre (lancement, selection, retour au premier plan, « Verifier a nouveau ») et le memorise.
    /// Un service injoignable ne change RIEN (on ne declare pas « introuvable » faute de reponse).
    @discardableResult
    public func recheck(projectID: UUID) async throws(ProjectFolderError) -> ProjectFolderState {
        let current: ProjectSnapshot
        do throws(ProjectError) {
            guard let found = try await projects.project(id: projectID) else { throw ProjectError.projectNotFound }
            current = found
        } catch { throw .project(error) }
        let state: ProjectFolderState
        do {
            let registered = try await register(path: current.folderPath)
            // Identite differente = autre dossier au meme chemin (substitution) : non reconnu comme celui du projet.
            let same = current.folderIdentity.map { $0 == registered.folder } ?? true
            state = same ? .available : .missing
        } catch {
            switch error {
            case .serviceNotInstalled, .serviceUnreachable, .serviceIncompatible: throw error
            default: state = .missing
            }
        }
        do throws(ProjectError) { try await projects.setFolderState(projectID, state: state) } catch { throw .project(error) }
        return state
    }

    private func register(path: String) async throws(ProjectFolderError) -> RegisteredProject {
        guard let location = ProjectLocation(path: path) else { throw .invalidFolder }
        do throws(HelperError) {
            return try await helper.registerProject(ProjectRegistration(location: location))
        } catch { throw .from(error) }
    }
}
