import SwiftUI

/// Table UNIQUE des raccourcis clavier de l'app (SPEC §7, addendums). `HubCommands` n'utilise que ces constantes : un test verifie
/// qu'aucune combinaison n'est attribuee a deux actions. Les conflits avec des raccourcis SYSTEME ou d'autres apps ne sont pas
/// verifiables ici (voir le rapport : PJ-3).
struct HubShortcut: Hashable {
    let name: String
    let key: KeyEquivalent
    let modifiers: EventModifiers

    static func == (l: Self, r: Self) -> Bool { l.name == r.name }
    func hash(into hasher: inout Hasher) { hasher.combine(name) }

    /// Forme comparable (touche + modificateurs) pour detecter les doublons.
    var signature: String { "\(String(key.character))|\(modifiers.rawValue)" }

    static let newConversation = HubShortcut(name: "newConversation", key: "n", modifiers: .command)
    static let search = HubShortcut(name: "search", key: "f", modifiers: .command)
    static let goChat = HubShortcut(name: "goChat", key: "1", modifiers: .command)
    static let goMail = HubShortcut(name: "goMail", key: "2", modifiers: .command)
    static let goNotes = HubShortcut(name: "goNotes", key: "3", modifiers: .command)
    static let goProjects = HubShortcut(name: "goProjects", key: "4", modifiers: .command)
    static let inspector = HubShortcut(name: "inspector", key: "i", modifiers: [.command, .option])
    static let toggleList = HubShortcut(name: "toggleList", key: "l", modifiers: [.command, .option])
    static let stopGeneration = HubShortcut(name: "stopGeneration", key: ".", modifiers: .command)
    static let retry = HubShortcut(name: "retry", key: "r", modifiers: .command)
    static let changeModel = HubShortcut(name: "changeModel", key: "m", modifiers: [.command, .shift])
    static let previousConversation = HubShortcut(name: "previousConversation", key: .upArrow, modifiers: [.command, .option])
    static let nextConversation = HubShortcut(name: "nextConversation", key: .downArrow, modifiers: [.command, .option])
    static let deleteConversation = HubShortcut(name: "deleteConversation", key: .delete, modifiers: .command)
    // Projets (addendum projets §7)
    static let cloneRepository = HubShortcut(name: "cloneRepository", key: "o", modifiers: [.command, .shift])
    static let addExistingFolder = HubShortcut(name: "addExistingFolder", key: "o", modifiers: .command)
    static let newConversationInProject = HubShortcut(name: "newConversationInProject", key: "n", modifiers: [.command, .shift])

    /// Raccourcis systeme deja pris par la fenetre / les barres (non redefinissables ici) : ⌘, (Reglages), ⌃⌘S (barre laterale).
    static let all: [HubShortcut] = [
        newConversation, search, goChat, goMail, goNotes, goProjects, inspector, toggleList, stopGeneration, retry, changeModel,
        previousConversation, nextConversation, deleteConversation, cloneRepository, addExistingFolder, newConversationInProject,
    ]
}

extension View {
    func shortcut(_ shortcut: HubShortcut) -> some View {
        keyboardShortcut(shortcut.key, modifiers: shortcut.modifiers)
    }
}
