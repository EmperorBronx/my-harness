import Foundation

/// Disponibilite et libelles des elements de menu (SPEC §7, addendum projets §7). Fonction pure de l'etat de l'app : testee sans interface.
/// Regle : un element hors contexte est GRISE, jamais retire.
struct MenuState: Equatable {
    var cloneRepository: Bool
    var addExistingFolder: Bool
    var cancelClone: Bool
    var newConversationInProject: Bool
    var renameProject: Bool
    var revealProject: Bool
    var relocateProject: Bool
    var removeProject: Bool
    /// Pendant le clonage du projet selectionne, « Retirer » devient « Annuler le clonage » (ecran 26).
    var removeIsCancelClone: Bool
    var attachConversation: Bool
    var detachConversation: Bool
    var searchEnabled: Bool
    var inspectorEnabled: Bool
    var toggleListEnabled: Bool
    var inProjects: Bool

    @MainActor
    init(_ app: AppState) {
        let projects = app.projects
        let inProjects = app.section == .projects
        let inChat = app.section == .chat
        let selected = projects.selectedSummary
        let isReady = selected?.project.cloneState == .ready
        self.inProjects = inProjects
        cloneRepository = projects.canClone
        addExistingFolder = projects.canAddFolder
        cancelClone = projects.canCancelClone
        // ⇧⌘N : depuis toute section tant qu'un projet pret est selectionne (et qu'une cle d'API permet une conversation).
        newConversationInProject = projects.canStartConversationInProject
        renameProject = inProjects && isReady
        revealProject = inProjects && projects.selectedFolderAvailable
        relocateProject = inProjects && isReady
        removeIsCancelClone = selected?.project.cloneState == .cloning
        removeProject = inProjects && selected != nil
        let current = app.chat.current
        attachConversation = inChat && current != nil && !app.projects.recentProjects.isEmpty
        detachConversation = inChat && current.map { app.projects.tag(forConversation: $0.id) != nil } ?? false
        searchEnabled = inChat || inProjects
        inspectorEnabled = inChat && current != nil
        toggleListEnabled = inChat || inProjects
    }
}
