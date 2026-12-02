import SwiftUI

/// Sections de premier niveau (structure de navigation uniquement). L'ordre est fixe : ⌘1 a ⌘4.
enum AppSection: String, CaseIterable, Identifiable {
    case chat, mail, notes, projects

    var id: String { rawValue }

    var title: LocalizedStringResource {
        switch self {
        case .chat: "Chat"
        case .mail: "Mails"
        case .notes: "Notes"
        case .projects: "Projets"
        }
    }

    var systemImage: String {
        switch self {
        case .chat: "bubble.left.and.bubble.right"
        case .mail: "envelope"
        case .notes: "note.text"
        case .projects: "square.stack.3d.up"
        }
    }

    /// Chat et Projets sont livres ; Mails et Notes restent « bientot disponibles ».
    var isAvailable: Bool { self == .chat || self == .projects }

    var shortcut: KeyEquivalent {
        switch self {
        case .chat: "1"
        case .mail: "2"
        case .notes: "3"
        case .projects: "4"
        }
    }

    /// Valeur persistee inconnue ou section retiree : retour au Chat (SPEC 3.2).
    init(restoring raw: String?) {
        self = raw.flatMap(AppSection.init(rawValue:)) ?? .chat
    }
}
