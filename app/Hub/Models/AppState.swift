import SwiftUI
import Observation
import HubCore

/// Racine d'etat de l'app : section active, inspecteur, barre laterale (persistes), et modeles Chat / Comptes.
@MainActor
@Observable
final class AppState {
    let services: HubCoreServices
    let chat: ChatModel
    let accounts: AccountsModel
    let models: ModelsModel
    let projects: ProjectsModel
    let github: GitHubModel
    /// Vrai si la base disque etait inaccessible et qu'une base temporaire (memoire) est utilisee.
    let usesTemporaryStore: Bool
    /// Probleme de demarrage typé (sauvegarde, migration, base inaccessible) a presenter a l'utilisateur ; `nil` une fois traite.
    var startupIssue: StartupIssue?
    /// Onglet des Reglages a afficher (« Ouvrir Reglages > GitHub » depuis une carte d'erreur ou la feuille de clonage).
    var settingsTab: SettingsTab = .accounts

    private let defaults: UserDefaults
    private var didStart = false
    /// Largeur du contenu de la fenetre (mesuree par la vue) : decide si l'inspecteur est un panneau ou une superposition.
    var windowWidth: CGFloat = 1280
    /// En dessous, l'inspecteur se superpose a la conversation au lieu de la comprimer
    /// (barre laterale 200 + liste 260 + conversation 440 + inspecteur 280 = 1180 ; la SPEC disait 1100, incoherent avec ses propres largeurs).
    static let inspectorOverlayThreshold: CGFloat = 1200
    var inspectorIsOverlay: Bool { windowWidth < Self.inspectorOverlayThreshold }
    /// Etape optionnelle avant le chargement (demonstration : amorcage des donnees factices).
    var prepare: (@MainActor () async -> Void)?

    var section: AppSection {
        didSet { defaults.set(section.rawValue, forKey: Keys.section) }
    }
    var showInspector: Bool {
        didSet { defaults.set(showInspector, forKey: Keys.inspector) }
    }
    var sidebarVisibility: NavigationSplitViewVisibility {
        didSet { defaults.set(sidebarVisibility == .detailOnly, forKey: Keys.sidebarHidden) }
    }

    /// Liste des conversations reduite en bande de 56 pt (SPEC 3.1). Etat purement client, persiste (defaut : developpee).
    var isConversationListCollapsed: Bool {
        didSet { defaults.set(isConversationListCollapsed, forKey: Keys.listCollapsed) }
    }

    /// Liste des projets reduite (etat separe de celui du Chat, addendum projets §1.2 point 12).
    var isProjectListCollapsed: Bool {
        didSet { defaults.set(isProjectListCollapsed, forKey: Keys.projectListCollapsed) }
    }

    private enum Keys {
        static let projectListCollapsed = "hub.projectListCollapsed"
        static let listCollapsed = "hub.conversationListCollapsed"
        static let section = "hub.section"
        static let inspector = "hub.inspectorOpen"
        static let sidebarHidden = "hub.sidebarHidden"
    }

    init(services: HubCoreServices, usesTemporaryStore: Bool = false, startupIssue: StartupIssue? = nil, defaults: UserDefaults = .standard) {
        self.services = services
        self.usesTemporaryStore = usesTemporaryStore
        self.startupIssue = startupIssue
        self.defaults = defaults
        self.section = AppSection(restoring: defaults.string(forKey: Keys.section))
        self.showInspector = defaults.bool(forKey: Keys.inspector)
        self.isConversationListCollapsed = defaults.bool(forKey: Keys.listCollapsed)
        self.isProjectListCollapsed = defaults.bool(forKey: Keys.projectListCollapsed)
        self.sidebarVisibility = defaults.bool(forKey: Keys.sidebarHidden) ? .detailOnly : .all
        let chat = ChatModel(services: services, defaults: defaults)
        self.chat = chat
        let accounts = AccountsModel(services: services)
        self.accounts = accounts
        let models = ModelsModel(services: services, defaults: defaults)
        self.models = models
        accounts.onKeysChanged = { id in
            await chat.accountsChanged(provider: id)
            await models.keysChanged(provider: id)
        }
        models.onChanged = { await chat.modelsChanged() }
        let projects = ProjectsModel(services: services, defaults: defaults)
        self.projects = projects
        let github = GitHubModel(services: services)
        self.github = github
        github.onAccountChanged = { await projects.refreshService() }
        github.onTokenSaved = { projects.noteGitHubTokenSaved() }
        // Liaisons de navigation (aucune regle : le modele de projets ne connait ni les vues ni les sections).
        projects.isSectionActive = { [weak self] in self?.section == .projects }
        projects.openProjectsSection = { [weak self] in self?.navigate(to: .projects) }
        projects.canCreateConversation = { chat.canStartConversation }
        projects.currentChatSelection = { chat.selectedID }
        projects.openChat = { [weak self] id in
            self?.navigate(to: .chat)
            await chat.open(id)
        }
        chat.onListRefreshed = { await projects.refreshAssignments() }
        chat.onSelectionChanged = { projects.chatSelectionChanged(to: $0) }
        // Retour au premier plan : l'etat des dossiers et du service est recalcule (pas de surveillance continue).
        NotificationCenter.default.addObserver(forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated {
                _ = Task {
                    await projects.recheckAll()
                    await projects.refreshService()
                }
            }
        }
    }

    /// Demarrage unique : reprise apres arret brutal puis chargement du cache local.
    func start() async {
        guard !didStart else { return }
        didStart = true
        await prepare?()
        await chat.start()
        await accounts.load()
        await models.loadCached()
        await github.load()
        await projects.start()
    }

    /// Bascule reduit / developpe (bouton d'en-tete et ⌥⌘L) ; annonce VoiceOver (SPEC 8.1).
    func toggleConversationList() {
        isConversationListCollapsed.toggle()
        announce(String(localized: isConversationListCollapsed ? "Liste réduite" : "Liste développée"))
    }

    /// ⌥⌘L : bascule la liste de la section active (conversations ou projets).
    func toggleCurrentList() {
        if section == .projects {
            isProjectListCollapsed.toggle()
            announce(String(localized: isProjectListCollapsed ? "Liste réduite" : "Liste développée"))
        } else {
            toggleConversationList()
        }
    }

    /// ⌘F : cherche dans la liste de la section active ; rouvre la liste si elle est reduite.
    func revealCurrentSearch() {
        if section == .projects {
            isProjectListCollapsed = false
            projects.focusSearch()
        } else {
            revealSearch()
        }
    }

    /// Rechercher : rouvre la liste si elle est reduite, puis place le focus dans le champ.
    func revealSearch() {
        isConversationListCollapsed = false
        chat.focusSearch()
    }

    /// Prend la demande posee par un echec de clonage et prepare les Reglages : onglet GitHub, et saisie du jeton s'il n'y en a aucun.
    /// `true` : la vue doit ouvrir la fenetre Reglages. L'application n'est jamais activee de force.
    ///
    /// SECURITE : la fenetre arrive sans que l'utilisateur l'ait demandee, peut-etre pendant qu'il tape. Aucun champ secret ne doit
    /// alors recevoir le clavier : la saisie du jeton est retenue, et un champ secret deja en cours de saisie le perd tout de suite.
    func prepareGitHubSettings() -> Bool {
        guard let redirect = projects.takeGitHubSettingsRedirect() else { return false }
        github.holdTokenEntry()
        Self.endSecureEditing()
        settingsTab = .github
        if redirect == .addToken { Task { await github.requestTokenEntry() } }
        return true
    }

    /// Le rendu SwiftUI qui retire le champ vient apres : le clavier lui est retire immediatement, dans toute fenetre de l'app.
    private static func endSecureEditing() {
        for window in NSApplication.shared.windows
        where (window.firstResponder as? NSTextView)?.delegate is NSSecureTextField {
            window.makeFirstResponder(nil)
        }
    }

    func navigate(to target: AppSection) {
        guard target != section else { return }
        section = target
        announce(String(localized: target.title))
    }
}

/// Geometrie de la colonne des conversations (SPEC 3.1).
enum ConversationListLayout {
    static let collapsedWidth: CGFloat = 56
    static let minWidth: CGFloat = 260
    static let idealWidth: CGFloat = 300
    static let maxWidth: CGFloat = 360
    static let badgeSize: CGFloat = 32
    static let transition: Duration = .milliseconds(200)
}

/// Etat d'indicateur d'une pastille (SPEC 3.1) : la generation prime sur l'erreur.
enum ConversationBadgeState: Equatable {
    case normal, generating, failed
}

/// Textes de la pastille (libelles du SPEC 8.1), purs pour etre testables.
enum ConversationBadgeText {
    /// Initiale du titre (premiere lettre ou chiffre, en majuscule) ; « ? » si le titre n'en contient pas.
    static func initial(of title: String) -> String {
        title.first(where: { $0.isLetter || $0.isNumber }).map { String($0).uppercased() } ?? "?"
    }

    /// `projectSegment` : « projet {Nom} » (liste reduite : le projet est lu dans le nom accessible, aucun indicateur n'est ajoute).
    static func accessibilityLabel(title: String, modelName: String, date: String, state: ConversationBadgeState, projectSegment: String? = nil) -> String {
        let base: String = switch state {
        case .generating: String(localized: "\(title), réponse en cours")
        case .failed: String(localized: "\(title), erreur")
        case .normal: String(localized: "\(title), \(modelName), \(date)")
        }
        return projectSegment.map { "\(base), \($0)" } ?? base
    }
}
