import SwiftUI
import HubCore
import HubShared
import HubDesign

/// Detail de la section Projets : projet, clonage en cours, essai echoue, ou etat vide.
struct ProjectDetailView: View {
    @Environment(AppState.self) private var app
    @AccessibilityFocusState private var titleFocused: Bool

    var body: some View {
        let projects = app.projects
        Group {
            switch projects.detail {
            case .project(let summary):
                ProjectContentView(summary: summary, titleFocused: $titleFocused).id(summary.id)
            case .attempt(let attempt):
                AttemptDetailView(attempt: attempt, titleFocused: $titleFocused).id(attempt.id)
            case .none:
                if projects.hasLoaded { ProjectsEmptyState() } else { Color.clear }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(HubColor.contentBackground)
        // Au changement de section, le focus VoiceOver va au titre du detail.
        .onAppear { titleFocused = true }
    }
}

// MARK: - Etat vide (maquette 23)

struct ProjectsEmptyState: View {
    @Environment(AppState.self) private var app
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        let projects = app.projects
        ScrollView {
            VStack(spacing: HubSpace.s3) {
                EmptyStateView(
                    systemImage: "square.stack.3d.up", title: "Aucun projet pour l’instant",
                    message: "Un projet est un dépôt GitHub copié dans un dossier de ce Mac. Clonez un dépôt, ou ajoutez un dossier déjà présent, puis rattachez-y vos conversations."
                ) {
                    VStack(spacing: HubSpace.s2) {
                        Button("Cloner un dépôt…") { Task { await projects.presentClone() } }
                            .hubPrimary()
                            .controlSize(.large)
                            .disabled(!projects.canClone)
                            .accessibilityIdentifier("empty-clone")
                        Button("Ajouter un dossier existant…") { Task { await projects.addExistingFolder() } }
                            .hubSecondary()
                            .controlSize(.large)
                            .disabled(!projects.canAddFolder)
                            .accessibilityIdentifier("empty-add-folder")
                        if let reason = projects.addUnavailableReason {
                            Text(verbatim: reason).hubFont(HubFont.caption.proportional()).foregroundStyle(HubColor.ink3)
                        } else {
                            Text("⇧⌘O pour cloner, ⌘O pour ajouter un dossier.").hubFont(HubFont.caption.proportional()).foregroundStyle(HubColor.ink3)
                        }
                        // Le lien n'apparait que si aucun compte GitHub n'est configure (etat calcule par le cœur).
                        if !projects.hasGitHubAccount {
                            HStack(spacing: HubSpace.s1) {
                                Text("Les dépôts privés demandent un compte GitHub :").hubFont(HubFont.caption.proportional()).foregroundStyle(HubColor.ink3)
                                Button("Ouvrir Réglages > GitHub") { app.settingsTab = .github; openSettings() }
                                    .hubLink().hubFont(HubFont.caption.proportional())
                            }
                        }
                    }
                }
                .frame(minHeight: 280)
                if let status = projects.service, status != .available {
                    ServiceStateCard(status: status).padding(.horizontal, HubSpace.s6)
                }
            }
            .padding(.vertical, HubSpace.s6)
        }
        .accessibilityIdentifier("projects-empty")
    }
}

/// Etat du service d'assistance (Release : « pas disponible dans cette version »), dans le style de l'ecran 43.
struct ServiceStateCard: View {
    @Environment(AppState.self) private var app
    let status: ProjectServiceStatus

    var body: some View {
        let content = CloneProblemMessages.serviceContent(status)
        ProblemCardView(content: status == .commandLineToolsMissing ? CloneProblemMessages.content(for: .toolsMissing, context: .init(repository: "", folderName: "", parentLabel: "", hasAccount: false)) : content) { action in
            switch action {
            case .recheckService, .recheckTools: Task { await app.projects.refreshService() }
            case .copyDiagnostic: app.projects.copyToPasteboard(CloneProblemMessages.diagnostic(for: status))
            case .copyCommand: app.projects.copyToPasteboard(CloneProblemMessages.toolsCommand)
            case .openTerminal: app.projects.openTerminal()
            case .quitApp: NSApp.terminate(nil)
            default: break
            }
        }
        .accessibilityIdentifier("service-state-\(String(describing: status))")
    }
}

// MARK: - Carte d'erreur generique (CloneFailureCard)

/// Gabarit UNIQUE des erreurs de clonage et des etats du service (addendum §6.1 : un composant, une table de messages).
/// Sens porte par icone + titre + texte, jamais par la couleur seule ; couche de contenu (pas de verre).
struct ProblemCardView: View {
    let content: CloneProblemContent
    var isEnabled: (CloneProblemContent.Action) -> Bool = { _ in true }
    let onAction: (CloneProblemContent.Action) -> Void

    private var status: HubStatus {
        switch content.tone {
        case .error: .error
        case .warning: .warning
        case .information: .info
        }
    }

    var body: some View {
        HubBanner(status, title: Text(content.title), message: Text(content.message), isMessageSelectable: true) {
            if let primary = content.primary { button(primary, prominent: true) }
            ForEach(content.secondary, id: \.self) { button($0, prominent: false) }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(verbatim: content.announcement))
    }

    @ViewBuilder
    private func button(_ action: CloneProblemContent.Action, prominent: Bool) -> some View {
        Button(CloneProblemMessages.label(for: action)) { onAction(action) }
            .hubProminence(prominent)
            .disabled(!isEnabled(action))
            .accessibilityIdentifier("problem-action-\(String(describing: action))")
    }
}

// MARK: - Essai de clonage echoue (sans projet)

struct AttemptDetailView: View {
    @Environment(AppState.self) private var app
    @Environment(\.openSettings) private var openSettings
    let attempt: CloneAttempt
    var titleFocused: AccessibilityFocusState<Bool>.Binding

    var body: some View {
        let projects = app.projects
        let content = projects.content(for: attempt)
        ScrollView {
            VStack(alignment: .leading, spacing: HubSpace.s4) {
                Text(verbatim: attempt.name)
                    .hubFont(HubFont.title1)
                    .foregroundStyle(HubColor.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityFocused(titleFocused)
                ProblemCardView(content: content, isEnabled: { projects.isEnabled($0) }) { action in
                    switch action {
                    case .openGitHubSettings: app.settingsTab = .github; openSettings()
                    case .recheckService, .recheckTools: Task { await projects.refreshService() }
                    case .copyCommand: projects.copyToPasteboard(CloneProblemMessages.toolsCommand)
                    case .openTerminal: projects.openTerminal()
                    case .quitApp: NSApp.terminate(nil)
                    default: projects.perform(action, attempt: attempt)
                    }
                }
                Text("« Fermer » retire l’essai de la liste.").hubFont(HubFont.caption.proportional()).foregroundStyle(HubColor.ink3)
            }
            .padding(HubSpace.s6)
            .frame(maxWidth: 720, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .navigationTitle(Text("Projets"))
        .accessibilityIdentifier("attempt-detail")
    }
}

// MARK: - Projet

struct ProjectContentView: View {
    @Environment(AppState.self) private var app
    @Environment(\.openSettings) private var openSettings
    let summary: ProjectSummary
    var titleFocused: AccessibilityFocusState<Bool>.Binding
    @FocusState private var renameFocused: Bool

    private var project: ProjectSnapshot { summary.project }

    var body: some View {
        let projects = app.projects
        ScrollView {
            VStack(alignment: .leading, spacing: HubSpace.s4) {
                header(projects)
                switch project.cloneState {
                case .cloning:
                    CloneProgressCard(summary: summary)
                case .failed, .interrupted:
                    ProblemCardView(content: projects.content(for: project), isEnabled: { projects.isEnabled($0) }) { action in
                        switch action {
                        case .restart, .retry: projects.restart(project)
                        case .removeFromList, .close: projects.removeFailedClone(project)
                        case .openGitHubSettings: app.settingsTab = .github; openSettings()
                        case .recheckService: Task { await projects.refreshService() }
                        case .copyDiagnostic: projects.copyToPasteboard(CloneProblemMessages.diagnostic(for: projects.service ?? .unreachable))
                        case .revealInFinder: projects.revealInFinder((project.folderPath as NSString).deletingLastPathComponent)
                        default: break
                        }
                    }
                    .accessibilityIdentifier("project-problem-card")
                case .ready:
                    if project.folderState == .missing { FolderMissingBanner(summary: summary) }
                    else if case .succeeded(let label)? = projects.relocationNotice { RelocationSuccessNote(label: label) }
                    actions(projects)
                    InfoCard(summary: summary)
                    ProjectConversationsSection(summary: summary)
                }
            }
            .padding(HubSpace.s6)
            .frame(maxWidth: 760, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .navigationTitle(Text("Projets"))
        .accessibilityIdentifier("project-detail")
    }

    // MARK: En-tete (nom renommable, menu d'actions)

    @ViewBuilder
    private func header(_ projects: ProjectsModel) -> some View {
        @Bindable var projects = projects
        let renameErrors = projects.renameFieldErrors
        HStack(alignment: .firstTextBaseline, spacing: HubSpace.s2) {
            if projects.isRenaming {
                VStack(alignment: .leading, spacing: HubSpace.s2) {
                    HubFormField(Text("Nom du projet")) {
                        TextField("Nom du projet", text: $projects.renameText)
                            .textFieldStyle(.roundedBorder)
                            .hubFont(HubFont.title3)
                            .focused($renameFocused)
                            .onSubmit { projects.commitRename() }
                            .onExitCommand { projects.cancelRename() }
                            .onAppear { renameFocused = true }
                            .hubFieldInvalid(!renameErrors.isEmpty)
                            .accessibilityHint(Text(verbatim: FieldErrorText.hint(errors: renameErrors)))
                            .accessibilityIdentifier("rename-field")
                    } message: {
                        if let problem = projects.renameProblem {
                            HubFieldError(Text(verbatim: problem))
                        } else {
                            HubFieldHelp(Text("1 à 60 caractères. Le dossier sur le disque n’est pas renommé."))
                        }
                    }
                    HStack {
                        Button("Annuler") { projects.cancelRename() }.hubSecondary()
                        Button("Renommer") { projects.commitRename() }.hubPrimary()
                    }
                }
                .announcesFieldError(renameErrors, shown: [projects.renameProblem].compactMap { $0 },
                                     attempt: projects.renameReports, policy: .appearance)
            } else {
                Text(verbatim: project.name)
                    .hubFont(HubFont.largeTitle)
                    .foregroundStyle(HubColor.ink)
                    .fixedSize(horizontal: false, vertical: true)       // jamais tronque : retour a la ligne
                    .textSelection(.enabled)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityFocused(titleFocused)
                    .accessibilityIdentifier("project-title")
                Spacer(minLength: HubSpace.s2)
                if project.cloneState == .ready {
                    Menu {
                        ProjectActionsMenu(projectID: summary.id)
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                    // `.borderlessButton` ignore le cadre de l'etiquette : forme de bouton pour la cible de 32 pt (E5).
                    .menuStyle(.button)
                    .buttonStyle(.hubIcon())
                    .menuIndicator(.hidden)
                    .fixedSize()
                    .help(Text("Actions du projet"))
                    .accessibilityLabel(Text("Actions pour le projet \(project.name)"))
                    .accessibilityIdentifier("project-actions")
                }
            }
        }
    }

    private func actions(_ projects: ProjectsModel) -> some View {
        VStack(alignment: .leading, spacing: HubSpace.s2) {
            HubFlowLayout(spacing: HubSpace.s2) {
                Button {
                    projects.newConversationInSelectedProject()
                } label: {
                    Label("Nouvelle conversation dans ce projet", systemImage: "square.and.pencil")
                }
                .hubPrimary()
                .controlSize(.large)
                .disabled(!projects.canStartConversationInProject)
                .help(projects.canCreateConversation() ? Text("Nouvelle conversation dans le projet (⇧⌘N)") : Text("Ajoutez d’abord une clé d’API"))
                // La raison de l'indisponibilite est ecrite sous les boutons : le bouton ne la repete pas en indice.
                .accessibilityHint(Text(verbatim: projects.canCreateConversation() ? "⇧⌘N" : ""))
                .accessibilityIdentifier("new-conversation-in-project")
                Button {
                    projects.revealSelectedInFinder()
                } label: {
                    Label("Afficher dans le Finder", systemImage: "folder")
                }
                .hubSecondary()
                .controlSize(.large)
                .disabled(!projects.selectedFolderAvailable)
                .accessibilityLabel(projects.selectedFolderAvailable ? Text("Afficher dans le Finder") : Text("Afficher dans le Finder, indisponible : dossier introuvable"))
                .accessibilityIdentifier("reveal-in-finder")
            }
            // `hasNoAccount` est faux tant que les comptes ne sont pas charges : rien ne clignote au lancement.
            if app.chat.hasNoAccount {
                Label("Ajoutez d’abord une clé d’API dans Réglages > Comptes IA.", systemImage: "info.circle")
                    .hubFont(HubFont.callout)
                    .foregroundStyle(HubColor.ink2)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("new-conversation-needs-key")
            }
        }
    }
}

// MARK: - Progression (maquette 26)

struct CloneProgressCard: View {
    @Environment(AppState.self) private var app
    let summary: ProjectSummary

    var body: some View {
        let projects = app.projects
        let run = projects.cloneRun
        let progress = run?.progress
        HubCard {
            Text("Clonage de « \(summary.project.name) »").hubFont(HubFont.title3).foregroundStyle(HubColor.ink)
                .accessibilityAddTraits(.isHeader)
            Text("Dépôt : \(ProjectText.originLabel(summary.project)) · Destination : \(summary.project.folderLabel)")
                .hubFont(HubFont.callout).foregroundStyle(HubColor.ink2)
                .fixedSize(horizontal: false, vertical: true)
                .help(summary.project.folderPath)
            progressBar(progress)
            HubStepList {
                ForEach(CloneStepRow.rows(for: progress)) { row in stepRow(row, progress: progress) }
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel(Text("Étapes du clonage"))
            HStack {
                Button(run?.isCancelling == true ? "Annulation…" : "Annuler le clonage") { projects.cancelClone() }
                    .hubSecondary()
                    .disabled(!projects.canCancelClone)
                    .accessibilityIdentifier("cancel-clone")
            }
            Text("Vous pouvez continuer à utiliser Luina Harness pendant le clonage. Le projet s’ouvrira dès qu’il sera prêt. Annuler arrête le clonage et demande au service d’assistance de supprimer le dossier incomplet.")
                .hubFont(HubFont.caption.proportional()).foregroundStyle(HubColor.ink3)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("clone-progress")
    }

    /// Barre determinee si git fournit un pourcentage ; sinon indeterminee (sous Reduce Motion : texte seul, aucune animation).
    private func progressBar(_ progress: CloneProgress?) -> some View {
        HubProgress(percent: progress?.percent, reducedMotionText: Text("En cours…"))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("Progression du clonage"))
            .accessibilityValue(Text(verbatim: ProjectText.progressAccessibilityValue(progress)))
            .accessibilityAddTraits(.updatesFrequently)
    }

    private func stepRow(_ row: CloneStepRow, progress: CloneProgress?) -> some View {
        HubStepRow(Text(verbatim: row.title), state: row.state.hubState) {
            if row.state == .current, row.step == .downloading, let percent = progress?.percent {
                Text("\(percent) %").hubFont(HubFont.callout.tabular()).foregroundStyle(HubColor.accentText)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "\(row.title) : \(row.stateText)"))
        .accessibilityAddTraits(row.state == .current ? .isSelected : [])
    }
}

extension CloneStepState {
    /// Traduction de l'etat d'une etape vers son repere visuel (`HubDesign` ne connait pas le clonage).
    var hubState: HubStepState {
        switch self {
        case .done: .done
        case .current: .current
        case .upcoming: .upcoming
        }
    }
}

// MARK: - Dossier introuvable (maquette 28)

struct FolderMissingBanner: View {
    @Environment(AppState.self) private var app
    let summary: ProjectSummary

    var body: some View {
        let projects = app.projects
        VStack(alignment: .leading, spacing: HubSpace.s3) {
            HubBanner(
                .warning, title: Text("Dossier introuvable"),
                message: Text("Luina Harness ne trouve plus le dossier de ce projet. Il a peut-être été déplacé, renommé ou supprimé, un disque externe est peut-être déconnecté, ou Luina Harness n’y a plus accès. Vos conversations rattachées sont conservées.")
            ) {
                Button("Relocaliser…") { projects.relocateSelected() }.hubPrimary()
                    .disabled(projects.isWorkingOnFolder)
                    .accessibilityIdentifier("relocate")
                Button("Vérifier à nouveau") { projects.recheckSelected() }
                    .hubSecondary()
                    .disabled(projects.isWorkingOnFolder)
                    .accessibilityIdentifier("recheck-folder")
                Button("Retirer le projet…") { projects.requestRemoval() }
                    .hubSecondary()
                    .accessibilityIdentifier("remove-from-banner")
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel(Text("Dossier introuvable. Luina Harness ne trouve plus le dossier de ce projet."))
            .accessibilityAddTraits(.isStaticText)
            if case .refused(let refusal)? = projects.relocationNotice {
                HubBanner(.error, title: Text(refusal.title), isTitleHeader: false, message: Text(refusal.message)) {
                    if let existing = refusal.existing {
                        Button("Ouvrir le projet « \(existing.name) »") { projects.openExisting(existing) }.hubSecondary()
                    }
                    Button("Choisir un autre dossier…") { projects.relocateSelected() }.hubSecondary()
                }
                .accessibilityElement(children: .contain)
                .accessibilityLabel(Text(verbatim: "\(refusal.title). \(refusal.message)"))
                .accessibilityIdentifier("relocation-refused")
            }
        }
    }
}

struct RelocationSuccessNote: View {
    let label: String

    var body: some View {
        HubBanner(.success, title: Text("Dossier retrouvé"), isTitleHeader: false, message: Text("Le projet pointe maintenant vers « \(label) »."))
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("relocation-success")
    }
}

// MARK: - Informations et conversations (maquette 24)

struct InfoCard: View {
    let summary: ProjectSummary

    private var project: ProjectSnapshot { summary.project }

    var body: some View {
        HubCard {
            HubSectionLabel(Text("Informations"))
            HubInfoList {
                row("Dépôt d’origine", ProjectText.originLabel(project))
                row(project.folderState == .missing ? "Dernier dossier connu" : "Dossier", project.folderLabel, isMonospaced: true, tooltip: project.folderPath)
                branchRow
                row("Ajouté le", project.addedAt.formatted(date: .abbreviated, time: .omitted), isTabular: true)
                row("Conversations", summary.conversationCount.formatted(), isTabular: true)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("project-info")
    }

    /// Branche : affichee seulement si le cœur la fournit ; « Indisponible » seulement quand le dossier est introuvable.
    @ViewBuilder
    private var branchRow: some View {
        if project.folderState == .missing {
            row("Branche courante", String(localized: "Indisponible"), note: String(localized: "Le dossier n’est pas accessible."))
        } else if let branch = project.currentBranch {
            row("Branche courante", branch, isMonospaced: true, note: String(localized: "Lue dans le dossier, en lecture seule. Luina Harness ne la modifie pas."))
        }
    }

    private func row(_ label: LocalizedStringKey, _ value: String, isTabular: Bool = false, isMonospaced: Bool = false,
                     tooltip: String? = nil, note: String? = nil) -> some View {
        // Chemins longs : la paire s'empile et la valeur passe a la ligne, jamais tronquee.
        HubInfoRow(Text(label), value: value, isTabular: isTabular, isMonospaced: isMonospaced, note: note,
                   spokenValue: note.map { "\(value). \($0)" }, tooltip: tooltip ?? value)
            .accessibilityAction(named: Text("Lire le chemin complet")) {
                if tooltip != nil { announce(tooltip ?? value) }
            }
    }
}

struct ProjectConversationsSection: View {
    @Environment(AppState.self) private var app
    let summary: ProjectSummary

    var body: some View {
        let projects = app.projects
        let conversations = projects.projectConversations
        VStack(alignment: .leading, spacing: HubSpace.s2) {
            HStack(spacing: HubSpace.s2) {
                Text("Conversations du projet").hubFont(HubFont.headline).foregroundStyle(HubColor.ink).accessibilityAddTraits(.isHeader)
                HubTag(Text(verbatim: conversations.count.formatted()), tone: .count)
            }
            if conversations.isEmpty {
                Text("Aucune conversation dans ce projet. « Nouvelle conversation dans ce projet » en crée une, ou rattachez-en une depuis le Chat.")
                    .hubFont(HubFont.callout).foregroundStyle(HubColor.ink2)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("project-no-conversations")
            } else {
                VStack(spacing: 0) {
                    ForEach(conversations) { conversation in
                        Button {
                            open(conversation.id)
                        } label: {
                            HubListRow(title: conversation.title, in: .standalone) {
                                Text(verbatim: RelativeDay.short(conversation.updatedAt)).hubFont(HubFont.caption).foregroundStyle(HubColor.ink3)
                            } content: {
                                if !conversation.preview.isEmpty {
                                    Text(verbatim: conversation.preview).hubFont(HubFont.callout).foregroundStyle(HubColor.ink2).lineLimit(2)
                                }
                                HStack(spacing: HubMetrics.rowFooterSpacing) {
                                    HubProviderDot(HubProviderKind(conversation.providerID))
                                    Text(verbatim: app.chat.modelName(for: conversation)).hubFont(HubFont.caption.proportional()).foregroundStyle(HubColor.ink3)
                                }
                                .padding(.top, HubMetrics.rowFooterTopPadding)
                            }
                        }
                        .buttonStyle(.hubRow)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(Text(verbatim: "\(conversation.title), \(app.chat.modelName(for: conversation)), \(RelativeDay.long(conversation.updatedAt))"))
                        .accessibilityHint(Text("Ouvre la conversation dans le Chat"))
                        .accessibilityAddTraits(.isButton)
                        // `children: .ignore` remplace l'element du bouton, action comprise : la pression est rendue a VoiceOver.
                        .accessibilityAction { open(conversation.id) }
                        .accessibilityIdentifier("project-conversation")
                        if conversation.id != conversations.last?.id { Divider() }
                    }
                }
                .hubCardSurface()
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("project-conversations")
    }

    /// Clic et pression d'accessibilite.
    private func open(_ conversationID: UUID) {
        Task { await app.projects.openChat(conversationID) }
    }
}
