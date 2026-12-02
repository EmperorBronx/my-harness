import SwiftUI
import HubCore
import HubDesign

struct ConversationDetailView: View {
    @Environment(AppState.self) private var app
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        @Bindable var app = app
        let chat = app.chat
        Group {
            if let conversation = chat.current, conversation.id == chat.selectedID {
                ConversationView(conversation: conversation)
                    .id(conversation.id)
                    .navigationTitle(conversation.summary.title)
                    .navigationSubtitle(chat.modelName(for: conversation.summary))
                    .toolbar {
                        ToolbarItem(placement: .primaryAction) { ModelPickerButton(conversation: conversation.summary) }
                        ToolbarItem(placement: .primaryAction) {
                            Toggle(isOn: $app.showInspector) {
                                Label {
                                    if app.showInspector { Text("Masquer l’inspecteur") } else { Text("Afficher l’inspecteur") }
                                } icon: { Image(systemName: "sidebar.right") }
                            }
                            .help(app.showInspector ? Text("Masquer l’inspecteur (⌥⌘I)") : Text("Afficher l’inspecteur (⌥⌘I)"))
                            .accessibilityIdentifier("inspector-toggle")
                        }
                    }
                    .inspector(isPresented: Binding(
                        get: { app.showInspector && !app.inspectorIsOverlay },
                        set: { app.showInspector = $0 }
                    )) {
                        InspectorView(conversation: conversation.summary)
                            .inspectorColumnWidth(min: 260, ideal: 280, max: 320)
                    }
            } else if chat.hasNoAccount && chat.conversations.isEmpty {
                EmptyStateView(
                    systemImage: "key",
                    title: "Connectez un modèle d’IA pour commencer",
                    message: "Ajoutez une clé d’API d’un fournisseur d’IA. Elle est enregistrée sur ce Mac, dans le Trousseau, et n’est jamais affichée en entier."
                ) {
                    Button("Ouvrir Réglages > Comptes IA") { openSettings() }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.large)
                        .accessibilityIdentifier("open-accounts")
                    Text("Raccourci : ⌘,").font(.caption).foregroundStyle(Theme.ink3)
                }
                .navigationTitle(Text("Chat"))
                .accessibilityIdentifier("empty-no-key")
            } else if chat.hasLoadedList, chat.conversations.isEmpty {
                EmptyStateView(
                    systemImage: "bubble.left.and.bubble.right",
                    title: "Par quoi commençons-nous ?",
                    message: "Démarrez une conversation avec l’un de vos modèles."
                ) {
                    Button("Nouvelle conversation") { chat.newConversation() }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.large)
                        .accessibilityIdentifier("empty-new-conversation")
                }
                .navigationTitle(Text("Chat"))
                .accessibilityIdentifier("empty-no-conversation")
            } else {
                EmptyStateView(
                    systemImage: "bubble.left",
                    title: "Aucune conversation sélectionnée",
                    message: "Choisissez une conversation dans la liste."
                )
                .navigationTitle(Text("Chat"))
            }
        }
        .background(Theme.contentBackground)
    }
}

/// Conversation ouverte : fil + saisie flottante.
struct ConversationView: View {
    @Environment(AppState.self) private var app
    let conversation: ConversationSnapshot

    var body: some View {
        ThreadView(conversation: conversation)
            .overlay(alignment: .trailing) {
                // Fenetre etroite : l'inspecteur se superpose au fil (Echap le ferme, voir ChatSectionView) au lieu de comprimer
                // la conversation. Applique avant la zone de saisie : il s'arrete au-dessus, le bouton Envoyer reste accessible.
                if app.showInspector && app.inspectorIsOverlay {
                    InspectorView(conversation: conversation.summary)
                        .frame(width: 280)
                        .frame(maxHeight: .infinity)
                        .background { Rectangle().fill(Theme.listBackground).hubShadow(.popover) }
                        .overlay(alignment: .leading) { Rectangle().fill(Theme.separatorStrong).frame(width: 1) }
                        .onExitCommand { app.showInspector = false }
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                ComposerView(conversation: conversation)
            }
    }
}

// MARK: Selecteur de modele

struct ModelPickerButton: View {
    @Environment(AppState.self) private var app
    let conversation: ConversationSummary

    var body: some View {
        @Bindable var chat = app.chat
        let name = chat.modelName(for: conversation)
        Button {
            chat.showModelPicker.toggle()
        } label: {
            HStack(spacing: 6) {
                HubProviderDot(HubProviderKind(conversation.providerID))
                Text(verbatim: name)
                Image(systemName: "chevron.up.chevron.down").font(.caption2.weight(.semibold)).foregroundStyle(Theme.ink3)
            }
        }
        .disabled(chat.isGenerating(conversation.id))
        .help("Changer de modèle pour cette conversation (⇧⌘M)")
        .accessibilityLabel(Text("Modèle : \(name). Changer de modèle pour cette conversation"))
        .accessibilityIdentifier("model-picker")
        .popover(isPresented: $chat.showModelPicker, arrowEdge: .bottom) {
            ModelListView(conversation: conversation)
        }
    }
}

/// Liste groupee par fournisseur (addendum 20). Les fournisseurs sans cle n'y figurent pas ; le modele de la conversation reste
/// affiche et coche en tete meme s'il est masque ou supprime ; modeles manuels etiquetes ; pied : gerer les modeles, ajouter une cle.
struct ModelListView: View {
    @Environment(AppState.self) private var app
    @Environment(\.openSettings) private var openSettings
    let conversation: ConversationSummary

    private var visible: [ProviderModels] { app.chat.catalog.filter { !$0.models.isEmpty } }

    /// Modele de la conversation absent de la liste (masque ou supprime).
    private var pinned: ModelInfo? {
        let chat = app.chat
        let inList = chat.catalog.first { $0.id == conversation.providerID }?.models.contains { $0.id == conversation.modelID } ?? false
        guard !inList else { return nil }
        return ModelInfo(
            id: conversation.modelID, displayName: chat.modelName(for: conversation), providerID: conversation.providerID,
            isManual: chat.managedModel(for: conversation)?.isManual ?? false
        )
    }

    var body: some View {
        let chat = app.chat
        VStack(alignment: .leading, spacing: 2) {
            if let pinned {
                row(pinned, providerName: chat.providerName(pinned.providerID), duplicateName: false, note: chat.managedModel(for: conversation) == nil ? "Modèle supprimé" : "Modèle masqué")
                Divider().padding(.vertical, 2)
            }
            if visible.isEmpty && pinned == nil {
                Text("Aucun modèle disponible").foregroundStyle(Theme.ink2).padding(8)
            }
            ForEach(visible) { entry in
                HStack(spacing: 6) {
                    HubProviderDot(HubProviderKind(entry.id))
                    Text(entry.provider.displayName)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Theme.ink3)
                }
                .padding(.horizontal, 8)
                .padding(.top, 8)
                .padding(.bottom, 2)
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isHeader)
                let names = Dictionary(grouping: entry.models, by: \.displayName)
                ForEach(entry.models) { model in
                    row(model, providerName: entry.provider.displayName, duplicateName: (names[model.displayName]?.count ?? 0) > 1, note: nil)
                }
                if entry.isFallback {
                    Label("Liste de secours : le fournisseur n’a pas répondu.", systemImage: "exclamationmark.triangle")
                        .font(.caption).foregroundStyle(Theme.warn).padding(.horizontal, 8)
                } else if entry.isStale {
                    Label("Liste non actualisée : dernière liste enregistrée.", systemImage: "exclamationmark.triangle")
                        .font(.caption).foregroundStyle(Theme.warn).padding(.horizontal, 8)
                }
            }
            Divider().padding(.vertical, 4)
            footerButton("Gérer les modèles…", systemImage: "slider.horizontal.3", identifier: "picker-manage-models")
            if chat.hasProviderWithoutKey || chat.hasNoAccount {
                footerButton("Ajouter une clé d’API…", systemImage: "key", identifier: "picker-add-key")
            }
        }
        .padding(6)
        .frame(minWidth: 280)
        .tint(Theme.accent)
    }

    private func footerButton(_ title: LocalizedStringKey, systemImage: String, identifier: String) -> some View {
        Button {
            app.chat.showModelPicker = false
            openSettings()
        } label: {
            Label(title, systemImage: systemImage)
                .foregroundStyle(Theme.ink)
                .frame(maxWidth: .infinity, minHeight: 28, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 8)
        .accessibilityIdentifier(identifier)
    }

    private func row(_ model: ModelInfo, providerName: String, duplicateName: Bool, note: LocalizedStringKey?) -> some View {
        let selected = model.id == conversation.modelID && model.providerID == conversation.providerID
        return Button {
            app.chat.setModel(model)
        } label: {
            HStack(alignment: .firstTextBaseline) {
                Image(systemName: "checkmark")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(Theme.accentText)
                    .opacity(selected ? 1 : 0)
                    .frame(width: 14)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 1) {
                    Text(verbatim: model.displayName).foregroundStyle(Theme.ink).fontWeight(selected ? .semibold : .regular)
                    if duplicateName || note != nil {
                        HStack(spacing: 4) {
                            if duplicateName { Text(verbatim: model.id).font(.caption.monospaced()) }
                            if let note { Text(note).font(.caption) }
                        }
                        .foregroundStyle(Theme.ink3)
                    }
                }
                Spacer(minLength: 12)
                if model.isManual {
                    HubTag(Text("Ajouté manuellement"), tone: .manual)
                }
            }
            .frame(minHeight: 22)
            .contentShape(Rectangle())
        }
        .buttonStyle(PickerRowStyle(selected: selected))
        .accessibilityLabel(model.isManual
            ? Text("\(model.displayName), \(providerName), ajouté manuellement")
            : Text("\(model.displayName), \(providerName)"))
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier("model-\(model.id)")
    }
}

/// Ligne du selecteur : fond de survol/selection (`--bg-hover` / `--bg-sel`), coins 9 pt.
private struct PickerRowStyle: ButtonStyle {
    let selected: Bool
    @State private var hovering = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(
                RoundedRectangle(cornerRadius: Theme.Radius.medium)
                    .fill(configuration.isPressed ? Theme.selectionStrong : (selected ? Theme.selection : (hovering ? Theme.hover : .clear)))
            )
            .onHover { hovering = $0 }
    }
}

// MARK: Inspecteur

struct InspectorView: View {
    @Environment(AppState.self) private var app
    @Environment(\.openSettings) private var openSettings
    let conversation: ConversationSummary

    var body: some View {
        let chat = app.chat
        VStack(alignment: .leading, spacing: 0) {
            Text("Inspecteur").font(.headline).foregroundStyle(Theme.ink).accessibilityAddTraits(.isHeader)
                .padding(.bottom, 14)

            sectionLabel("Informations")
            VStack(alignment: .leading, spacing: 10) {
                row("Fournisseur", chat.providerName(conversation.providerID), leading: AnyView(HubProviderDot(HubProviderKind(conversation.providerID))))
                row("Modèle", chat.modelName(for: conversation))
                row("Créée", conversation.createdAt.formatted(date: .abbreviated, time: .shortened))
                row("Messages", conversation.messageCount.formatted())
                ProjectInspectorRow(conversationID: conversation.id)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .hubCardSurface()
            .padding(.bottom, 16)

            sectionLabel("Actions")
            Button {
                openSettings()
            } label: {
                Label("Gérer les modèles…", systemImage: "slider.horizontal.3")
                    .foregroundStyle(Theme.ink)
                    .frame(maxWidth: .infinity, minHeight: 28, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.bordered)
            .accessibilityIdentifier("inspector-manage-models")

            Spacer(minLength: 16)

            // Suppression separee des autres actions (zone destructive en pied).
            Rectangle().fill(Theme.separator).frame(height: 1).padding(.bottom, 12)
            Button(role: .destructive) {
                chat.requestDeletion(of: conversation.id)
            } label: {
                Label("Supprimer la conversation…", systemImage: "trash")
                    .foregroundStyle(Theme.err)
                    .frame(maxWidth: .infinity, minHeight: 28, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.bordered)
            .accessibilityIdentifier("inspector-delete")
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Theme.listBackground)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Inspecteur")
    }

    private func sectionLabel(_ title: LocalizedStringKey) -> some View {
        Text(title)
            .hubFont(HubFont.sectionLabel)
            .foregroundStyle(Theme.ink3)
            .padding(.horizontal, 2)
            .padding(.bottom, 6)
            .accessibilityAddTraits(.isHeader)
    }

    private func row(_ label: LocalizedStringKey, _ value: String, leading: AnyView? = nil) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).hubFont(HubFont.caption.proportional()).foregroundStyle(Theme.ink3)
            HStack(spacing: 6) {
                if let leading { leading }
                Text(value).hubFont(HubFont.callout.weight(.medium)).foregroundStyle(Theme.ink).textSelection(.enabled)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(label))
        .accessibilityValue(Text(verbatim: value))
    }
}


// MARK: Ligne « Projet » de l'inspecteur (maquette 31)

/// Bouton menu « Projet : {nom}. Changer de projet » / « Projet : aucun. Rattacher a un projet ». Etats : aucun, projet, dossier introuvable
/// (note + « Ouvrir le projet »), projet retire pendant que la conversation est ouverte (message ponctuel, non conserve).
struct ProjectInspectorRow: View {
    @Environment(AppState.self) private var app
    let conversationID: UUID

    var body: some View {
        let projects = app.projects
        let tag = projects.tag(forConversation: conversationID)
        VStack(alignment: .leading, spacing: 6) {
            Text("Projet").hubFont(HubFont.caption.proportional()).foregroundStyle(Theme.ink3)
            Menu {
                ForEach(projects.recentProjects) { summary in
                    Button {
                        projects.attach(conversation: conversationID, to: summary)
                    } label: {
                        if tag?.projectID == summary.id { Label(summary.project.name, systemImage: "checkmark") } else { Text(verbatim: summary.project.name) }
                    }
                }
                if !projects.recentProjects.isEmpty { Divider() }
                Button("Choisir un autre projet…") { projects.pickerConversationID = conversationID }
                    .disabled(projects.allProjects.isEmpty)
                Button("Détacher du projet") { projects.detach(conversation: conversationID) }.disabled(tag == nil)
            } label: {
                HStack(spacing: 6) {
                    if let tag { ProjectTagView(tag: tag) } else { Text("Aucun").hubFont(HubFont.callout.weight(.medium)).foregroundStyle(Theme.ink2) }
                    Spacer(minLength: 0)
                }
            }
            .menuStyle(.borderlessButton)
            .accessibilityLabel(tag.map { Text("Projet : \($0.name). Changer de projet") } ?? Text("Projet : aucun. Rattacher à un projet"))
            .accessibilityIdentifier("inspector-project")
            if let tag, tag.folderMissing {
                Label("Dossier du projet introuvable. La conversation reste utilisable.", systemImage: "exclamationmark.triangle")
                    .hubFont(HubFont.caption.proportional()).foregroundStyle(Theme.warn).fixedSize(horizontal: false, vertical: true)
                Button("Ouvrir le projet") {
                    app.navigate(to: .projects)
                    Task { await projects.select(tag.projectID) }
                }
                .controlSize(.small)
                .accessibilityIdentifier("inspector-open-project")
            }
            if tag == nil, let notice = projects.removedProjectNotice, notice.conversationIDs.contains(conversationID) {
                Label(notice.text, systemImage: "info.circle")
                    .hubFont(HubFont.caption.proportional()).foregroundStyle(Theme.ink2).fixedSize(horizontal: false, vertical: true)
                Button("Rattacher à un projet…") { projects.pickerConversationID = conversationID }
                    .controlSize(.small)
            }
        }
        .accessibilityElement(children: .contain)
    }
}
