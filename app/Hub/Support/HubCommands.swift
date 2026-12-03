import SwiftUI
import HubCore

/// Menus et raccourcis (SPEC 7, addendum projets 7). Chaque action est atteignable par un menu ET un raccourci ; hors contexte : grisee.
/// Les raccourcis viennent de `HubShortcut` (table unique, testee : aucune combinaison en double).
struct HubCommands: Commands {
    let app: AppState
    @Environment(\.openSettings) private var openSettings

    var body: some Commands {
        let menu = MenuState(app)
        SidebarCommands() // Masquer / afficher la barre laterale (⌃⌘S)

        CommandGroup(replacing: .newItem) {
            Button("Nouvelle conversation") { app.navigate(to: .chat); app.chat.newConversation() }
                .shortcut(.newConversation)
                .disabled(!app.chat.canStartConversation)
            // Pas de raccourci (addendum P5) : aucun conflit verifie ; atteignable par ce menu et par le bouton de Reglages.
            Button("Ajouter un modèle…") {
                app.models.beginAdd()
                app.settingsTab = .accounts
                openSettings()
            }
            Divider()
            // Cloner / ajouter : depuis toute section, bascule vers Projets ; grises pendant un clonage ou sans service.
            Button("Cloner un dépôt…") {
                app.navigate(to: .projects)
                Task { await app.projects.presentClone() }
            }
            .shortcut(.cloneRepository)
            .disabled(!menu.cloneRepository)
            Button("Ajouter un dossier existant…") {
                app.navigate(to: .projects)
                Task { await app.projects.addExistingFolder() }
            }
            .shortcut(.addExistingFolder)
            .disabled(!menu.addExistingFolder)
            // Pas de raccourci : ⌘. est pris par « Arreter la generation ».
            Button("Annuler le clonage") { app.projects.cancelClone() }
                .disabled(!menu.cancelClone)
        }

        CommandGroup(after: .textEditing) {
            Button(LocalizedStringKey(menu.inProjects ? "Rechercher dans les projets" : "Rechercher dans les conversations")) {
                if menu.inProjects { app.revealCurrentSearch() } else {
                    app.navigate(to: .chat)
                    app.revealSearch()
                }
            }
            .shortcut(.search)
            .disabled(!menu.searchEnabled)
        }

        CommandGroup(after: .sidebar) {
            Divider()
            ForEach(AppSection.allCases) { section in
                Toggle(isOn: Binding(get: { app.section == section }, set: { if $0 { app.navigate(to: section) } })) {
                    Text("Aller à \(String(localized: section.title))")
                }
                .shortcut(Self.shortcut(for: section))
            }
            Divider()
            Toggle(isOn: Binding(get: { app.showInspector }, set: { app.showInspector = $0 })) {
                Text(LocalizedStringKey(app.showInspector ? "Masquer l’inspecteur" : "Afficher l’inspecteur"))
            }
            .shortcut(.inspector)
            .disabled(!menu.inspectorEnabled)
            // ⌥⌘L : aucun autre raccourci de l'app ne l'utilise. Libelle et cible contextuels ; grise hors Chat et Projets, jamais retire.
            Button(LocalizedStringKey(Self.toggleListTitle(inProjects: menu.inProjects, collapsed: menu.inProjects ? app.isProjectListCollapsed : app.isConversationListCollapsed))) {
                app.toggleCurrentList()
            }
            .shortcut(.toggleList)
            .disabled(!menu.toggleListEnabled)
        }

        CommandMenu("Conversation") {
            let chat = app.chat
            let hasConversation = app.section == .chat && chat.current != nil
            let generating = chat.isGenerating(chat.selectedID)
            Button("Arrêter la génération") { chat.stop() }
                .shortcut(.stopGeneration)
                .disabled(!generating)
            Button("Réessayer") { chat.retry() }
                .shortcut(.retry)
                .disabled(!(chat.current.map { chat.canRetryLast(in: $0) } ?? false) || app.section != .chat)
            Button("Changer de modèle") { chat.showModelPicker = true }
                .shortcut(.changeModel)
                .disabled(!hasConversation || generating)
            Divider()
            Button("Conversation précédente") { chat.selectAdjacent(-1) }
                .shortcut(.previousConversation)
                .disabled(app.section != .chat)
            Button("Conversation suivante") { chat.selectAdjacent(1) }
                .shortcut(.nextConversation)
                .disabled(app.section != .chat)
            Divider()
            // Sans raccourci (addendum projets §7).
            Button("Rattacher à un projet…") { app.projects.pickerConversationID = chat.selectedID }
                .disabled(!menu.attachConversation)
            Button("Détacher du projet") { if let id = chat.selectedID { app.projects.detach(conversation: id) } }
                .disabled(!menu.detachConversation)
            Divider()
            Button("Supprimer la conversation…") { chat.requestDeletion() }
                .shortcut(.deleteConversation)
                .disabled(!hasConversation)
        }

        CommandMenu("Projet") {
            let projects = app.projects
            Button("Nouvelle conversation dans le projet") {
                projects.newConversationInSelectedProject()
            }
            .shortcut(.newConversationInProject)
            .disabled(!menu.newConversationInProject)
            Divider()
            Button("Renommer le projet…") { projects.beginRename() }
                .disabled(!menu.renameProject)
            Button("Afficher dans le Finder") { projects.revealSelectedInFinder() }
                .disabled(!menu.revealProject)
            Button("Relocaliser…") { projects.relocateSelected() }
                .disabled(!menu.relocateProject)
            // Pas de raccourci : ⌘⌫ est deja « Supprimer la conversation » (eviter un doublon destructif).
            Button(LocalizedStringKey(menu.removeIsCancelClone ? "Annuler le clonage" : "Retirer le projet…")) { projects.requestRemoval() }
                .disabled(!menu.removeProject)
        }
    }

    static func shortcut(for section: AppSection) -> HubShortcut {
        switch section {
        case .chat: .goChat
        case .mail: .goMail
        case .notes: .goNotes
        case .projects: .goProjects
        }
    }

    static func toggleListTitle(inProjects: Bool, collapsed: Bool) -> String {
        switch (inProjects, collapsed) {
        case (true, true): "Développer la liste des projets"
        case (true, false): "Réduire la liste des projets"
        case (false, true): "Développer la liste des conversations"
        case (false, false): "Réduire la liste des conversations"
        }
    }
}
