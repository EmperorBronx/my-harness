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
                            .inspectorColumnWidth(
                                min: HubMetrics.inspectorMinWidth, ideal: HubMetrics.inspectorWidth, max: HubMetrics.inspectorMaxWidth)
                    }
            } else if chat.hasNoAccount && chat.conversations.isEmpty {
                EmptyStateView(
                    systemImage: "key",
                    title: "Connectez un modèle d’IA pour commencer",
                    message: "Ajoutez une clé d’API d’un fournisseur d’IA. Elle est enregistrée sur ce Mac, dans le Trousseau, et n’est jamais affichée en entier."
                ) {
                    Button("Ouvrir Réglages > Comptes IA") { app.settingsTab = .accounts; openSettings() }
                        .hubPrimary()
                        .controlSize(.large)
                        .accessibilityIdentifier("open-accounts")
                    Text("Raccourci : ⌘,").hubFont(HubFont.caption.proportional()).foregroundStyle(HubColor.ink3)
                }
                .navigationTitle(Text("Chat"))
                .accessibilityIdentifier("empty-no-key")
            } else if chat.hasLoadedList, chat.conversations.isEmpty {
                EmptyStateView(
                    title: "Par quoi commençons-nous ?",
                    message: "Démarrez une conversation avec l’un de vos modèles."
                ) {
                    Button("Nouvelle conversation") { chat.newConversation() }
                        .hubPrimary()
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
        .background(HubColor.contentBackground)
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
                        .frame(width: HubMetrics.inspectorWidth)
                        .frame(maxHeight: .infinity)
                        .background { Rectangle().fill(HubColor.listBackground).hubShadow(.popover) }
                        .overlay(alignment: .leading) { Rectangle().fill(HubColor.separatorStrong).frame(width: 1) }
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
                Image(systemName: "chevron.up.chevron.down").font(.caption2.weight(.semibold)).foregroundStyle(HubColor.ink3)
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
                Text("Aucun modèle disponible").hubFont(HubFont.body).foregroundStyle(HubColor.ink2).padding(HubSpace.s2)
            }
            ForEach(visible) { entry in
                HubPickerGroupHeader(
                    provider: HubProviderKind(entry.id),
                    name: Text(entry.provider.displayName),
                    showsSeparator: entry.id != visible.first?.id
                )
                let names = Dictionary(grouping: entry.models, by: \.displayName)
                ForEach(entry.models) { model in
                    row(model, providerName: entry.provider.displayName, duplicateName: (names[model.displayName]?.count ?? 0) > 1, note: nil)
                }
                if entry.isFallback {
                    listWarning("Liste de secours : le fournisseur n’a pas répondu.")
                } else if entry.isStale {
                    listWarning("Liste non actualisée : dernière liste enregistrée.")
                }
            }
            Divider().padding(.vertical, HubSpace.s1)
            footerButton("Gérer les modèles…", systemImage: "slider.horizontal.3", identifier: "picker-manage-models")
            if chat.hasProviderWithoutKey || chat.hasNoAccount {
                footerButton("Ajouter une clé d’API…", systemImage: "key", identifier: "picker-add-key")
            }
        }
        // 6 pt : marge du popover (`.popover`).
        .padding(6)
        .frame(minWidth: HubMetrics.popoverWidth)
    }

    private func listWarning(_ title: LocalizedStringKey) -> some View {
        Label(title, systemImage: "exclamationmark.triangle")
            .hubFont(HubFont.caption.proportional())
            .foregroundStyle(HubColor.warn)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, HubSpace.s2)
    }

    private func footerButton(_ title: LocalizedStringKey, systemImage: String, identifier: String) -> some View {
        Button {
            app.chat.showModelPicker = false
            app.settingsTab = .accounts
            openSettings()
        } label: {
            Label(title, systemImage: systemImage)
        }
        .buttonStyle(HubPickerRowStyle())
        .accessibilityIdentifier(identifier)
    }

    private func row(_ model: ModelInfo, providerName: String, duplicateName: Bool, note: LocalizedStringKey?) -> some View {
        let selected = model.id == conversation.modelID && model.providerID == conversation.providerID
        return HubPickerRow(Text(verbatim: model.displayName), isSelected: selected) {
            app.chat.setModel(model)
        } detail: {
            if duplicateName || note != nil {
                HStack(spacing: HubSpace.s1) {
                    if duplicateName { Text(verbatim: model.id).hubFont(HubFont.codeMeta) }
                    if let note { Text(note).hubFont(HubFont.caption.proportional()) }
                }
                .foregroundStyle(HubColor.ink3)
            }
        } accessory: {
            if model.isManual {
                HubTag(Text("Ajouté manuellement"), tone: .manual)
            }
        }
        .accessibilityLabel(model.isManual
            ? Text("\(model.displayName), \(providerName), ajouté manuellement")
            : Text("\(model.displayName), \(providerName)"))
        .accessibilityIdentifier("model-\(model.id)")
    }
}

// MARK: Inspecteur

struct InspectorView: View {
    @Environment(AppState.self) private var app
    @Environment(\.openSettings) private var openSettings
    @Environment(\.colorSchemeContrast) private var contrast
    let conversation: ConversationSummary

    var body: some View {
        let chat = app.chat
        VStack(alignment: .leading, spacing: 0) {
            Text("Inspecteur").hubFont(HubFont.headline).foregroundStyle(HubColor.ink).accessibilityAddTraits(.isHeader)
                .padding(.bottom, 14)

            sectionLabel("Informations")
            HubInfoList {
                HubInfoRow(Text("Fournisseur"), value: chat.providerName(conversation.providerID)) {
                    HubProviderDot(HubProviderKind(conversation.providerID))
                }
                HubInfoRow(Text("Modèle"), value: chat.modelName(for: conversation))
                HubInfoRow(Text("Créée"), value: conversation.createdAt.formatted(date: .abbreviated, time: .shortened), isTabular: true)
                HubInfoRow(Text("Messages"), value: conversation.messageCount.formatted(), isTabular: true)
                ProjectInspectorRow(conversationID: conversation.id)
            }
            .padding(HubSpace.s3)
            .hubCardSurface()
            .padding(.bottom, HubSpace.s4)

            sectionLabel("Actions")
            Button {
                app.settingsTab = .accounts
                openSettings()
            } label: {
                Label("Gérer les modèles…", systemImage: "slider.horizontal.3")
                    .foregroundStyle(HubColor.ink)
                    .frame(maxWidth: .infinity, minHeight: HubMetrics.minHitTarget, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .hubSecondary()
            .accessibilityIdentifier("inspector-manage-models")

            Spacer(minLength: HubSpace.s4)

            // Suppression separee des autres actions (zone destructive en pied).
            Rectangle().fill(contrast == .increased ? HubColor.separatorStrong : HubColor.separator).frame(height: 1)
                .padding(.bottom, HubSpace.s3)
            HubDangerButton {
                chat.requestDeletion(of: conversation.id)
            } label: {
                Label("Supprimer la conversation…", systemImage: "trash")
                    .frame(maxWidth: .infinity, minHeight: HubMetrics.minHitTarget, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .accessibilityIdentifier("inspector-delete")
        }
        // 14 pt : marge du panneau (`.inspector-panel`).
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(HubColor.listBackground)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Inspecteur")
    }

    private func sectionLabel(_ title: LocalizedStringKey) -> some View {
        HubSectionLabel(Text(title))
            .padding(.horizontal, 2)
            .padding(.bottom, 6)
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
        // Libelle puis menu (empiles) : un nom de projet long ne tient pas a cote du libelle dans un inspecteur de 260 pt.
        VStack(alignment: .leading, spacing: 6) {
            Text("Projet").hubFont(HubFont.callout).foregroundStyle(HubColor.ink3)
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
                // Symbole et nom, comme le menu les affichait : une etiquette en capsule ferait une capsule dans le bouton.
                if let tag {
                    Label {
                        Text(verbatim: tag.name).lineLimit(1).truncationMode(.tail)
                    } icon: {
                        Image(systemName: tag.folderMissing ? "exclamationmark.triangle" : "square.stack.3d.up")
                    }
                    .labelStyle(.titleAndIcon)
                } else {
                    Text("Aucun")
                }
            }
            // Menu natif en forme de bouton, taille `.large` : 28 pt, la cible minimale (R-L2). `.borderlessButton` ignore tout cadre
            // et n'en faisait que 16.
            .menuStyle(.button)
            .controlSize(.large)
            // Infobulle du nom (il peut etre tronque), sans indice : le libelle le dit deja.
            .help(Text(verbatim: tag?.name ?? ""))
            .accessibilityHint(Text(verbatim: ""))
            .accessibilityLabel(tag.map { Text("Projet : \($0.name). Changer de projet") } ?? Text("Projet : aucun. Rattacher à un projet"))
            .accessibilityIdentifier("inspector-project")
            if let tag, tag.folderMissing {
                HubBanner(.warning, message: Text("Dossier du projet introuvable. La conversation reste utilisable.")) {
                    Button("Ouvrir le projet") {
                        app.navigate(to: .projects)
                        Task { await projects.select(tag.projectID) }
                    }
                    .hubSecondary()
                    // `.large` : 28 pt, la cible minimale (R-L2) ; `.small` n'en faisait que 20.
                    .controlSize(.large)
                    .accessibilityIdentifier("inspector-open-project")
                }
            }
            if tag == nil, let notice = projects.removedProjectNotice, notice.conversationIDs.contains(conversationID) {
                HubBanner(.info, message: Text(notice.text)) {
                    Button("Rattacher à un projet…") { projects.pickerConversationID = conversationID }
                        .hubSecondary()
                        .controlSize(.large)
                }
            }
        }
        .accessibilityElement(children: .contain)
    }
}
