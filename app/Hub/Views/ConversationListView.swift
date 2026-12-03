import SwiftUI
import HubCore
import HubDesign

struct ConversationListView: View {
    @Environment(AppState.self) private var app
    @FocusState private var searchFocused: Bool
    @FocusState private var listFocused: Bool

    var body: some View {
        @Bindable var chat = app.chat
        Group {
            if app.isConversationListCollapsed {
                CollapsedConversationStrip()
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
        // Apres reouverture depuis la bande, le champ n'existe qu'au prochain cycle de mise a jour.
        .onChange(of: chat.searchFocusTick) { Task { @MainActor in searchFocused = true } }
    }

    private var header: some View {
        HubPaneHeader(Text("Conversations")) {
            ConversationListToggleButton()
            NewConversationButton()
        }
    }

    private var searchField: some View {
        @Bindable var chat = app.chat
        return HubSearchField(
            isFocused: searchFocused,
            showsClear: !chat.searchText.isEmpty,
            clearLabel: Text("Effacer"),
            onClear: { chat.searchText = "" }
        ) {
            TextField("Rechercher dans les conversations", text: $chat.searchText)
                .focused($searchFocused)
                .onExitCommand {
                    if chat.searchText.isEmpty { listFocused = true } else { chat.searchText = ""; listFocused = true }
                }
                .accessibilityIdentifier("search-field")
        }
        .padding(.horizontal, HubSpace.s3)
        .padding(.bottom, HubSpace.s2)
    }

    @ViewBuilder
    private var content: some View {
        @Bindable var chat = app.chat
        if chat.showsSkeleton {
            // Affiche par le modele au-dela de 200 ms seulement.
            HubSkeleton()
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Chargement des conversations")
                .accessibilityIdentifier("list-skeleton")
        } else if chat.isSearching {
            if let results = chat.searchResults {
                if results.isEmpty {
                    EmptyStateView(
                        systemImage: "magnifyingglass",
                        title: "Aucun résultat",
                        message: "Aucune conversation ne correspond à « \(chat.searchText) ».",
                        compact: true
                    )
                    .accessibilityIdentifier("search-empty")
                } else {
                    conversationList(results.map { ($0.conversation, $0.snippet) })
                        .accessibilityLabel("Résultats de recherche, \(results.count) conversations")
                }
            } else {
                Spacer()
            }
        } else if chat.hasLoadedList, chat.conversations.isEmpty {
            EmptyStateView(
                systemImage: "bubble.left.and.bubble.right",
                title: "Aucune conversation",
                message: "Vos conversations apparaîtront ici.",
                compact: true
            )
            .accessibilityIdentifier("list-empty")
        } else {
            conversationList(chat.conversations.map { ($0, nil) })
                .accessibilityLabel("Liste des conversations")
        }
    }

    private func conversationList(_ rows: [(ConversationSummary, String?)]) -> some View {
        @Bindable var chat = app.chat
        return List(selection: Binding<UUID?>(
            get: { chat.selectedID },
            set: { id in Task { await chat.select(id) } }
        )) {
            ForEach(rows, id: \.0.id) { summary, snippet in
                let tag = app.projects.tag(forConversation: summary.id)
                ConversationRow(summary: summary, modelName: chat.modelName(for: summary), snippet: snippet, projectTag: tag,
                                isSelected: chat.selectedID == summary.id)
                    .tag(summary.id)
                    .listRowSeparator(.hidden)
                    .listRowBackground(HubSelectionBackground(.row, isSelected: chat.selectedID == summary.id))
                    .contextMenu {
                        ConversationProjectMenuItems(conversationID: summary.id)
                        Divider()
                        Button("Supprimer…", role: .destructive) { chat.requestDeletion(of: summary.id) }
                    }
                    .accessibilityAction(named: Text("Rattacher à un projet")) { app.projects.pickerConversationID = summary.id }
                    .accessibilityAction(named: Text("Détacher du projet")) { app.projects.detach(conversation: summary.id) }
                    .accessibilityAction(named: Text("Supprimer")) { chat.requestDeletion(of: summary.id) }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .focused($listFocused)
        .accessibilityIdentifier("conversation-list")
    }

    private var footer: some View {
        let chat = app.chat
        let count = chat.isSearching ? (chat.searchResults?.count ?? 0) : chat.conversations.count
        return HubListFooter {
            if !chat.hasLoadedList {
                Text(verbatim: "")
            } else if chat.isSearching {
                Text("\(count) résultats")
            } else {
                Text("\(count) conversations")
            }
        }
        .accessibilityIdentifier("list-count")
    }
}

struct ConversationRow: View {
    let summary: ConversationSummary
    let modelName: String
    let snippet: String?
    var projectTag: ProjectTag?
    var isSelected = false

    var body: some View {
        HubListRow(title: summary.title, isSelected: isSelected) {
            Text(RelativeDay.short(summary.updatedAt))
                .hubFont(HubFont.caption)
                .hubRowForeground(HubColor.ink3)
        } content: {
            let preview = snippet ?? summary.preview
            if !preview.isEmpty {
                Text(preview)
                    .hubFont(HubFont.callout)
                    .hubRowForeground(HubColor.ink2)
                    .lineLimit(2)
            }
            HStack(spacing: HubMetrics.rowFooterSpacing) {
                HubProviderDot(HubProviderKind(summary.providerID))
                Text(modelName)
                    .hubFont(HubFont.caption.proportional())
                    .hubRowForeground(HubColor.ink3)
                if let projectTag { ProjectTagView(tag: projectTag) }
            }
            .padding(.top, HubMetrics.rowFooterTopPadding)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: ConversationRow.accessibilityLabel(
            summary: summary, modelName: modelName, snippet: snippet, projectTag: projectTag)))
        .accessibilityIdentifier("conversation-row")
    }
}

extension ConversationRow {
    /// « {Titre}, {modele}, {date}, projet {Nom}. {apercu} » (segment « projet » omis si aucun ; « , dossier introuvable » si besoin).
    static func accessibilityLabel(summary: ConversationSummary, modelName: String, snippet: String?, projectTag: ProjectTag?) -> String {
        var head = "\(summary.title), \(modelName), \(RelativeDay.long(summary.updatedAt))"
        if let projectTag { head += ", " + projectTag.accessibilitySegment }
        return head + ". " + (snippet ?? summary.preview)
    }
}

/// Etiquette de projet : icone + texte (jamais la couleur seule), nom tronque a 1 ligne ; avertissement a la place de l'icone si le dossier est introuvable.
struct ProjectTagView: View {
    let tag: ProjectTag

    var body: some View {
        // `HubTag` est masquee a VoiceOver (lue dans la ligne : « ..., projet {Nom} ») et suit seule la selection systeme.
        HubTag(Text(verbatim: tag.name), tone: tag.folderMissing ? .warning : .project)
            .lineLimit(1)
            .truncationMode(.tail)
            .frame(maxWidth: 140, alignment: .leading)
            .help(Text(verbatim: tag.name))
    }
}

/// « Rattacher a un projet » (sous-menu : les 8 projets les plus recents + « Choisir un autre projet… ») et « Detacher du projet ».
struct ConversationProjectMenuItems: View {
    @Environment(AppState.self) private var app
    let conversationID: UUID

    var body: some View {
        let projects = app.projects
        let tag = projects.tag(forConversation: conversationID)
        Menu("Rattacher à un projet") {
            ForEach(projects.recentProjects) { summary in
                Button {
                    projects.attach(conversation: conversationID, to: summary)
                } label: {
                    if tag?.projectID == summary.id {
                        Label(summary.project.name, systemImage: "checkmark")
                    } else if summary.project.folderState == .missing {
                        Label("\(summary.project.name) (dossier introuvable)", systemImage: "exclamationmark.triangle")
                    } else {
                        Text(verbatim: summary.project.name)
                    }
                }
            }
            if !projects.recentProjects.isEmpty { Divider() }
            Button("Choisir un autre projet…") { projects.pickerConversationID = conversationID }
        }
        .disabled(projects.recentProjects.isEmpty)
        Button("Détacher du projet") { projects.detach(conversation: conversationID) }
            .disabled(tag == nil)
    }
}

/// Libelles de date : heure aujourd'hui, « Hier », sinon jour et mois.
enum RelativeDay {
    static func short(_ date: Date, now: Date = .now, calendar: Calendar = .current) -> String {
        if calendar.isDate(date, inSameDayAs: now) { return date.formatted(date: .omitted, time: .shortened) }
        if calendar.isDate(date, inSameDayAs: calendar.date(byAdding: .day, value: -1, to: now) ?? now) {
            return String(localized: "Hier")
        }
        return date.formatted(.dateTime.day().month(.abbreviated))
    }

    static func long(_ date: Date) -> String { date.formatted(date: .abbreviated, time: .shortened) }
}

/// « Nouvelle conversation » : en-tete de la liste et bande reduite.
private struct NewConversationButton: View {
    @Environment(AppState.self) private var app

    var body: some View {
        let chat = app.chat
        Button { chat.newConversation() } label: {
            HubIconLabel(Text("Nouvelle conversation"), systemImage: "square.and.pencil")
        }
        .buttonStyle(.hubIcon(.primary))
        .disabled(!chat.canStartConversation)
        .help(chat.canStartConversation ? Text("Nouvelle conversation (⌘N)") : Text("Ajoutez d’abord une clé d’API"))
        .accessibilityLabel("Nouvelle conversation")
        .accessibilityHint(chat.canStartConversation ? Text(verbatim: "⌘N") : Text("Ajoutez d’abord une clé d’API"))
        .accessibilityIdentifier("new-conversation")
    }
}

/// Bouton d'en-tete a bascule (icone `sidebar.left`) : reduit / developpe la liste. Indice ⌥⌘L.
struct ConversationListToggleButton: View {
    @Environment(AppState.self) private var app

    var body: some View {
        let collapsed = app.isConversationListCollapsed
        Toggle(isOn: Binding(get: { collapsed }, set: { _ in app.toggleConversationList() })) {
            HubIconLabel(
                Text(LocalizedStringKey(collapsed ? "Développer la liste des conversations" : "Réduire la liste des conversations")),
                systemImage: "sidebar.left")
        }
        .toggleStyle(.button)
        .buttonStyle(.hubIcon())
        .help(Text(LocalizedStringKey(collapsed ? "Développer la liste des conversations (⌥⌘L)" : "Réduire la liste des conversations (⌥⌘L)")))
        .accessibilityHint(Text(verbatim: "⌥⌘L"))
        .accessibilityIdentifier("conversation-list-toggle")
    }
}

/// Bande de 56 pt : bascule, Nouvelle, Rechercher, puis une pastille par conversation (meme ordre que la liste, filtre applique).
struct CollapsedConversationStrip: View {
    @Environment(AppState.self) private var app

    var body: some View {
        let chat = app.chat
        VStack(spacing: HubSpace.s2) {
            ConversationListToggleButton()
            NewConversationButton()
            Button { app.revealSearch() } label: {
                HubIconLabel(Text("Rechercher dans les conversations"), systemImage: "magnifyingglass")
            }
            .buttonStyle(.hubIcon(chat.isSearching ? .primary : .secondary))
            .help(Text("Rechercher dans les conversations (⌘F)"))
            .accessibilityLabel("Rechercher dans les conversations")
            .accessibilityIdentifier("search-button")
            Divider().padding(.horizontal, HubSpace.s3)
            ScrollView {
                LazyVStack(spacing: HubSpace.s2) {
                    ForEach(chat.isSearching ? (chat.searchResults ?? []).map(\.conversation) : chat.conversations) { summary in
                        ConversationBadge(
                            summary: summary,
                            modelName: chat.modelName(for: summary),
                            state: chat.badgeState(for: summary.id),
                            isSelected: chat.selectedID == summary.id
                        )
                    }
                }
                .padding(.vertical, HubSpace.s1)
                .frame(maxWidth: .infinity)
            }
            .scrollIndicators(.hidden)
            .accessibilityLabel(chat.isSearching ? Text("Résultats de recherche, \((chat.searchResults ?? []).count) conversations") : Text("Liste des conversations"))
            .accessibilityIdentifier("conversation-strip")
        }
        .padding(.top, HubSpace.s2)
        .frame(width: ConversationListLayout.collapsedWidth)
        .frame(maxHeight: .infinity, alignment: .top)
    }
}

/// Pastille d'une conversation (`HubRailPill`) : selection = fond + contour ; indicateur de generation / erreur.
struct ConversationBadge: View {
    @Environment(AppState.self) private var app
    let summary: ConversationSummary
    let modelName: String
    let state: ConversationBadgeState
    let isSelected: Bool

    /// Echec : octogone, le triangle est reserve aux avertissements (PA-20, SPEC D19).
    static func indicator(for state: ConversationBadgeState) -> HubRailIndicator? {
        switch state {
        case .normal: nil
        case .generating: .running
        case .failed: .error
        }
    }

    var body: some View {
        let tag = app.projects.tag(forConversation: summary.id)
        HubRailPill(
            initial: Text(ConversationBadgeText.initial(of: summary.title)),
            isSelected: isSelected,
            indicator: Self.indicator(for: state),
            action: select
        )
        .help(Text(verbatim: tag.map { "\(summary.title), \($0.accessibilitySegment)" } ?? summary.title))
        .contextMenu {
            ConversationProjectMenuItems(conversationID: summary.id)
            Divider()
            Button("Supprimer…", role: .destructive) { app.chat.requestDeletion(of: summary.id) }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: ConversationBadgeText.accessibilityLabel(
            title: summary.title, modelName: modelName, date: RelativeDay.long(summary.updatedAt), state: state,
            projectSegment: tag?.accessibilitySegment)))
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
        // `children: .ignore` remplace l'element du bouton, action comprise : la pression est rendue a VoiceOver (C15).
        .accessibilityAction { select() }
        .accessibilityAction(named: Text("Supprimer")) { app.chat.requestDeletion(of: summary.id) }
        .accessibilityIdentifier("conversation-badge")
    }

    /// Clic et pression d'accessibilite.
    private func select() {
        Task { await app.chat.select(summary.id) }
    }
}
