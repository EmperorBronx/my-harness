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
        .background(Theme.listBackground)
        // Apres reouverture depuis la bande, le champ n'existe qu'au prochain cycle de mise a jour.
        .onChange(of: chat.searchFocusTick) { Task { @MainActor in searchFocused = true } }
    }

    private var header: some View {
        @Bindable var chat = app.chat
        return HStack {
            Text("Conversations")
                .font(.headline)
                .foregroundStyle(Theme.ink)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            ConversationListToggleButton()
            Button {
                chat.newConversation()
            } label: {
                Label("Nouvelle conversation", systemImage: "square.and.pencil")
                    .labelStyle(.iconOnly)
                    .foregroundStyle(chat.canStartConversation ? Theme.accentText : Theme.ink3)
                    .frame(width: 28, height: 28)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .disabled(!chat.canStartConversation)
            .help(chat.canStartConversation ? Text("Nouvelle conversation (⌘N)") : Text("Ajoutez d’abord une clé d’API"))
            .accessibilityLabel("Nouvelle conversation")
            .accessibilityHint(chat.canStartConversation ? Text(verbatim: "⌘N") : Text("Ajoutez d’abord une clé d’API"))
            .accessibilityIdentifier("new-conversation")
        }
        .padding(.horizontal, 12)
        .frame(height: 44)
    }

    private var searchField: some View {
        @Bindable var chat = app.chat
        return HStack(spacing: 6) {
            Image(systemName: "magnifyingglass").foregroundStyle(Theme.ink3).accessibilityHidden(true)
            TextField("Rechercher dans les conversations", text: $chat.searchText)
                .textFieldStyle(.plain)
                .focused($searchFocused)
                .onExitCommand {
                    if chat.searchText.isEmpty { listFocused = true } else { chat.searchText = ""; listFocused = true }
                }
                .accessibilityIdentifier("search-field")
            if !chat.searchText.isEmpty {
                Button {
                    chat.searchText = ""
                } label: {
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
        .padding(.horizontal, 12)
        .padding(.bottom, 8)
    }

    @ViewBuilder
    private var content: some View {
        @Bindable var chat = app.chat
        if chat.showsSkeleton {
            SkeletonList()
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
                ConversationRow(summary: summary, modelName: chat.modelName(for: summary), snippet: snippet, projectTag: tag)
                    .tag(summary.id)
                    .listRowSeparator(.hidden)
                    .listRowBackground(ConversationSelectionBackground(isSelected: chat.selectedID == summary.id))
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
        return Group {
            if !chat.hasLoadedList {
                Text(verbatim: "")
            } else if chat.isSearching {
                Text("\(count) résultats")
            } else {
                Text("\(count) conversations")
            }
        }
        .font(.caption)
        .foregroundStyle(Theme.ink3)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12)
        .frame(height: 28)
        .overlay(alignment: .top) { Rectangle().fill(Theme.separator).frame(height: 1) }
        .accessibilityIdentifier("list-count")
    }
}

/// Conversation active : teinte prune + barre ambre a gauche (decorative ; l'etat de selection est porte par la liste).
struct ConversationSelectionBackground: View {
    let isSelected: Bool

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.Radius.medium)
        if isSelected {
            shape.fill(Theme.selection)
                .overlay(alignment: .leading) {
                    Capsule().fill(Theme.amber).frame(width: 3).padding(.vertical, 8).padding(.leading, 1)
                }
                .overlay(shape.strokeBorder(Theme.accent.opacity(0.22), lineWidth: 0.5))
                .padding(.horizontal, 4)
        } else {
            Color.clear
        }
    }
}

struct ConversationRow: View {
    let summary: ConversationSummary
    let modelName: String
    let snippet: String?
    var projectTag: ProjectTag?
    @Environment(\.backgroundProminence) private var prominence

    private var onSelection: Bool { prominence == .increased }

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(alignment: .firstTextBaseline) {
                Text(summary.title)
                    .font(.headline)
                    .foregroundStyle(onSelection ? Theme.onAccent : Theme.ink)
                    .lineLimit(1)
                    .truncationMode(.tail)
                Spacer(minLength: 4)
                Text(RelativeDay.short(summary.updatedAt))
                    .font(.caption)
                    .monospacedDigit()
                    .foregroundStyle(onSelection ? Theme.onAccent.opacity(0.9) : Theme.ink3)
            }
            let preview = snippet ?? summary.preview
            if !preview.isEmpty {
                Text(preview)
                    .font(.callout)
                    .foregroundStyle(onSelection ? Theme.onAccent.opacity(0.92) : Theme.ink2)
                    .lineLimit(2)
            }
            HStack(spacing: 6) {
                HubProviderDot(HubProviderKind(summary.providerID))
                Text(modelName)
                    .font(.caption)
                    .foregroundStyle(onSelection ? Theme.onAccent.opacity(0.9) : Theme.ink3)
                if let projectTag { ProjectTagView(tag: projectTag) }
            }
            .padding(.top, 1)
        }
        .padding(.vertical, 4)
        .padding(.horizontal, 6)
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

private struct SkeletonList: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var dimmed = false

    var body: some View {
        VStack(spacing: 16) {
            ForEach(0..<5, id: \.self) { _ in
                VStack(alignment: .leading, spacing: 6) {
                    RoundedRectangle(cornerRadius: 4).fill(Theme.fieldMuted).frame(width: 150, height: 12)
                    RoundedRectangle(cornerRadius: 4).fill(Theme.fieldMuted).frame(height: 10)
                    RoundedRectangle(cornerRadius: 4).fill(Theme.fieldMuted).frame(width: 90, height: 10)
                }
            }
            Spacer()
        }
        .padding(12)
        .opacity(dimmed ? 0.5 : 1)
        .onAppear {
            // Reduce Motion : squelettes fixes, sans pulsation (SPEC 8.3).
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) { dimmed = true }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Chargement des conversations")
        .accessibilityIdentifier("list-skeleton")
    }
}


/// Bouton d'en-tete a bascule (icone `sidebar.left`) : reduit / developpe la liste. Indice ⌥⌘L.
struct ConversationListToggleButton: View {
    @Environment(AppState.self) private var app

    var body: some View {
        let collapsed = app.isConversationListCollapsed
        Toggle(isOn: Binding(get: { collapsed }, set: { _ in app.toggleConversationList() })) {
            Label {
                Text(LocalizedStringKey(collapsed ? "Développer la liste des conversations" : "Réduire la liste des conversations"))
            } icon: { Image(systemName: "sidebar.left") }
            .labelStyle(.iconOnly)
            .foregroundStyle(Theme.ink2)
            .frame(width: 28, height: 28)
            .contentShape(Rectangle())
        }
        .toggleStyle(.button)
        .buttonStyle(.borderless)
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
        VStack(spacing: 8) {
            ConversationListToggleButton()
            Button { chat.newConversation() } label: {
                Label("Nouvelle conversation", systemImage: "square.and.pencil")
                    .labelStyle(.iconOnly)
                    .foregroundStyle(chat.canStartConversation ? Theme.accentText : Theme.ink3)
                    .frame(width: 28, height: 28)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .disabled(!chat.canStartConversation)
            .help(chat.canStartConversation ? Text("Nouvelle conversation (⌘N)") : Text("Ajoutez d’abord une clé d’API"))
            .accessibilityLabel("Nouvelle conversation")
            .accessibilityHint(chat.canStartConversation ? Text(verbatim: "⌘N") : Text("Ajoutez d’abord une clé d’API"))
            .accessibilityIdentifier("new-conversation")
            Button { app.revealSearch() } label: {
                Label("Rechercher dans les conversations", systemImage: "magnifyingglass")
                    .labelStyle(.iconOnly)
                    .foregroundStyle(chat.isSearching ? Theme.accentText : Theme.ink2)
                    .frame(width: 28, height: 28)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .help(Text("Rechercher dans les conversations (⌘F)"))
            .accessibilityLabel("Rechercher dans les conversations")
            .accessibilityIdentifier("search-button")
            Divider().padding(.horizontal, 12)
            ScrollView {
                LazyVStack(spacing: 8) {
                    ForEach(chat.isSearching ? (chat.searchResults ?? []).map(\.conversation) : chat.conversations) { summary in
                        ConversationBadge(
                            summary: summary,
                            modelName: chat.modelName(for: summary),
                            state: chat.badgeState(for: summary.id),
                            isSelected: chat.selectedID == summary.id
                        )
                    }
                }
                .padding(.vertical, 4)
                .frame(maxWidth: .infinity)
            }
            .scrollIndicators(.hidden)
            .accessibilityLabel(chat.isSearching ? Text("Résultats de recherche, \((chat.searchResults ?? []).count) conversations") : Text("Liste des conversations"))
            .accessibilityIdentifier("conversation-strip")
        }
        .padding(.top, 8)
        .frame(width: ConversationListLayout.collapsedWidth)
        .frame(maxHeight: .infinity, alignment: .top)
    }
}

/// Pastille ronde de 32 pt. Selection = fond + contour (jamais la couleur seule) ; indicateur de generation / erreur.
struct ConversationBadge: View {
    @Environment(AppState.self) private var app
    @Environment(\.colorSchemeContrast) private var contrast
    let summary: ConversationSummary
    let modelName: String
    let state: ConversationBadgeState
    let isSelected: Bool

    var body: some View {
        let size = ConversationListLayout.badgeSize
        let highContrast = contrast == .increased
        let tag = app.projects.tag(forConversation: summary.id)
        Button {
            Task { await app.chat.select(summary.id) }
        } label: {
            Text(ConversationBadgeText.initial(of: summary.title))
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Theme.ink)
                .frame(width: size, height: size)
                .background(isSelected ? Theme.selectionStrong : Theme.fieldMuted, in: Circle())
                .overlay(
                    Circle().strokeBorder(
                        isSelected ? (highContrast ? Theme.ink : Theme.accent) : Theme.separatorStrong,
                        lineWidth: isSelected ? 2 : (highContrast ? 1.5 : 1)
                    )
                )
                .overlay(alignment: .bottomTrailing) { indicator.offset(x: 3, y: 3) }
                .frame(width: 44, height: 40)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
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
        .accessibilityAction(named: Text("Supprimer")) { app.chat.requestDeletion(of: summary.id) }
        .accessibilityIdentifier("conversation-badge")
    }

    @ViewBuilder
    private var indicator: some View {
        switch state {
        case .normal:
            EmptyView()
        case .generating:
            // Reduce Motion : point statique (porte par `HubRunningDot`).
            HubRunningDot(size: 10, cutout: Theme.listBackground)
        case .failed:
            // Echec : octogone, le triangle est reserve aux avertissements (PA-20, SPEC D19).
            Image(systemName: "xmark.octagon.fill")
                .font(.system(size: 11))
                .foregroundStyle(Theme.err)
                .background(Circle().fill(Theme.listBackground).padding(-2))
        }
    }
}
