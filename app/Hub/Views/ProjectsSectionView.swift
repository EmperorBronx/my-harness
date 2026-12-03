import SwiftUI
import HubCore
import HubShared
import HubDesign

/// Section Projets (⌘4) : liste | detail, comme le Chat. Les feuilles de clonage, d'ajout et de retrait sont portees ici.
struct ProjectsSectionView: View {
    @Environment(AppState.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        @Bindable var projects = app.projects
        let collapsed = app.isProjectListCollapsed
        HSplitView {
            ProjectListView()
                .frame(
                    minWidth: collapsed ? ConversationListLayout.collapsedWidth : ConversationListLayout.minWidth,
                    idealWidth: collapsed ? ConversationListLayout.collapsedWidth : ConversationListLayout.idealWidth,
                    maxWidth: collapsed ? ConversationListLayout.collapsedWidth : ConversationListLayout.maxWidth
                )
                // Ressort de panneau sans rebond ; instantane sous « Reduire les animations ».
                .animation(HubMotion.animation(HubMotion.panelSpring, reduceMotion: reduceMotion), value: collapsed)
            ProjectDetailView()
                .frame(minWidth: 440, maxWidth: .infinity)
        }
        .navigationTitle(Text("Projets"))
        .sheet(item: $projects.sheet) { sheet in
            switch sheet {
            case .clone: CloneSheet()
            case .addFolder: AddFolderSheet()
            }
        }
        .sheet(item: $projects.pendingRemoval) { request in
            ConfirmSheet(
                title: ProjectText.removalTitle(name: request.name),
                message: ProjectText.removalMessage(
                    name: request.name, folderLabel: request.folderLabel, folderMissing: request.folderMissing, conversations: request.conversations),
                confirmTitle: "Retirer le projet"
            ) { projects.confirmRemoval() }
        }
        .accessibilityIdentifier("projects-section")
    }
}

// MARK: - Liste

struct ProjectListView: View {
    @Environment(AppState.self) private var app
    @FocusState private var searchFocused: Bool
    @FocusState private var listFocused: Bool

    var body: some View {
        Group {
            if app.isProjectListCollapsed {
                CollapsedProjectStrip()
            } else {
                VStack(spacing: 0) {
                    header
                    searchField
                    content
                    footer
                }
            }
        }
        .background(HubColor.listBackground)
        .onChange(of: app.projects.searchFocusTick) { Task { @MainActor in searchFocused = true } }
    }

    private var header: some View {
        HubPaneHeader(Text("Projets")) {
            ProjectListToggleButton()
            AddProjectMenu()
        }
    }

    private var searchField: some View {
        @Bindable var projects = app.projects
        let isEmpty = projects.allProjects.isEmpty
        return HubSearchField(
            isFocused: searchFocused,
            showsClear: !projects.searchText.isEmpty,
            clearLabel: Text("Effacer"),
            onClear: { projects.searchText = "" }
        ) {
            TextField("Rechercher dans les projets", text: $projects.searchText)
                .focused($searchFocused)
                .disabled(isEmpty)
                .onExitCommand {
                    if projects.searchText.isEmpty { listFocused = true } else { projects.searchText = ""; listFocused = true }
                }
                .accessibilityLabel(isEmpty ? Text("Rechercher dans les projets, indisponible : aucun projet") : Text("Rechercher dans les projets"))
                .accessibilityIdentifier("project-search-field")
        }
        .opacity(isEmpty ? 0.6 : 1)
        .padding(.horizontal, HubSpace.s3)
        .padding(.bottom, HubSpace.s2)
    }

    @ViewBuilder
    private var content: some View {
        let projects = app.projects
        if !projects.hasLoaded {
            Spacer()
        } else if projects.allProjects.isEmpty, projects.attempt == nil {
            EmptyStateView(systemImage: "square.stack.3d.up", title: "Aucun projet", message: "Vos projets apparaîtront ici.", compact: true)
                .accessibilityIdentifier("project-list-empty")
        } else if !projects.searchText.isEmpty, projects.summaries.isEmpty {
            EmptyStateView(systemImage: "magnifyingglass", title: "Aucun résultat", message: "Aucun projet ne correspond à « \(projects.searchText) ».", compact: true)
                .accessibilityIdentifier("project-search-empty")
        } else {
            projectList
        }
    }

    private var projectList: some View {
        let projects = app.projects
        return List(selection: Binding<UUID?>(
            get: { projects.selectedID },
            set: { id in Task { await projects.select(id) } }
        )) {
            if let attempt = projects.attempt {
                AttemptRow(attempt: attempt, isSelected: projects.selectedID == attempt.id)
                    .tag(attempt.id)
                    .listRowSeparator(.hidden)
                    .listRowBackground(HubSelectionBackground(.row, isSelected: projects.selectedID == attempt.id))
            }
            ForEach(projects.summaries) { summary in
                ProjectRow(summary: summary, isSelected: projects.selectedID == summary.id)
                    .tag(summary.id)
                    .listRowSeparator(.hidden)
                    .listRowBackground(HubSelectionBackground(.row, isSelected: projects.selectedID == summary.id))
                    .contextMenu { ProjectActionsMenu(projectID: summary.id) }
                    .accessibilityAction(named: Text("Renommer")) { projects.perform(on: summary.id) { $0.beginRename() } }
                    .accessibilityAction(named: Text("Relocaliser")) { projects.perform(on: summary.id) { $0.relocateSelected() } }
                    .accessibilityAction(named: Text("Retirer")) { projects.perform(on: summary.id) { $0.requestRemoval() } }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .focused($listFocused)
        .accessibilityLabel(projects.searchText.isEmpty
            ? Text("Liste des projets")
            : Text("Résultats de recherche, \(projects.summaries.count) projets"))
        .accessibilityIdentifier("project-list")
    }

    private var footer: some View {
        let projects = app.projects
        return HubListFooter {
            if !projects.hasLoaded {
                Text(verbatim: "")
            } else if projects.attempt != nil {
                Text(verbatim: String(localized: "\(projects.allProjects.count) projets") + ", " + String(localized: "1 clonage échoué"))
            } else {
                Text("\(projects.summaries.count) projets")
            }
        }
        .accessibilityIdentifier("project-list-count")
    }
}

/// Menu « + » : Cloner un depot… / Ajouter un dossier existant…. Desactive avec la RAISON dans le nom accessible.
struct AddProjectMenu: View {
    @Environment(AppState.self) private var app

    var body: some View {
        let projects = app.projects
        let enabled = projects.canClone || projects.canAddFolder
        Menu {
            Button("Cloner un dépôt…") { Task { await projects.presentClone() } }
                .disabled(!projects.canClone)
            Button("Ajouter un dossier existant…") { Task { await projects.addExistingFolder() } }
                .disabled(!projects.canAddFolder)
        } label: {
            HubIconLabel(Text("Ajouter un projet"), systemImage: "plus")
        }
        // `.borderlessButton` ignore le cadre de l'etiquette : le menu prend la forme d'un bouton pour recevoir la cible de 32 pt.
        .menuStyle(.button)
        .buttonStyle(.hubIcon(.primary))
        .menuIndicator(.hidden)
        .fixedSize()
        .disabled(!enabled)
        .help(projects.addUnavailableReason.map { Text(verbatim: $0) } ?? Text("Ajouter un projet"))
        .accessibilityLabel(projects.addUnavailableReason.map { Text("Ajouter un projet. \($0)") } ?? Text("Ajouter un projet"))
        .accessibilityIdentifier("add-project")
    }
}

/// Actions d'un projet (menu contextuel d'une ligne) : agissent sur le projet de la ligne.
struct ProjectActionsMenu: View {
    @Environment(AppState.self) private var app
    let projectID: UUID

    var body: some View {
        let projects = app.projects
        let summary = projects.allProjects.first { $0.id == projectID }
        let ready = summary?.project.cloneState == .ready
        Button("Nouvelle conversation dans ce projet") { projects.perform(on: projectID) { $0.newConversationInSelectedProject() } }
            .disabled(!ready || !projects.canCreateConversation())
        Button("Afficher dans le Finder") { projects.perform(on: projectID) { $0.revealSelectedInFinder() } }
            .disabled(!(ready && summary?.project.folderState == .available))
        Divider()
        Button("Renommer le projet…") { projects.perform(on: projectID) { $0.beginRename() } }
            .disabled(!ready)
        Button("Relocaliser…") { projects.perform(on: projectID) { $0.relocateSelected() } }
            .disabled(!ready)
        Button(summary?.project.cloneState == .cloning ? "Annuler le clonage" : "Retirer le projet…", role: .destructive) {
            projects.perform(on: projectID) { $0.requestRemoval() }
        }
    }
}

struct ProjectListToggleButton: View {
    @Environment(AppState.self) private var app

    var body: some View {
        let collapsed = app.isProjectListCollapsed
        Toggle(isOn: Binding(get: { collapsed }, set: { _ in app.toggleCurrentList() })) {
            HubIconLabel(
                Text(LocalizedStringKey(collapsed ? "Développer la liste des projets" : "Réduire la liste des projets")),
                systemImage: "sidebar.left")
        }
        .toggleStyle(.button)
        .buttonStyle(.hubIcon())
        .help(Text(LocalizedStringKey(collapsed ? "Développer la liste des projets (⌥⌘L)" : "Réduire la liste des projets (⌥⌘L)")))
        .accessibilityHint(Text(verbatim: "⌥⌘L"))
        .accessibilityIdentifier("project-list-toggle")
    }
}

// MARK: - Lignes

struct ProjectRow: View {
    @Environment(AppState.self) private var app
    @Environment(\.backgroundProminence) private var prominence
    let summary: ProjectSummary
    var isSelected = false

    private var onSelection: Bool { prominence == .increased }
    private var project: ProjectSnapshot { summary.project }

    var body: some View {
        let projects = app.projects
        let percent: Int? = projects.cloneRun?.projectID == summary.id ? projects.cloneRun?.progress?.percent : nil
        HubListRow(title: project.name, isSelected: isSelected) {
            stateLabel(percent: percent)
        } content: {
            Text(verbatim: project.folderLabel)
                .hubFont(HubFont.rowPath)
                .hubRowForeground(HubColor.ink2)
                .lineLimit(1)
                .truncationMode(.middle)
                .help(project.folderPath)       // chemin complet : infobulle seulement (survol)
            secondaryLine(percent: percent)
            if project.cloneState == .cloning {
                if let percent {
                    ProgressView(value: Double(percent), total: 100)
                        // Teinte d'accentuation du systeme (D1) ; `onAccent` sur une ligne deja remplie par elle.
                        .tint(onSelection ? HubColor.onAccent : nil)
                        .accessibilityHidden(true)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: ProjectText.rowAccessibilityLabel(summary, cloningPercent: percent)))
        .accessibilityIdentifier("project-row")
    }

    @ViewBuilder
    private func stateLabel(percent: Int?) -> some View {
        switch (project.cloneState, project.folderState) {
        case (.cloning, _):
            HStack(spacing: HubSpace.s1) {
                HubRunningDot()
                Text(percent.map { String(localized: "Clonage… \($0) %") } ?? String(localized: "Clonage…"))
            }
            .hubFont(HubFont.caption.weight(.semibold))
            .hubRowForeground(HubColor.accentText)
        case (.failed, _), (.interrupted, _):
            RowState(title: Text("Échec"), systemImage: "xmark.octagon", color: HubColor.err)
        case (.ready, .missing):
            RowState(title: Text("Dossier introuvable"), systemImage: "exclamationmark.triangle", color: HubColor.warn)
        case (.ready, .available):
            EmptyView()
        }
    }

    @ViewBuilder
    private func secondaryLine(percent: Int?) -> some View {
        let text: String = switch project.cloneState {
        case .cloning: String(localized: "Clonage en cours")
        case .failed, .interrupted: String(localized: "Clonage non terminé")
        case .ready: "\(ProjectText.repositoryLabel(project)) · \(ProjectText.conversationCount(summary.conversationCount))"
        }
        // Nom de depot proportionnel, nombre de conversations tabulaire.
        Text(HubFont.tabularDigits(text, in: HubFont.caption))
            .hubFont(HubFont.caption.proportional())
            .hubRowForeground(HubColor.ink3)
            .lineLimit(1)
            .truncationMode(.tail)
            .help(Text(verbatim: text))
    }
}

/// Etat d'une ligne : forme (icone) ET libelle, jamais la couleur seule.
private struct RowState: View {
    let title: Text
    let systemImage: String
    let color: Color

    var body: some View {
        HStack(spacing: HubSpace.s1) {
            Image(systemName: systemImage)
            title
        }
        .hubFont(HubFont.caption.weight(.semibold))
        .hubRowForeground(color)
        .lineLimit(1)
    }
}

/// Ligne locale d'un essai de clonage termine sans projet (echec, annulation) : « ⊗ Echec » / « Clonage annule ».
struct AttemptRow: View {
    let attempt: CloneAttempt
    var isSelected = false

    var body: some View {
        let cancelled: Bool = { if case .failed(.cancelled, _) = attempt.problem { true } else { false } }()
        let destination = attempt.parentLabel + "/" + attempt.folderName
        HubListRow(title: attempt.name, isSelected: isSelected) {
            if cancelled {
                RowState(title: Text("Annulé"), systemImage: "info.circle", color: HubColor.ink2)
            } else {
                RowState(title: Text("Échec"), systemImage: "xmark.octagon", color: HubColor.err)
            }
        } content: {
            Text(verbatim: destination)
                .hubFont(HubFont.rowPath)
                .hubRowForeground(HubColor.ink2)
                .lineLimit(1)
                .truncationMode(.middle)
                .help(Text(verbatim: destination))
            Text("Clonage non terminé")
                .hubFont(HubFont.caption.proportional())
                .hubRowForeground(HubColor.ink3)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(attempt.name), \(attempt.repository.owner)/\(attempt.repository.name). \(cancelled ? String(localized: "Clonage annulé") : String(localized: "Échec du clonage"))"))
        .accessibilityIdentifier("attempt-row")
    }
}

// MARK: - Bande reduite (56 pt)

struct CollapsedProjectStrip: View {
    @Environment(AppState.self) private var app

    var body: some View {
        let projects = app.projects
        VStack(spacing: HubSpace.s2) {
            ProjectListToggleButton()
            AddProjectMenu()
            Button { app.revealCurrentSearch() } label: {
                // Symbole masque (le libelle est pose sur le bouton) : sinon SwiftUI tire de son nom un identifiant automatique que
                // ce bouton n'avait pas.
                Label { Text("Rechercher dans les projets") } icon: { Image(systemName: "magnifyingglass").accessibilityHidden(true) }
                    .labelStyle(.iconOnly)
            }
            .buttonStyle(.hubIcon())
            .disabled(projects.allProjects.isEmpty)
            .help(Text("Rechercher dans les projets (⌘F)"))
            .accessibilityLabel(projects.allProjects.isEmpty ? Text("Rechercher dans les projets, indisponible : aucun projet") : Text("Rechercher dans les projets"))
            Divider().padding(.horizontal, HubSpace.s3)
            ScrollView {
                LazyVStack(spacing: HubSpace.s2) {
                    ForEach(projects.summaries) { ProjectBadge(summary: $0, isSelected: projects.selectedID == $0.id) }
                }
                .padding(.vertical, HubSpace.s1)
                .frame(maxWidth: .infinity)
            }
            .scrollIndicators(.hidden)
            .accessibilityLabel(Text("Liste des projets"))
            .accessibilityIdentifier("project-strip")
        }
        .padding(.top, HubSpace.s2)
        .frame(width: ConversationListLayout.collapsedWidth)
        .frame(maxHeight: .infinity, alignment: .top)
    }
}

/// Pastille d'un projet (`HubRailPill`). Avertissement = triangle et contour ; echec = octogone ; clonage = point (fixe sous Reduce
/// Motion).
struct ProjectBadge: View {
    @Environment(AppState.self) private var app
    let summary: ProjectSummary
    let isSelected: Bool

    static func indicator(clone: ProjectCloneState, folder: ProjectFolderState) -> HubRailIndicator? {
        switch (clone, folder) {
        case (.cloning, _): .running
        case (.failed, _), (.interrupted, _): .error
        case (.ready, .missing): .warning
        case (.ready, .available): nil
        }
    }

    var body: some View {
        HubRailPill(
            initial: Text(ConversationBadgeText.initial(of: summary.project.name)),
            isSelected: isSelected,
            indicator: Self.indicator(clone: summary.project.cloneState, folder: summary.project.folderState),
            action: select
        )
        .help(Text(verbatim: summary.project.name))
        .contextMenu { ProjectActionsMenu(projectID: summary.id) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: ProjectText.badgeAccessibilityLabel(summary)))
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
        // `children: .ignore` remplace l'element du bouton, action comprise : la pression est rendue a VoiceOver (C15).
        .accessibilityAction { select() }
        .accessibilityIdentifier("project-badge")
    }

    /// Clic et pression d'accessibilite.
    private func select() {
        Task { await app.projects.select(summary.id) }
    }
}
