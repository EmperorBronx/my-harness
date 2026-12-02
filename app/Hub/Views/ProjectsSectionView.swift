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
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: collapsed)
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
        .background(Theme.listBackground)
        .onChange(of: app.projects.searchFocusTick) { Task { @MainActor in searchFocused = true } }
    }

    private var header: some View {
        HStack {
            Text("Projets")
                .font(.headline)
                .foregroundStyle(Theme.ink)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            ProjectListToggleButton()
            AddProjectMenu()
        }
        .padding(.horizontal, 12)
        .frame(height: 44)
    }

    private var searchField: some View {
        @Bindable var projects = app.projects
        let isEmpty = projects.allProjects.isEmpty
        return HStack(spacing: 6) {
            Image(systemName: "magnifyingglass").foregroundStyle(Theme.ink3).accessibilityHidden(true)
            TextField("Rechercher dans les projets", text: $projects.searchText)
                .textFieldStyle(.plain)
                .focused($searchFocused)
                .disabled(isEmpty)
                .onExitCommand {
                    if projects.searchText.isEmpty { listFocused = true } else { projects.searchText = ""; listFocused = true }
                }
                .accessibilityLabel(isEmpty ? Text("Rechercher dans les projets, indisponible : aucun projet") : Text("Rechercher dans les projets"))
                .accessibilityIdentifier("project-search-field")
            if !projects.searchText.isEmpty {
                Button { projects.searchText = "" } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(Theme.ink3)
                        .frame(width: 28, height: 28)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Effacer")
                .help("Effacer")
            }
        }
        .padding(.horizontal, 8)
        .frame(height: 28)
        .background(Theme.elevated, in: RoundedRectangle(cornerRadius: Theme.Radius.small))
        .overlay(RoundedRectangle(cornerRadius: Theme.Radius.small).strokeBorder(searchFocused ? Theme.focusRing : Theme.fieldBorder, lineWidth: searchFocused ? 2 : 1))
        .opacity(isEmpty ? 0.6 : 1)
        .padding(.horizontal, 12)
        .padding(.bottom, 8)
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
                AttemptRow(attempt: attempt)
                    .tag(attempt.id)
                    .listRowSeparator(.hidden)
                    .listRowBackground(ConversationSelectionBackground(isSelected: projects.selectedID == attempt.id))
            }
            ForEach(projects.summaries) { summary in
                ProjectRow(summary: summary)
                    .tag(summary.id)
                    .listRowSeparator(.hidden)
                    .listRowBackground(ConversationSelectionBackground(isSelected: projects.selectedID == summary.id))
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
        return Group {
            if !projects.hasLoaded {
                Text(verbatim: "")
            } else if projects.attempt != nil {
                Text(verbatim: String(localized: "\(projects.allProjects.count) projets") + ", " + String(localized: "1 clonage échoué"))
            } else {
                Text("\(projects.summaries.count) projets")
            }
        }
        .font(.caption)
        .foregroundStyle(Theme.ink3)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12)
        .frame(height: 28)
        .overlay(alignment: .top) { Rectangle().fill(Theme.separator).frame(height: 1) }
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
            Image(systemName: "plus")
                .foregroundStyle(enabled ? Theme.accentText : Theme.ink3)
                .frame(width: 28, height: 28)
                .contentShape(Rectangle())
        }
        .menuStyle(.borderlessButton)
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
            Label {
                Text(LocalizedStringKey(collapsed ? "Développer la liste des projets" : "Réduire la liste des projets"))
            } icon: { Image(systemName: "sidebar.left") }
            .labelStyle(.iconOnly)
            .foregroundStyle(Theme.ink2)
            .frame(width: 28, height: 28)
            .contentShape(Rectangle())
        }
        .toggleStyle(.button)
        .buttonStyle(.borderless)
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

    private var onSelection: Bool { prominence == .increased }
    private var project: ProjectSnapshot { summary.project }

    var body: some View {
        let projects = app.projects
        let percent: Int? = projects.cloneRun?.projectID == summary.id ? projects.cloneRun?.progress?.percent : nil
        VStack(alignment: .leading, spacing: 3) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(project.name)
                    .font(.headline)
                    .foregroundStyle(onSelection ? Theme.onAccent : Theme.ink)
                    .lineLimit(1)
                    .truncationMode(.tail)
                Spacer(minLength: 4)
                stateLabel(percent: percent)
            }
            Text(verbatim: project.folderLabel)
                .font(.caption)
                .foregroundStyle(onSelection ? Theme.onAccent.opacity(0.9) : Theme.ink2)
                .lineLimit(1)
                .truncationMode(.middle)
                .help(project.folderPath)       // chemin complet : infobulle seulement (survol)
            secondaryLine(percent: percent)
            if project.cloneState == .cloning {
                if let percent {
                    ProgressView(value: Double(percent), total: 100)
                        .tint(Theme.accent)
                        .accessibilityHidden(true)
                }
            }
        }
        .padding(.vertical, 4)
        .padding(.horizontal, 6)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: ProjectText.rowAccessibilityLabel(summary, cloningPercent: percent)))
        .accessibilityIdentifier("project-row")
    }

    @ViewBuilder
    private func stateLabel(percent: Int?) -> some View {
        let color = onSelection ? Theme.onAccent : nil as Color?
        switch (project.cloneState, project.folderState) {
        case (.cloning, _):
            HStack(spacing: 4) {
                HubRunningDot()
                Text(percent.map { String(localized: "Clonage… \($0) %") } ?? String(localized: "Clonage…"))
            }
            .font(.caption.weight(.semibold))
            .foregroundStyle(color ?? Theme.accentText)
        case (.failed, _), (.interrupted, _):
            Label("Échec", systemImage: "xmark.octagon")
                .font(.caption.weight(.semibold))
                .foregroundStyle(color ?? Theme.err)
        case (.ready, .missing):
            Label("Dossier introuvable", systemImage: "exclamationmark.triangle")
                .font(.caption.weight(.semibold))
                .foregroundStyle(color ?? Theme.warn)
                .lineLimit(1)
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
        Text(verbatim: text)
            .font(.caption)
            .foregroundStyle(onSelection ? Theme.onAccent.opacity(0.9) : Theme.ink3)
            .lineLimit(1)
            .truncationMode(.tail)
    }
}

/// Ligne locale d'un essai de clonage termine sans projet (echec, annulation) : « ⊗ Echec » / « Clonage annule ».
struct AttemptRow: View {
    @Environment(\.backgroundProminence) private var prominence
    let attempt: CloneAttempt
    private var onSelection: Bool { prominence == .increased }

    var body: some View {
        let cancelled: Bool = { if case .failed(.cancelled, _) = attempt.problem { true } else { false } }()
        VStack(alignment: .leading, spacing: 3) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(attempt.name).font(.headline).foregroundStyle(onSelection ? Theme.onAccent : Theme.ink).lineLimit(1)
                Spacer(minLength: 4)
                if cancelled {
                    Label("Annulé", systemImage: "info.circle").font(.caption.weight(.semibold)).foregroundStyle(onSelection ? Theme.onAccent : Theme.ink2)
                } else {
                    Label("Échec", systemImage: "xmark.octagon").font(.caption.weight(.semibold)).foregroundStyle(onSelection ? Theme.onAccent : Theme.err)
                }
            }
            Text(verbatim: attempt.parentLabel + "/" + attempt.folderName)
                .font(.caption).foregroundStyle(onSelection ? Theme.onAccent.opacity(0.9) : Theme.ink2).lineLimit(1).truncationMode(.middle)
            Text("Clonage non terminé").font(.caption).foregroundStyle(onSelection ? Theme.onAccent.opacity(0.9) : Theme.ink3)
        }
        .padding(.vertical, 4)
        .padding(.horizontal, 6)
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
        VStack(spacing: 8) {
            ProjectListToggleButton()
            AddProjectMenu()
            Button { app.revealCurrentSearch() } label: {
                Label("Rechercher dans les projets", systemImage: "magnifyingglass")
                    .labelStyle(.iconOnly)
                    .foregroundStyle(projects.allProjects.isEmpty ? Theme.ink3 : Theme.ink2)
                    .frame(width: 28, height: 28)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .disabled(projects.allProjects.isEmpty)
            .help(Text("Rechercher dans les projets (⌘F)"))
            .accessibilityLabel(projects.allProjects.isEmpty ? Text("Rechercher dans les projets, indisponible : aucun projet") : Text("Rechercher dans les projets"))
            Divider().padding(.horizontal, 12)
            ScrollView {
                LazyVStack(spacing: 8) {
                    ForEach(projects.summaries) { ProjectBadge(summary: $0, isSelected: projects.selectedID == $0.id) }
                }
                .padding(.vertical, 4)
                .frame(maxWidth: .infinity)
            }
            .scrollIndicators(.hidden)
            .accessibilityLabel(Text("Liste des projets"))
            .accessibilityIdentifier("project-strip")
        }
        .padding(.top, 8)
        .frame(width: ConversationListLayout.collapsedWidth)
        .frame(maxHeight: .infinity, alignment: .top)
    }
}

/// Pastille de 32 pt. Selection = fond + contour ; avertissement = triangle ; clonage = point fixe sous Reduce Motion.
struct ProjectBadge: View {
    @Environment(AppState.self) private var app
    @Environment(\.colorSchemeContrast) private var contrast
    let summary: ProjectSummary
    let isSelected: Bool

    var body: some View {
        let size = ConversationListLayout.badgeSize
        let highContrast = contrast == .increased
        Button {
            Task { await app.projects.select(summary.id) }
        } label: {
            Text(ConversationBadgeText.initial(of: summary.project.name))
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Theme.ink)
                .frame(width: size, height: size)
                .background(isSelected ? Theme.selectionStrong : Theme.fieldMuted, in: Circle())
                .overlay(
                    Circle().strokeBorder(
                        isSelected ? (highContrast ? Theme.ink : Theme.accent) : Theme.separatorStrong,
                        lineWidth: isSelected ? 2 : (highContrast ? 1.5 : 1))
                )
                .overlay(alignment: .bottomTrailing) { indicator.offset(x: 3, y: 3) }
                .frame(width: 44, height: 40)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(Text(verbatim: summary.project.name))
        .contextMenu { ProjectActionsMenu(projectID: summary.id) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: ProjectText.badgeAccessibilityLabel(summary)))
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
        .accessibilityIdentifier("project-badge")
    }

    @ViewBuilder
    private var indicator: some View {
        switch (summary.project.cloneState, summary.project.folderState) {
        case (.cloning, _):
            HubRunningDot(size: 10, cutout: Theme.listBackground)       // Reduce Motion : point fixe
        case (.failed, _), (.interrupted, _):
            Image(systemName: "xmark.octagon.fill").font(.system(size: 11)).foregroundStyle(Theme.err)
                .background(Circle().fill(Theme.listBackground).padding(-2))
        case (.ready, .missing):
            Image(systemName: "exclamationmark.triangle.fill").font(.system(size: 11)).foregroundStyle(Theme.warn)
                .background(Circle().fill(Theme.listBackground).padding(-2))
        case (.ready, .available):
            EmptyView()
        }
    }
}
