import SwiftUI
import AppKit
import Observation
import HubCore
import HubShared

// MARK: - Services externes injectables (tests)

/// Choix d'un dossier par l'utilisateur (panneau systeme). Injectable : les tests n'ouvrent aucun panneau.
@MainActor
protocol FolderPicking {
    func chooseFolder(message: String, prompt: String, canCreate: Bool) async -> String?
}

/// `NSOpenPanel` (dossiers seulement). Exige `com.apple.security.files.user-selected.read-only` (spike S2) et RIEN d'autre :
/// l'app ne lit pas le dossier, elle ne transmet que son chemin au helper.
@MainActor
struct SystemFolderPicker: FolderPicking {
    func chooseFolder(message: String, prompt: String, canCreate: Bool) async -> String? {
        await withCheckedContinuation { continuation in
            let panel = NSOpenPanel()
            panel.canChooseDirectories = true
            panel.canChooseFiles = false
            panel.allowsMultipleSelection = false
            panel.canCreateDirectories = canCreate
            panel.message = message
            panel.prompt = prompt
            let finish: @MainActor (NSApplication.ModalResponse) -> Void = { response in
                continuation.resume(returning: response == .OK ? panel.url.map(Self.transmittedPath(for:)) : nil)
            }
            if let window = NSApp.keyWindow {
                panel.beginSheetModal(for: window) { response in MainActor.assumeIsolated { finish(response) } }
            } else {
                panel.begin { response in MainActor.assumeIsolated { finish(response) } }
            }
        }
    }

    /// Chemin transmis au helper pour un dossier choisi. Pour un dossier, `path(percentEncoded: false)` garde le « / » final, que le
    /// helper refuse (chemin non canonique) : on l'enleve ici, hors racine, et RIEN d'autre (ni normalisation Unicode, ni resolution
    /// de liens symboliques). La validation reste chez le helper.
    nonisolated static func transmittedPath(for url: URL) -> String {
        var scalars = url.path(percentEncoded: false).unicodeScalars
        while scalars.count > 1, scalars.last == "/" { scalars.removeLast() }
        return String(scalars)
    }
}

// MARK: - Types de presentation

enum ProjectsSheet: String, Identifiable, Equatable {
    case clone, addFolder
    var id: String { rawValue }
}

/// Saisie de la feuille « Cloner un depot ». L'adresse peut contenir un secret (jeton colle par erreur) : elle n'est ni journalisee,
/// ni persistee, ni lue par VoiceOver dans un message d'erreur ; `RepositoryReference` refuse les identifiants integres.
struct CloneForm: Equatable {
    enum URLValidation: Equatable {
        case empty
        case valid(RepositoryReference)
        case invalid(String)
    }

    /// Echec au demarrage affiche DANS la feuille (la feuille ne se ferme qu'une fois le clonage accepte).
    enum StartProblem: Equatable {
        case duplicate(ExistingProject, isFolder: Bool)
        case destination(String)
        case token
        case service
    }

    var urlText = "" { didSet { if urlText != oldValue { urlRevision += 1 } } }
    /// Compte les changements de l'adresse. Presentation : aucune copie de la saisie, qui peut contenir un secret.
    private(set) var urlRevision = 0
    /// `urlRevision` au dernier envoi : une erreur issue de cet envoi ne met le champ en erreur que tant que l'adresse n'a pas change.
    var submittedURLRevision: Int?
    /// Envois tentes depuis l'ouverture de la feuille.
    var submitCount = 0
    var parentPath: String?
    var parentLabel: String?
    var name = ""
    var nameEdited = false
    var submitAttempted = false
    var isStarting = false
    var startProblem: StartProblem?
    var nameProblem: String?

    /// Analyse de l'adresse par `RepositoryReference.parse` (HubShared) : l'interface affiche le resultat, elle ne le decide pas.
    var urlValidation: URLValidation {
        let trimmed = urlText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return .empty }
        do { return .valid(try RepositoryReference.parse(trimmed)) } catch {
            return .invalid(error.errorDescription ?? String(localized: "Cette adresse de dépôt n’est pas valide."))
        }
    }

    /// Nom du projet : pre-rempli avec le nom du depot tant que l'utilisateur ne l'a pas modifie (regle `ProjectRules.defaultName`).
    var effectiveName: String {
        if nameEdited { return name }
        if case .valid(let repository) = urlValidation { return ProjectRules.defaultName(for: repository) }
        return ""
    }

    /// Validation du nom par les regles du cœur (`ProjectRules.normalize`) ; vide = nom du depot (pas d'erreur).
    var nameValidation: String? {
        guard nameEdited, !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        do { _ = try ProjectRules.normalize(name: name); return nil } catch { return error.errorDescription }
    }
}

enum AddFolderState: Equatable {
    case ready(FolderInspection)
    case refused(FolderRefusal)
}

/// Acces GitHub avec lequel un clonage a ete lance : de quoi ne rien affirmer, plus tard, sur un jeton qui n'a pas servi.
/// Un drapeau et un compteur : jamais de valeur ni d'extrait de jeton.
struct CloneCredentialContext: Equatable {
    /// Clonage demande avec le jeton enregistre (`CloneAccess.storedToken`).
    var usedStoredToken = false
    /// `ProjectsModel.gitHubTokenRevision` au lancement.
    var tokenRevision = 0
}

/// Demande d'ouverture des Reglages posee par UN echec : `id` distingue deux echecs identiques successifs.
struct GitHubSettingsRequest: Equatable {
    let id = UUID()
    let redirect: GitHubSettingsRedirect
}

/// Clonage en cours (un seul a la fois).
struct CloneRun: Equatable {
    var projectID: UUID?
    var repository: RepositoryReference
    var name: String
    var parentPath: String
    var parentLabel: String
    var folderName: String
    var progress: CloneProgress?
    var isCancelling = false
    var credential = CloneCredentialContext()
    /// Ligne `interrupted` / `failed` que ce clonage reprend (`CloneStartRequest.restarting`).
    var restarting: UUID?
}

/// Essai de clonage termine sans projet (la reservation est retiree par le cœur) : ligne locale « Echec / Clonage annule » + carte.
struct CloneAttempt: Identifiable, Equatable {
    let id = UUID()
    var repository: RepositoryReference
    var name: String
    var parentPath: String
    var parentLabel: String
    var folderName: String
    var problem: CloneProblem
    var credential = CloneCredentialContext()
    /// Projet que la relance doit reprendre, s'il existe encore (« Recommencer » refuse au demarrage).
    var restarting: UUID?

    var context: CloneProblemContext {
        CloneProblemContext(repository: "\(repository.owner)/\(repository.name)", folderName: folderName, parentLabel: parentLabel,
                            hasAccount: credential.usedStoredToken)
    }
}

struct ReadyToast: Equatable, Identifiable {
    let projectID: UUID
    let name: String
    var id: UUID { projectID }
}

/// Resultat d'une relocalisation, affiche dans le bandeau « Dossier introuvable ».
enum RelocationNotice: Equatable {
    case refused(FolderRefusal)
    case succeeded(label: String)
}

// MARK: - Modele

/// Etat de presentation de la section Projets. AUCUNE regle metier : doublons, validation du nom, depot « Git », « meme depot » a la
/// relocalisation, etat du dossier, etapes et causes d'echec sont decides par HubCore / le helper ; ce type orchestre et memorise
/// l'etat transitoire d'affichage (feuilles, selection, essai de clonage, focus).
@MainActor
@Observable
final class ProjectsModel {
    private let services: HubCoreServices
    private let defaults: UserDefaults
    private static let selectionKey = "hub.selectedProject"

    /// Panneau de dossier et Finder : injectables.
    var folderPicker: any FolderPicking = SystemFolderPicker()
    var revealInFinder: (String) -> Void = { path in
        NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: path)])
    }
    var copyToPasteboard: (String) -> Void = { text in
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }
    var openTerminal: () -> Void = {
        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.Terminal") {
            NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
        }
    }
    /// App masquee (⌘H) : ouvrir les Reglages la reafficherait. Injectable : les tests ne masquent rien.
    var isAppHidden: () -> Bool = { NSApplication.shared.isHidden }
    /// App au premier plan : sinon la fenetre Reglages passerait devant ce que l'utilisateur fait ailleurs. Injectable.
    var isAppActive: () -> Bool = { NSApplication.shared.isActive }
    /// Fenetre qui recoit le clavier. Injectable.
    var keyWindow: () -> NSWindow? = { NSApplication.shared.keyWindow }
    /// Fenetre principale : celle de la vue qui redirige, signalee par elle.
    @ObservationIgnored weak var mainWindow: NSWindow?

    // Liste (cache local d'abord)
    private(set) var allProjects: [ProjectSummary] = []
    private(set) var summaries: [ProjectSummary] = []
    private(set) var hasLoaded = false
    var searchText = "" { didSet { if searchText != oldValue { searchChanged() } } }
    private(set) var searchFocusTick = 0
    private var searchTask: Task<Void, Never>?

    // Selection
    private(set) var selectedID: UUID?
    private(set) var projectConversations: [ConversationSummary] = []
    private(set) var assignments: [UUID: UUID] = [:]

    // Service d'assistance, compte GitHub
    private(set) var service: ProjectServiceStatus?
    private(set) var hasGitHubAccount = false
    /// Jetons enregistres depuis le lancement (`noteGitHubTokenSaved`) : un compte, aucune valeur.
    private(set) var gitHubTokenRevision = 0
    /// Redirection vers Reglages > GitHub que la vue presente (`redirectsToGitHubSettings`) prend aussitot : jamais mise de cote.
    private(set) var gitHubSettingsRequest: GitHubSettingsRequest?
    /// La vue qui redirige est a l'ecran (fenetre principale ouverte). Sans elle, aucune demande n'est posee.
    private(set) var hasRedirectView = false

    // Clonage
    private(set) var cloneRun: CloneRun?
    private(set) var attempt: CloneAttempt?
    private var projectProblems: [UUID: (problem: CloneProblem, credential: CloneCredentialContext)] = [:]
    var form = CloneForm()
    private(set) var urlFocusTick = 0
    var readyToast: ReadyToast?
    private var cloneTask: Task<Void, Never>?
    /// Tache qui itere le flux du clonage en cours jusqu'a son issue (`finish`).
    private var cloneConsumer: Task<Void, Never>?
    /// Derniere operation sur un dossier (relocalisation, verification) ; voir `waitForFolderWork`.
    private var folderTask: Task<Void, Never>?
    /// Nombre d'appels a `CloneService.start` (verifie par les tests : double action = une action).
    private(set) var startCallCount = 0
    private(set) var isRestarting = false

    // Feuilles et dialogues
    var sheet: ProjectsSheet?
    private(set) var addState: AddFolderState?
    var addName = "" { didSet { if addName != oldValue { addNameEdited = true } } }
    private(set) var isAdding = false
    private(set) var addNameProblem: String? {
        didSet {
            addNameEdited = false
            if addNameProblem != nil { addNameReports += 1 }
        }
    }
    /// Presentation (charte C7) : saisie modifiee depuis le refus, et nombre de refus signales (meme identiques).
    private(set) var addNameEdited = false
    private(set) var addNameReports = 0
    /// Messages qui mettent le champ en erreur ; le message affiche sous le champ reste `addNameProblem`.
    var addNameFieldErrors: [String] { addNameEdited ? [] : [addNameProblem].compactMap { $0 } }
    var pendingRemoval: RemovalRequest?
    var isConfirmingQuit = false
    /// Conversation pour laquelle la feuille « Rattacher a un projet » est ouverte (menu Conversation, « Choisir un autre projet… »).
    var pickerConversationID: UUID?
    var alertMessage: String?

    // Detail
    var isRenaming = false
    var renameText = "" { didSet { if renameText != oldValue { renameEdited = true } } }
    private(set) var renameProblem: String? {
        didSet {
            renameEdited = false
            if renameProblem != nil { renameReports += 1 }
        }
    }
    /// Comme pour `addName` : presentation seule.
    private(set) var renameEdited = false
    private(set) var renameReports = 0
    var renameFieldErrors: [String] { renameEdited ? [] : [renameProblem].compactMap { $0 } }
    private(set) var relocationNotice: RelocationNotice?
    private(set) var isWorkingOnFolder = false
    /// Message ponctuel (jamais conserve) : « Le projet « X » a ete retire… » pour la conversation ouverte du Chat (31 D).
    private(set) var removedProjectNotice: (conversationIDs: Set<UUID>, text: String)?

    // Liaisons posees par AppState
    var isSectionActive: @MainActor () -> Bool = { false }
    var openChat: @MainActor (UUID) async -> Void = { _ in }
    var openProjectsSection: @MainActor () -> Void = {}
    var canCreateConversation: @MainActor () -> Bool = { false }
    var currentChatSelection: @MainActor () -> UUID? = { nil }

    struct RemovalRequest: Identifiable, Equatable {
        let id: UUID
        let name: String
        let folderLabel: String
        let folderMissing: Bool
        let conversations: Int
    }

    init(services: HubCoreServices, defaults: UserDefaults = .standard) {
        self.services = services
        self.defaults = defaults
    }

    // MARK: Demarrage et rafraichissement

    /// Au lancement : reprise des clonages interrompus, etat du service, liste locale, selection restauree, verification des dossiers.
    func start() async {
        _ = try? await services.cloneService.recoverInterruptedClones()
        await refreshService()
        await reload()
        let saved = defaults.string(forKey: Self.selectionKey).flatMap(UUID.init(uuidString:))
        // Projet restaure s'il existe encore, sinon le premier de la liste, sinon etat vide.
        await select(allProjects.first(where: { $0.id == saved })?.id ?? allProjects.first?.id, announceChange: false)
        await recheckAll()
    }

    func refreshService() async {
        service = await services.projectFolders.status()
        hasGitHubAccount = await services.githubAccount.hasStoredToken()
    }

    func reload() async {
        do {
            allProjects = try await services.projects.projects()
            let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
            summaries = query.isEmpty ? allProjects : try await services.projects.projects(matching: query)
            assignments = try await services.projects.assignments()
        } catch {
            alertMessage = error.localizedDescription
        }
        hasLoaded = true
        if let selectedID, attempt?.id != selectedID, !allProjects.contains(where: { $0.id == selectedID }) {
            self.selectedID = nil
            projectConversations = []
        }
    }

    func refreshAssignments() async {
        assignments = (try? await services.projects.assignments()) ?? assignments
        await refreshConversations()
    }

    private func searchChanged() {
        searchTask?.cancel()
        searchTask = Task {
            try? await Task.sleep(for: .milliseconds(150))
            guard !Task.isCancelled else { return }
            await reload()
            if !searchText.isEmpty { announce(String(localized: "Résultats de recherche, \(summaries.count) projets")) }
        }
    }

    func focusSearch() { searchFocusTick += 1 }

    /// Verification de tous les dossiers (lancement, retour au premier plan). Un service muet ne change rien.
    func recheckAll() async {
        for summary in allProjects where summary.project.cloneState == .ready {
            _ = try? await services.projectFolders.recheck(projectID: summary.id)
        }
        await reload()
    }

    // MARK: Selection

    var selectedSummary: ProjectSummary? { allProjects.first { $0.id == selectedID } }

    enum Detail { case none, project(ProjectSummary), attempt(CloneAttempt) }

    var detail: Detail {
        if let attempt, selectedID == attempt.id { return .attempt(attempt) }
        if let summary = selectedSummary { return .project(summary) }
        return .none
    }

    func select(_ id: UUID?, announceChange: Bool = true) async {
        guard id != selectedID || !hasLoaded else { return }
        selectedID = id
        isRenaming = false
        relocationNotice = nil
        if let id, attempt?.id != id { defaults.set(id.uuidString, forKey: Self.selectionKey) }
        if id == nil { defaults.removeObject(forKey: Self.selectionKey) }
        await refreshConversations()
        if let id, attempt?.id != id, selectedSummary?.project.cloneState == .ready {
            _ = try? await services.projectFolders.recheck(projectID: id)     // « a la selection du projet »
            await reload()
        }
    }

    func selectAdjacent(_ offset: Int) {
        guard !summaries.isEmpty else { return }
        let index = summaries.firstIndex { $0.id == selectedID } ?? (offset > 0 ? -1 : summaries.count)
        let target = summaries[max(0, min(summaries.count - 1, index + offset))]
        Task { await select(target.id) }
    }

    private func refreshConversations() async {
        guard let id = selectedID, selectedSummary != nil else { projectConversations = []; return }
        let ids = Set((try? await services.projects.conversationIDs(in: id)) ?? [])
        let all = (try? await services.chat.conversations()) ?? []
        guard selectedID == id else { return }
        projectConversations = all.filter { ids.contains($0.id) }
    }

    /// Apres un retrait de l'app, un changement de selection dans le Chat efface le message ponctuel.
    func chatSelectionChanged(to id: UUID?) {
        if let notice = removedProjectNotice, id.map({ !notice.conversationIDs.contains($0) }) ?? true { removedProjectNotice = nil }
    }

    // MARK: Etiquettes de projet (Chat)

    func tag(forConversation id: UUID) -> ProjectTag? {
        guard let projectID = assignments[id], let summary = allProjects.first(where: { $0.id == projectID }) else { return nil }
        return ProjectTag(projectID: projectID, name: summary.project.name, folderMissing: summary.project.folderState == .missing)
    }

    /// Les 8 projets les plus recemment utilises (sous-menu de rattachement) ; prets seulement.
    var recentProjects: [ProjectSummary] {
        Array(allProjects.filter { $0.project.cloneState == .ready }.sorted { $0.project.updatedAt > $1.project.updatedAt }.prefix(8))
    }

    var hasMoreProjectsThanRecent: Bool { allProjects.filter { $0.project.cloneState == .ready }.count > 8 }

    func attach(conversation: UUID, to project: ProjectSummary) {
        Task {
            do {
                try await services.projects.attach(conversation: conversation, to: project.id)
                await refreshAssignments()
                announce(String(localized: "Conversation rattachée au projet \(project.project.name)"))
            } catch { alertMessage = error.localizedDescription }
        }
    }

    func detach(conversation: UUID) {
        Task {
            do {
                try await services.projects.detach(conversation: conversation)
                await refreshAssignments()
                announce(String(localized: "Conversation détachée du projet"))
            } catch { alertMessage = error.localizedDescription }
        }
    }

    /// Selectionne le projet puis agit (menus contextuels, actions du rotor VoiceOver).
    func perform(on id: UUID, _ action: @escaping @MainActor (ProjectsModel) -> Void) {
        Task {
            await select(id)
            action(self)
        }
    }

    // MARK: Disponibilite des actions (menus, boutons)

    var isCloneBusy: Bool { cloneRun != nil || form.isStarting || isRestarting }
    private var serviceAllowsAdding: Bool { service == .available || service == .commandLineToolsMissing }
    /// Cloner : le service doit repondre ; « outils manquants » ouvre quand meme la feuille (variante H, instructions).
    var canClone: Bool { !isCloneBusy && serviceAllowsAdding }
    var canAddFolder: Bool { !isCloneBusy && !isAdding && serviceAllowsAdding }
    var canCancelClone: Bool { cloneRun != nil && cloneRun?.isCancelling == false }
    var hasSelectedProject: Bool { selectedSummary != nil }
    var selectedProjectIsReady: Bool { selectedSummary?.project.cloneState == .ready }
    var selectedFolderAvailable: Bool { selectedSummary.map { $0.project.cloneState == .ready && $0.project.folderState == .available } ?? false }
    var canStartConversationInProject: Bool { selectedProjectIsReady && canCreateConversation() }

    /// Raison de l'indisponibilite de « + », ⇧⌘O et ⌘O (lue par VoiceOver).
    var addUnavailableReason: String? {
        if isCloneBusy { return String(localized: "Indisponible pendant un clonage") }
        switch service {
        case .notInstalled: return String(localized: "Le service d’assistance n’est pas disponible dans cette version")
        case .unreachable: return String(localized: "Service d’assistance injoignable")
        case .incompatible: return String(localized: "Mise à jour requise : relancez Luina Harness")
        case .none: return String(localized: "Vérification du service d’assistance en cours")
        case .available, .commandLineToolsMissing: return nil
        }
    }

    // MARK: Clonage : feuille

    func presentClone() async {
        guard canClone else { return }
        await refreshService()
        guard canClone else { return }
        form = CloneForm()
        sheet = .clone
    }

    func chooseDestination() async {
        let picked = await folderPicker.chooseFolder(
            message: String(localized: "Choisissez le dossier dans lequel le dépôt sera copié."),
            prompt: String(localized: "Choisir"), canCreate: true)
        guard let picked else { return }
        form.parentPath = picked
        form.parentLabel = CloneService.abbreviatedLabel(for: picked)
        form.startProblem = nil
    }

    func closeCloneSheet() {
        guard !form.isStarting else { return }
        sheet = nil
    }

    /// « Cloner » : une seule action meme en cas de double clic / de ⇧⌘O repete (`form.isStarting` est pose AVANT tout `await`).
    func submitClone() {
        guard !form.isStarting, cloneRun == nil, !isRestarting else { return }
        form.submitAttempted = true
        form.submittedURLRevision = form.urlRevision
        form.submitCount += 1
        form.startProblem = nil
        guard case .valid(let repository) = form.urlValidation else { urlFocusTick += 1; return }
        guard form.nameValidation == nil else { return }
        guard let parentPath = form.parentPath else {
            form.startProblem = .destination(String(localized: "Choisissez un dossier de destination."))
            return
        }
        form.isStarting = true
        let name = form.effectiveName.trimmingCharacters(in: .whitespacesAndNewlines)
        cloneTask = Task { await begin(repository: repository, parentPath: parentPath, name: name, fromSheet: true) }
    }

    /// Demarre le clonage et garde la tache d'iteration du flux vivante : abandonner le flux sans l'iterer ANNULE le clonage.
    private func begin(repository: RepositoryReference, parentPath: String, name: String, fromSheet: Bool, restarting: UUID? = nil) async {
        defer { if fromSheet { form.isStarting = false } }
        guard let location = ProjectLocation(path: parentPath) else {
            form.startProblem = .destination(CloneStartError.invalidDestination.errorDescription ?? "")
            return
        }
        startCallCount += 1
        let access: CloneAccess = hasGitHubAccount ? .storedToken : .anonymous
        let credential = CloneCredentialContext(usedStoredToken: access == .storedToken, tokenRevision: gitHubTokenRevision)
        let request = CloneStartRequest(
            repository: repository, parent: location, folderName: nil, projectName: name.isEmpty ? nil : name,
            access: access, restarting: restarting)
        let parentLabel = CloneService.abbreviatedLabel(for: parentPath)
        let run = CloneRun(
            projectID: nil, repository: repository, name: name.isEmpty ? ProjectRules.defaultName(for: repository) : name,
            parentPath: parentPath, parentLabel: parentLabel, folderName: repository.name,
            credential: credential, restarting: restarting)
        do {
            let stream = try await services.cloneService.start(request)
            sheet = nil
            form = CloneForm()
            attempt = nil
            cloneRun = run
            // La relance a demarre : la carte de l'ancien echec n'a plus lieu d'etre (la ligne, elle, a ete reprise, pas recreee).
            if let restarting { projectProblems[restarting] = nil }
            await reload()
            let cloning = allProjects.first { $0.project.cloneState == .cloning && $0.project.repoKey == repository.repoKey }
            cloneRun?.projectID = cloning?.id
            if let id = cloning?.id { await select(id) }
            announce(String(localized: "Clonage de \(run.name) commencé"))
            // Garde l'iteration vivante tant que le clonage est actif (la feuille peut etre fermee, l'app utilisee ailleurs).
            cloneConsumer = Task { await consume(stream) }
        } catch {
            handleStartError(error, run: run)
        }
    }

    /// Attend que la demande de clonage en cours soit entierement traitee : demarrage fini ET issue du clonage presentee (etat, carte,
    /// annonce, liste rechargee). Synchronisation DETERMINISTE (sur les taches, sans delai ni sondage) pour les tests et l'accessibilite :
    /// l'etat de la base peut etre visible avant que la presentation de l'issue soit complete.
    func waitForCloneSettlement() async {
        await cloneTask?.value
        await cloneConsumer?.value
    }

    /// Interne (et non prive) : les tests couvrent chaque `CloneStartError`.
    func handleStartError(_ error: CloneStartError, run: CloneRun) {
        // Demarrage refuse depuis la feuille : l'erreur reste DANS la feuille. Depuis « Reessayer » / « Recommencer » (pas de feuille),
        // elle devient un essai local avec sa carte : l'utilisateur ne perd jamais l'information.
        let inSheet = sheet == .clone
        switch error {
        case .busy, .cancelled:
            break
        case .commandLineToolsMissing:
            service = .commandLineToolsMissing
            if !inSheet { showAttempt(run, .toolsMissing) }
        case .helperUnreachable:
            service = .unreachable
            if inSheet { form.startProblem = .service } else { showAttempt(run, .serviceUnavailable(.unreachable)) }
        case .tokenRequired, .tokenUnreadable:
            if inSheet { form.startProblem = .token } else { showAttempt(run, .tokenUnavailable) }
            redirectAfterStartError(.tokenUnavailable, run: run)
        case .invalidDestination:
            if inSheet { form.startProblem = .destination(error.errorDescription ?? "") } else { alertMessage = error.errorDescription }
        case .project(let projectError):
            guard inSheet else { alertMessage = projectError.errorDescription; return }
            switch projectError {
            case .duplicateRepository(let id, let name): form.startProblem = .duplicate(ExistingProject(id: id, name: name), isFolder: false)
            case .duplicateFolder(let id, let name): form.startProblem = .duplicate(ExistingProject(id: id, name: name), isFolder: true)
            case .nameEmpty, .nameTooLong, .nameContainsControlCharacters: form.nameProblem = projectError.errorDescription
            default: form.startProblem = .destination(projectError.errorDescription ?? "")
            }
        case .failed(let kind):
            sheet = nil
            showAttempt(run, .failed(kind))
            redirectAfterStartError(.failed(kind), run: run)
        }
    }

    // MARK: Redirection vers Reglages > GitHub

    /// Appelee UNIQUEMENT quand un echec vient de se produire (jamais au lancement, a la reprise, ni a la selection d'une carte) : une
    /// demande par echec, seulement si la cause tient a l'acces GitHub, si l'utilisateur est toujours dans la section Projets, l'app au
    /// premier plan et non masquee, et le clavier dans la fenetre principale (ou une de ses feuilles). Sinon la demande est
    /// abandonnee, jamais differee : la carte d'echec reste.
    /// - Parameter credential: acces avec lequel CE clonage a ete lance. Jeton enregistre depuis, ou present sans avoir servi : rien a
    ///   ajouter ni a verifier (la carte propose de reessayer), aucune redirection.
    private func requestGitHubSettings(after problem: CloneProblem, credential: CloneCredentialContext) -> GitHubSettingsRedirect? {
        guard hasRedirectView, !isAppHidden(), isAppActive(), isMainWindowKey, isSectionActive(),
              credential.tokenRevision == gitHubTokenRevision, credential.usedStoredToken || !hasGitHubAccount,
              let redirect = GitHubSettingsRedirect(problem: problem, hasStoredToken: hasGitHubAccount) else { return nil }
        gitHubSettingsRequest = GitHubSettingsRequest(redirect: redirect)
        return redirect
    }

    /// La fenetre qui recoit le clavier est la principale, ou une feuille attachee a elle (la feuille de clonage comprise). Reglages,
    /// autre fenetre, popover ou aucune fenetre : non.
    private var isMainWindowKey: Bool {
        guard let mainWindow else { return false }
        var window = keyWindow()
        while let current = window {
            if current === mainWindow { return true }
            window = current.sheetParent
        }
        return false
    }

    /// La vue qui redirige apparait ou disparait. Une demande non prise est abandonnee dans les deux cas : rien n'est rejoue.
    func redirectViewPresenceChanged(_ isPresent: Bool) {
        hasRedirectView = isPresent
        gitHubSettingsRequest = nil
    }

    /// Refus au demarrage : la carte n'est pas annoncee d'elle-meme, on dit le titre et ce qui s'ouvre.
    private func redirectAfterStartError(_ problem: CloneProblem, run: CloneRun) {
        guard let redirect = requestGitHubSettings(after: problem, credential: run.credential) else { return }
        let title = CloneProblemMessages.content(for: problem, context: problemContext(for: run)).title
        announce("\(title). \(redirect.spokenNotice)")
    }

    /// La vue prend la demande : elle n'est servie qu'une fois.
    func takeGitHubSettingsRedirect() -> GitHubSettingsRedirect? {
        defer { gitHubSettingsRequest = nil }
        return gitHubSettingsRequest?.redirect
    }

    /// Un jeton vient d'etre enregistre (le fait seul). Les echecs anterieurs ne l'ont pas essaye : leurs cartes proposent de relancer,
    /// et le refus affiche dans la feuille n'a plus lieu d'etre. Le compte lui-meme est relu par `refreshService`.
    func noteGitHubTokenSaved() {
        let sheetWaiting = sheet == .clone && form.startProblem == .token
        let waiting = sheetWaiting || attempt?.problem.concernsGitHubAccess == true
            || projectProblems.values.contains { $0.problem.concernsGitHubAccess }
        gitHubTokenRevision += 1
        if form.startProblem == .token { form.startProblem = nil }
        if waiting { announce(String(localized: "Jeton GitHub enregistré. Vous pouvez relancer le clonage.")) }
    }

    /// Affiche un essai local (carte a la place du detail) et le selectionne.
    private func showAttempt(_ run: CloneRun, _ problem: CloneProblem) {
        finishWithoutProject(run, problem: problem)
        if let attempt { selectedID = attempt.id; projectConversations = [] }
    }

    private func consume(_ stream: AsyncStream<CloneUpdate>) async {
        var lastStage: CloneStage?
        for await update in stream {
            switch update {
            case .progress(let progress):
                cloneRun?.progress = progress
                // Annonce a chaque changement d'ETAPE, jamais par pourcent.
                if progress.stage != lastStage {
                    lastStage = progress.stage
                    if let row = CloneStepRow.rows(for: progress).first(where: { $0.state == .current }) { announce(row.title) }
                }
            case .cancelling:
                cloneRun?.isCancelling = true
            case .finished(let result):
                await finish(result)
                return
            }
        }
        // Flux termine sans issue (ne devrait pas arriver : le cœur emet toujours `finished`).
        if cloneRun != nil { await finish(.interrupted) }
    }

    private func finish(_ result: CloneResult) async {
        guard let run = cloneRun else { return }
        cloneRun = nil
        let wasSelected = selectedID == run.projectID || selectedID == nil
        switch result {
        case .completed(let snapshot):
            await reload()
            announce(String(localized: "Projet \(snapshot.name) cloné"))
            if isSectionActive(), wasSelected {
                await select(snapshot.id)
            } else {
                readyToast = ReadyToast(projectID: snapshot.id, name: snapshot.name)
            }
        case .completedUnregistered:
            await settleProblem(run, .unregistered, wasSelected: wasSelected)
        case .failed(let kind, let cleanup):
            await settleProblem(run, .failed(kind, cleanup: cleanup), wasSelected: wasSelected)
        case .cancelled(let cleaned):
            await settleProblem(run, .failed(.cancelled(cleaned: cleaned)), wasSelected: wasSelected)
        case .interrupted:
            await settleProblem(run, .interruptedByServiceLoss, wasSelected: wasSelected)
        }
    }

    /// Le cœur retire la reservation sur echec / annulation nettoyee : l'essai devient une ligne locale. Sinon (interrompu, annulation
    /// non nettoyee) le projet reste dans la liste et la carte s'affiche dans son detail.
    /// Interne (et non prive) : les tests couvrent la carte portee par un projet, que le cœur ne laisse que si le retrait echoue.
    func settleProblem(_ run: CloneRun, _ problem: CloneProblem, wasSelected: Bool) async {
        await reload()
        if let id = run.projectID, allProjects.contains(where: { $0.id == id }) {
            projectProblems[id] = (problem, run.credential)
        } else {
            finishWithoutProject(run, problem: problem)
            if wasSelected, let attempt { selectedID = attempt.id; projectConversations = [] }
        }
        let context = problemContext(for: run)
        let content = CloneProblemMessages.content(for: problem, context: context)
        let redirect = requestGitHubSettings(after: problem, credential: run.credential)
        if case .failed(.cancelled, _) = problem { announce(String(localized: "Clonage annulé")) } else {
            let failure = String(localized: "Clonage échoué : \(content.title)")
            announce(redirect.map { "\(failure). \($0.spokenNotice)" } ?? failure)
        }
        if problem == .interruptedByServiceLoss { await refreshService() }
    }

    private func finishWithoutProject(_ run: CloneRun, problem: CloneProblem) {
        attempt = CloneAttempt(
            repository: run.repository, name: run.name, parentPath: run.parentPath, parentLabel: run.parentLabel,
            folderName: run.folderName, problem: problem, credential: run.credential, restarting: run.restarting)
    }

    private func problemContext(for run: CloneRun) -> CloneProblemContext {
        CloneProblemContext(repository: "\(run.repository.owner)/\(run.repository.name)", folderName: run.folderName, parentLabel: run.parentLabel, hasAccount: hasGitHubAccount)
    }

    /// Carte d'un echec, au vu de l'acces avec lequel le clonage a ete lance : jamais comme si le jeton d'aujourd'hui avait servi.
    /// Jeton enregistre depuis : « pas encore essaye » et « Reessayer ». Jeton supprime depuis : cas « aucun compte ».
    private func content(for problem: CloneProblem, context: CloneProblemContext, credential: CloneCredentialContext) -> CloneProblemContent {
        var context = context
        context.hasAccount = hasGitHubAccount && credential.usedStoredToken
        let untried = hasGitHubAccount && (!credential.usedStoredToken || credential.tokenRevision != gitHubTokenRevision)
        if untried, let waiting = CloneProblemMessages.contentAwaitingRetry(for: problem, context: context) { return waiting }
        return CloneProblemMessages.content(for: problem, context: context)
    }

    /// Carte a afficher pour un essai local.
    func content(for attempt: CloneAttempt) -> CloneProblemContent {
        content(for: attempt.problem, context: attempt.context, credential: attempt.credential)
    }

    /// Carte d'un projet laisse `interrupted` / `failed` par le cœur.
    func problem(for project: ProjectSnapshot) -> CloneProblem {
        projectProblems[project.id]?.problem ?? (project.cloneState == .interrupted ? .interruptedByRestart : .failed(.other))
    }

    func content(for project: ProjectSnapshot) -> CloneProblemContent {
        let parent = (project.folderPath as NSString).deletingLastPathComponent
        let context = CloneProblemContext(
            repository: "\(project.repoOwner)/\(project.repoName)", folderName: (project.folderPath as NSString).lastPathComponent,
            parentLabel: CloneService.abbreviatedLabel(for: parent), hasAccount: hasGitHubAccount, onProjectCard: true)
        let content = content(for: problem(for: project), context: context,
                              credential: projectProblems[project.id]?.credential ?? CloneCredentialContext())
        // La carte d'un projet ne sait pas rouvrir la feuille (elle refuserait le doublon) : aucune action qui y mene, meme en
        // principale (la suivante prend alors sa place), pour ne jamais proposer un bouton sans effet.
        let reopensSheet: [CloneProblemContent.Action] = [.editAddress, .editDestination, .chooseOtherFolder]
        var actions = ([content.primary].compactMap { $0 } + content.secondary).filter { !reopensSheet.contains($0) }
        return CloneProblemContent(title: content.title, message: content.message, tone: content.tone,
                                   primary: actions.isEmpty ? nil : actions.removeFirst(), secondary: actions)
    }

    // MARK: Clonage : annulation, essai, reprise

    /// « Recommencer » / « Reessayer » exigent un service qui repond (« Indisponible : service injoignable ») ; le reste est toujours possible.
    func isEnabled(_ action: CloneProblemContent.Action) -> Bool {
        switch action {
        case .restart, .retry: !isCloneBusy && service == .available
        default: true
        }
    }

    func cancelClone() {
        guard canCancelClone else { return }
        cloneRun?.isCancelling = true
        Task { await services.cloneService.cancel() }
    }

    /// Actions des cartes d'erreur.
    func perform(_ action: CloneProblemContent.Action, attempt target: CloneAttempt) {
        switch action {
        case .retry, .restart: retry(target)
        case .editAddress: reopenSheet(from: target, chooseFolder: false)
        case .editDestination, .chooseOtherFolder: reopenSheet(from: target, chooseFolder: true)
        case .close, .removeFromList: dismissAttempt()
        case .revealInFinder: revealInFinder(target.parentPath)
        case .recheckService: Task { await refreshService() }
        case .copyDiagnostic: copyToPasteboard(CloneProblemMessages.diagnostic(for: service ?? .unreachable))
        case .openGitHubSettings, .recheckTools, .copyCommand, .openTerminal, .quitApp: break    // geres par la vue (Reglages, Terminal, ...)
        }
    }

    private func retry(_ target: CloneAttempt) {
        guard cloneRun == nil, !form.isStarting, !isRestarting else { return }
        attempt = nil
        form.isStarting = true
        // Essai ne d'un « Recommencer » refuse : sa ligne existe toujours, la relance la REPREND (sinon : refus « doublon »).
        let restarting = target.restarting.flatMap { id in
            allProjects.first { $0.id == id && ($0.project.cloneState == .interrupted || $0.project.cloneState == .failed) }?.id
        }
        cloneTask = Task {
            await begin(repository: target.repository, parentPath: target.parentPath, name: target.name, fromSheet: true, restarting: restarting)
        }
    }

    private func reopenSheet(from target: CloneAttempt, chooseFolder: Bool) {
        guard cloneRun == nil else { return }
        attempt = nil
        form = CloneForm()
        form.urlText = target.repository.canonicalURL
        form.parentPath = target.parentPath
        form.parentLabel = target.parentLabel
        form.name = target.name
        form.nameEdited = true
        sheet = .clone
        if chooseFolder { Task { await chooseDestination() } }
        Task { await selectFirstIfNeeded() }
    }

    func dismissAttempt() {
        guard let closing = attempt else { return }
        attempt = nil
        if selectedID == closing.id { selectedID = nil }
        Task { await selectFirstIfNeeded() }
    }

    private func selectFirstIfNeeded() async {
        if selectedID == nil || (attempt == nil && selectedSummary == nil) { await select(allProjects.first?.id) }
    }

    /// « Recommencer » apres `interrupted` : la ligne `interrupted` est REPRISE (elle repasse a `cloning`), jamais supprimee avant que la
    /// relance ait demarre ; si la relance ne demarre pas (service injoignable, outils absents...), la ligne reste `interrupted`.
    func restart(_ project: ProjectSnapshot) {
        guard cloneRun == nil, !form.isStarting, !isRestarting else { return }
        guard let repository = try? RepositoryReference.parse(project.originURL) else { return }
        let parent = (project.folderPath as NSString).deletingLastPathComponent
        form.isStarting = true
        cloneTask = Task {
            await begin(repository: repository, parentPath: parent, name: project.name, fromSheet: true, restarting: project.id)
        }
    }

    /// « Retirer de la liste » d'un clonage interrompu / en echec : aucun fichier concerne par ce geste.
    func removeFailedClone(_ project: ProjectSnapshot) {
        Task {
            _ = try? await services.projects.remove(project.id)
            projectProblems[project.id] = nil
            await reload()
            if selectedID == project.id { selectedID = nil; await select(allProjects.first?.id) }
        }
    }

    func openReadyProject() {
        guard let toast = readyToast else { return }
        readyToast = nil
        openProjectsSection()
        Task { await select(toast.projectID) }
    }

    func dismissToast() { readyToast = nil }

    // MARK: Quitter pendant un clonage

    /// `true` : on peut quitter ; sinon la confirmation est demandee (defaut = continuer).
    func shouldTerminate() -> Bool {
        guard cloneRun != nil, !allowTermination else { return true }
        isConfirmingQuit = true
        return false
    }

    func confirmQuitAndCancel() async {
        isConfirmingQuit = false
        await services.cloneService.cancel()
        // Laisse au cœur le temps d'annoncer l'issue (borne : on ne bloque jamais la fermeture plus de 3 s).
        let deadline = ContinuousClock.now + .seconds(3)
        while cloneRun != nil, ContinuousClock.now < deadline { try? await Task.sleep(for: .milliseconds(50)) }
        allowTermination = true
        NSApp.terminate(nil)
    }

    private(set) var allowTermination = false

    // MARK: Ajout d'un dossier existant

    func addExistingFolder() async {
        guard canAddFolder else { return }
        await refreshService()
        guard canAddFolder, let path = await pickExistingFolder() else { return }
        await inspect(path)
        sheet = .addFolder
    }

    func chooseAnotherFolderForAdd() async {
        guard !isAdding, let path = await pickExistingFolder() else { return }
        await inspect(path)
    }

    private func pickExistingFolder() async -> String? {
        await folderPicker.chooseFolder(
            message: String(localized: "Choisissez le dossier du dépôt à ajouter."),
            prompt: String(localized: "Choisir"), canCreate: false)
    }

    private func inspect(_ path: String) async {
        do {
            let inspection = try await services.projectFolders.inspect(path: path)
            addState = .ready(inspection)
            addName = ProjectRules.defaultName(for: inspection.repository)
            addNameProblem = nil
        } catch {
            addState = .refused(FolderRefusal.content(for: error))
        }
    }

    func confirmAddFolder() {
        guard !isAdding, case .ready(let inspection) = addState else { return }
        isAdding = true            // pose avant tout `await` : double action = une action
        let name = addName
        Task {
            defer { isAdding = false }
            do throws(ProjectFolderError) {
                let snapshot = try await services.projectFolders.add(inspection, name: name)
                sheet = nil
                addState = nil
                await reload()
                await select(snapshot.id)
                announce(String(localized: "Projet \(snapshot.name) ajouté"))
            } catch {
                if case .project(let projectError) = error, Self.isNameProblem(projectError) {
                    addNameProblem = projectError.errorDescription
                } else {
                    addState = .refused(FolderRefusal.content(for: error))
                }
            }
        }
    }

    private static func isNameProblem(_ error: ProjectError) -> Bool {
        switch error {
        case .nameEmpty, .nameTooLong, .nameContainsControlCharacters: true
        default: false
        }
    }

    func closeAddSheet() {
        guard !isAdding else { return }
        sheet = nil
        addState = nil
    }

    func openExisting(_ project: ExistingProject) {
        sheet = nil
        addState = nil
        openProjectsSection()
        Task { await select(project.id) }
    }

    // MARK: Detail : renommer, relocaliser, verifier, retirer

    func beginRename() {
        guard let summary = selectedSummary, summary.project.cloneState == .ready else { return }
        renameText = summary.project.name
        renameProblem = nil
        isRenaming = true
    }

    func cancelRename() { isRenaming = false; renameProblem = nil }

    func commitRename() {
        guard isRenaming, let summary = selectedSummary else { return }
        let name = renameText
        Task {
            do throws(ProjectError) {
                let renamed = try await services.projects.rename(summary.id, to: name)
                isRenaming = false
                renameProblem = nil
                await reload()
                announce(String(localized: "Projet renommé : \(renamed.name)"))
            } catch { renameProblem = error.errorDescription }
        }
    }

    func relocateSelected() {
        guard let summary = selectedSummary, !isWorkingOnFolder else { return }
        isWorkingOnFolder = true
        folderTask = Task {
            defer { isWorkingOnFolder = false }
            let picked = await folderPicker.chooseFolder(
                message: String(localized: "Choisissez le nouveau dossier de « \(summary.project.name) »."),
                prompt: String(localized: "Relocaliser"), canCreate: false)
            guard let picked else { return }
            do throws(ProjectFolderError) {
                let moved = try await services.projectFolders.relocate(projectID: summary.id, to: picked)
                relocationNotice = .succeeded(label: moved.folderLabel)
                await reload()
                announce(String(localized: "Dossier du projet \(moved.name) retrouvé"))
            } catch {
                relocationNotice = .refused(FolderRefusal.content(for: error, relocating: summary.project))
            }
        }
    }

    /// Attend la fin de l'operation de dossier en cours (relocalisation ou verification) : notice posee ET liste rechargee.
    /// Synchronisation deterministe pour les tests (le message de succes est pose avant le rechargement).
    func waitForFolderWork() async {
        await folderTask?.value
    }

    func recheckSelected() {
        guard let summary = selectedSummary, !isWorkingOnFolder else { return }
        isWorkingOnFolder = true
        folderTask = Task {
            defer { isWorkingOnFolder = false }
            relocationNotice = nil
            let state = try? await services.projectFolders.recheck(projectID: summary.id)
            await reload()
            switch state {
            case .available?: announce(String(localized: "Dossier retrouvé"))
            case .missing?: announce(String(localized: "Dossier toujours introuvable"))
            case nil: await refreshService()
            }
        }
    }

    func revealSelectedInFinder() {
        guard selectedFolderAvailable, let summary = selectedSummary else { return }
        revealInFinder(summary.project.folderPath)
    }

    /// Chemin complet : infobulle, copie et Finder seulement (jamais dans la liste ni le detail par defaut).
    func fullPath(of project: ProjectSnapshot) -> String { project.folderPath }

    func requestRemoval() {
        // Pendant un clonage de CE projet, l'action devient « Annuler le clonage » (ecran 26), pas cette feuille.
        if let summary = selectedSummary, summary.project.cloneState == .cloning { cancelClone(); return }
        guard let summary = selectedSummary else { return }
        pendingRemoval = RemovalRequest(
            id: summary.id, name: summary.project.name, folderLabel: summary.project.folderLabel,
            folderMissing: summary.project.folderState == .missing, conversations: summary.conversationCount)
    }

    func confirmRemoval() {
        guard let request = pendingRemoval else { return }
        pendingRemoval = nil
        Task {
            let detached = Set((try? await services.projects.conversationIDs(in: request.id)) ?? [])
            do {
                let count = try await services.projects.remove(request.id)
                let index = summaries.firstIndex { $0.id == request.id }
                await reload()
                // Focus : projet suivant, sinon precedent, sinon etat vide.
                let next = index.flatMap { summaries.indices.contains($0) ? summaries[$0].id : summaries.last?.id } ?? summaries.first?.id
                selectedID = nil
                await select(next)
                if let selected = currentChatSelection(), detached.contains(selected) {
                    removedProjectNotice = (detached, String(localized: "Le projet « \(request.name) » a été retiré de Luina Harness. Cette conversation est conservée, sans projet."))
                }
                announce(ProjectText.removalAnnouncement(name: request.name, conversations: count))
            } catch { alertMessage = error.localizedDescription }
        }
    }

    // MARK: Conversations du projet

    func newConversationInSelectedProject() {
        guard let summary = selectedSummary, summary.project.cloneState == .ready, canCreateConversation() else { return }
        Task {
            do {
                let created = try await services.startNewConversation(inProject: summary.id)
                await refreshAssignments()
                await openChat(created.id)
            } catch ChatError.noModelAvailable {
                // Action desactivee sans cle d'API ; rien a faire.
            } catch { alertMessage = error.localizedDescription }
        }
    }
}
