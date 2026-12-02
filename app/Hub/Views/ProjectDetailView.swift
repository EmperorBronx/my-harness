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
        .background(Theme.contentBackground)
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
            VStack(spacing: 14) {
                EmptyStateView(
                    systemImage: "square.stack.3d.up", title: "Aucun projet pour l’instant",
                    message: "Un projet est un dépôt GitHub copié dans un dossier de ce Mac. Clonez un dépôt, ou ajoutez un dossier déjà présent, puis rattachez-y vos conversations."
                ) {
                    VStack(spacing: 8) {
                        Button("Cloner un dépôt…") { Task { await projects.presentClone() } }
                            .buttonStyle(.borderedProminent)
                            .controlSize(.large)
                            .disabled(!projects.canClone)
                            .accessibilityIdentifier("empty-clone")
                        Button("Ajouter un dossier existant…") { Task { await projects.addExistingFolder() } }
                            .controlSize(.large)
                            .disabled(!projects.canAddFolder)
                            .accessibilityIdentifier("empty-add-folder")
                        if let reason = projects.addUnavailableReason {
                            Text(verbatim: reason).font(.caption).foregroundStyle(Theme.ink3)
                        } else {
                            Text("⇧⌘O pour cloner, ⌘O pour ajouter un dossier.").font(.caption).foregroundStyle(Theme.ink3)
                        }
                        // Le lien n'apparait que si aucun compte GitHub n'est configure (etat calcule par le cœur).
                        if !projects.hasGitHubAccount {
                            HStack(spacing: 4) {
                                Text("Les dépôts privés demandent un compte GitHub :").font(.caption).foregroundStyle(Theme.ink3)
                                Button("Ouvrir Réglages > GitHub") { app.settingsTab = .github; openSettings() }
                                    .buttonStyle(.link).font(.caption)
                            }
                        }
                    }
                }
                .frame(minHeight: 280)
                if let status = projects.service, status != .available {
                    ServiceStateCard(status: status).padding(.horizontal, 24)
                }
            }
            .padding(.vertical, 24)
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
            .prominent(prominent)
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
            VStack(alignment: .leading, spacing: 16) {
                Text(verbatim: attempt.name)
                    .font(.title.weight(.semibold))
                    .foregroundStyle(Theme.ink)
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
                Text("« Fermer » retire l’essai de la liste.").font(.caption).foregroundStyle(Theme.ink3)
            }
            .padding(24)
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
            VStack(alignment: .leading, spacing: 18) {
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
            .padding(24)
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
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            if projects.isRenaming {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Nom du projet").font(.caption).foregroundStyle(Theme.ink3)
                    TextField("Nom du projet", text: $projects.renameText)
                        .textFieldStyle(.roundedBorder)
                        .font(.title3)
                        .focused($renameFocused)
                        .onSubmit { projects.commitRename() }
                        .onExitCommand { projects.cancelRename() }
                        .onAppear { renameFocused = true }
                        .accessibilityIdentifier("rename-field")
                    if let problem = projects.renameProblem {
                        Label(problem, systemImage: "xmark.octagon").font(.caption).foregroundStyle(Theme.err)
                    } else {
                        Text("1 à 60 caractères. Le dossier sur le disque n’est pas renommé.").font(.caption).foregroundStyle(Theme.ink3)
                    }
                    HStack {
                        Button("Annuler") { projects.cancelRename() }
                        Button("Renommer") { projects.commitRename() }.buttonStyle(.borderedProminent)
                    }
                }
            } else {
                Text(verbatim: project.name)
                    .font(.largeTitle.weight(.semibold))
                    .foregroundStyle(Theme.ink)
                    .fixedSize(horizontal: false, vertical: true)       // jamais tronque : retour a la ligne
                    .textSelection(.enabled)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityFocused(titleFocused)
                    .accessibilityIdentifier("project-title")
                Spacer(minLength: 8)
                if project.cloneState == .ready {
                    Menu {
                        ProjectActionsMenu(projectID: summary.id)
                    } label: {
                        Image(systemName: "ellipsis.circle")
                            .font(.title3)
                            .foregroundStyle(Theme.ink2)
                            .frame(width: 28, height: 28)
                            .contentShape(Rectangle())
                    }
                    .menuStyle(.borderlessButton)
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
        HubFlowLayout(spacing: 8) {
            Button {
                projects.newConversationInSelectedProject()
            } label: {
                Label("Nouvelle conversation dans ce projet", systemImage: "square.and.pencil")
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .disabled(!projects.canStartConversationInProject)
            .help(projects.canCreateConversation() ? Text("Nouvelle conversation dans le projet (⇧⌘N)") : Text("Ajoutez d’abord une clé d’API"))
            .accessibilityHint(projects.canCreateConversation() ? Text(verbatim: "⇧⌘N") : Text("Ajoutez d’abord une clé d’API"))
            .accessibilityIdentifier("new-conversation-in-project")
            Button {
                projects.revealSelectedInFinder()
            } label: {
                Label("Afficher dans le Finder", systemImage: "folder")
            }
            .controlSize(.large)
            .disabled(!projects.selectedFolderAvailable)
            .accessibilityLabel(projects.selectedFolderAvailable ? Text("Afficher dans le Finder") : Text("Afficher dans le Finder, indisponible : dossier introuvable"))
            .accessibilityIdentifier("reveal-in-finder")
        }
    }
}

// MARK: - Progression (maquette 26)

struct CloneProgressCard: View {
    @Environment(AppState.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let summary: ProjectSummary

    var body: some View {
        let projects = app.projects
        let run = projects.cloneRun
        let progress = run?.progress
        HubCard(spacing: 14) {
            Text("Clonage de « \(summary.project.name) »").hubFont(HubFont.title3).foregroundStyle(Theme.ink)
                .accessibilityAddTraits(.isHeader)
            Text("Dépôt : \(ProjectText.originLabel(summary.project)) · Destination : \(summary.project.folderLabel)")
                .hubFont(HubFont.callout).foregroundStyle(Theme.ink2)
                .fixedSize(horizontal: false, vertical: true)
                .help(summary.project.folderPath)
            progressBar(progress)
            VStack(alignment: .leading, spacing: 8) {
                ForEach(CloneStepRow.rows(for: progress)) { row in stepRow(row, progress: progress) }
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel(Text("Étapes du clonage"))
            HStack {
                Button(run?.isCancelling == true ? "Annulation…" : "Annuler le clonage") { projects.cancelClone() }
                    .disabled(!projects.canCancelClone)
                    .accessibilityIdentifier("cancel-clone")
            }
            Text("Vous pouvez continuer à utiliser Luina Harness pendant le clonage. Le projet s’ouvrira dès qu’il sera prêt. Annuler arrête le clonage et demande au service d’assistance de supprimer le dossier incomplet.")
                .hubFont(HubFont.caption.proportional()).foregroundStyle(Theme.ink3)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("clone-progress")
    }

    /// Barre determinee si git fournit un pourcentage ; sinon indeterminee (sous Reduce Motion : texte seul, aucune animation).
    @ViewBuilder
    private func progressBar(_ progress: CloneProgress?) -> some View {
        Group {
            if let percent = progress?.percent {
                ProgressView(value: Double(percent), total: 100).tint(Theme.accent)
            } else if !reduceMotion {
                ProgressView().progressViewStyle(.linear).tint(Theme.accent)
            } else {
                Text("En cours…").hubFont(HubFont.callout).foregroundStyle(Theme.ink2)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Progression du clonage"))
        .accessibilityValue(Text(verbatim: ProjectText.progressAccessibilityValue(progress)))
        .accessibilityAddTraits(.updatesFrequently)
    }

    private func stepRow(_ row: CloneStepRow, progress: CloneProgress?) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Group {
                switch row.state {
                case .done: Image(systemName: "checkmark.circle.fill").foregroundStyle(Theme.ok)
                case .current: HubRunningDot()       // fixe sous « Reduire les animations »
                case .upcoming: Image(systemName: "circle").foregroundStyle(Theme.ink3)
                }
            }
            .frame(width: 18)
            .accessibilityHidden(true)
            Text(verbatim: row.title)
                .hubFont(HubFont.callout.weight(row.state == .current ? .semibold : .regular))
                .foregroundStyle(row.state == .upcoming ? Theme.ink3 : Theme.ink)
            if row.state == .current, row.step == .downloading, let percent = progress?.percent {
                Text("\(percent) %").hubFont(HubFont.callout.tabular()).foregroundStyle(Theme.accentText)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "\(row.title) : \(row.stateText)"))
        .accessibilityAddTraits(row.state == .current ? .isSelected : [])
    }
}

// MARK: - Dossier introuvable (maquette 28)

struct FolderMissingBanner: View {
    @Environment(AppState.self) private var app
    let summary: ProjectSummary

    var body: some View {
        let projects = app.projects
        VStack(alignment: .leading, spacing: 12) {
            HubBanner(
                .warning, title: Text("Dossier introuvable"),
                message: Text("Luina Harness ne trouve plus le dossier de ce projet. Il a peut-être été déplacé, renommé ou supprimé, un disque externe est peut-être déconnecté, ou Luina Harness n’y a plus accès. Vos conversations rattachées sont conservées.")
            ) {
                Button("Relocaliser…") { projects.relocateSelected() }.buttonStyle(.borderedProminent)
                    .disabled(projects.isWorkingOnFolder)
                    .accessibilityIdentifier("relocate")
                Button("Vérifier à nouveau") { projects.recheckSelected() }
                    .disabled(projects.isWorkingOnFolder)
                    .accessibilityIdentifier("recheck-folder")
                Button("Retirer le projet…") { projects.requestRemoval() }
                    .accessibilityIdentifier("remove-from-banner")
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel(Text("Dossier introuvable. Luina Harness ne trouve plus le dossier de ce projet."))
            .accessibilityAddTraits(.isStaticText)
            if case .refused(let refusal)? = projects.relocationNotice {
                HubBanner(.error, title: Text(refusal.title), isTitleHeader: false, message: Text(refusal.message)) {
                    if let existing = refusal.existing {
                        Button("Ouvrir le projet « \(existing.name) »") { projects.openExisting(existing) }
                    }
                    Button("Choisir un autre dossier…") { projects.relocateSelected() }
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
            Text("Informations").hubFont(HubFont.sectionLabel).foregroundStyle(Theme.ink3)
                .accessibilityAddTraits(.isHeader)
            VStack(alignment: .leading, spacing: 12) {
                row("Dépôt d’origine", ProjectText.originLabel(project))
                row(project.folderState == .missing ? "Dernier dossier connu" : "Dossier", project.folderLabel, tooltip: project.folderPath)
                branchRow
                row("Ajouté le", project.addedAt.formatted(date: .abbreviated, time: .omitted))
                row("Conversations", summary.conversationCount.formatted())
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
            row("Branche courante", branch, note: String(localized: "Lue dans le dossier, en lecture seule. Luina Harness ne la modifie pas."))
        }
    }

    private func row(_ label: LocalizedStringKey, _ value: String, tooltip: String? = nil, note: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).hubFont(HubFont.caption.proportional()).foregroundStyle(Theme.ink3)
            Text(verbatim: value)
                .hubFont(HubFont.callout.weight(.medium))
                .foregroundStyle(Theme.ink)
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)       // chemins longs : coupure, jamais tronques
                .help(tooltip ?? value)
            if let note { Text(verbatim: note).hubFont(HubFont.caption.proportional()).foregroundStyle(Theme.ink3).fixedSize(horizontal: false, vertical: true) }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(label))
        .accessibilityValue(Text(verbatim: note.map { "\(value). \($0)" } ?? value))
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
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Conversations du projet").hubFont(HubFont.headline).foregroundStyle(Theme.ink).accessibilityAddTraits(.isHeader)
                HubTag(Text(verbatim: conversations.count.formatted()), tone: .count)
            }
            if conversations.isEmpty {
                Text("Aucune conversation dans ce projet. « Nouvelle conversation dans ce projet » en crée une, ou rattachez-en une depuis le Chat.")
                    .hubFont(HubFont.callout).foregroundStyle(Theme.ink2)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("project-no-conversations")
            } else {
                VStack(spacing: 0) {
                    ForEach(conversations) { conversation in
                        Button {
                            Task { await projects.openChat(conversation.id) }
                        } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                HStack {
                                    Text(verbatim: conversation.title).hubFont(HubFont.headline).foregroundStyle(Theme.ink).lineLimit(1)
                                    Spacer(minLength: 4)
                                    Text(verbatim: RelativeDay.short(conversation.updatedAt)).hubFont(HubFont.caption).foregroundStyle(Theme.ink3)
                                }
                                if !conversation.preview.isEmpty {
                                    Text(verbatim: conversation.preview).hubFont(HubFont.callout).foregroundStyle(Theme.ink2).lineLimit(2)
                                }
                                HStack(spacing: 6) {
                                    HubProviderDot(HubProviderKind(conversation.providerID))
                                    Text(verbatim: app.chat.modelName(for: conversation)).hubFont(HubFont.caption.proportional()).foregroundStyle(Theme.ink3)
                                }
                            }
                            .padding(.vertical, 8)
                            .padding(.horizontal, 10)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(Text(verbatim: "\(conversation.title), \(app.chat.modelName(for: conversation)), \(RelativeDay.long(conversation.updatedAt))"))
                        .accessibilityHint(Text("Ouvre la conversation dans le Chat"))
                        .accessibilityAddTraits(.isButton)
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
}
