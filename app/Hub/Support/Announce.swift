import SwiftUI

#if DEBUG
/// Observe les annonces (tests seulement) : le processus qui poste une annonce VoiceOver ne peut pas la relire.
@MainActor var announcementObserver: ((String) -> Void)?
#endif

/// Annonce ponctuelle VoiceOver (jamais en continu).
@MainActor
func announce(_ message: String) {
    #if DEBUG
    announcementObserver?(message)
    #endif
    AccessibilityNotification.Announcement(message).post()
}

/// Erreur d'un champ (charte C7) : « invalide. {message} » ajoute a l'indice du champ, et annonce a son apparition. La valeur lue
/// reste le texte saisi.
///
/// SECRET : les messages passes ici sont ceux affiches sous le champ ; ils ne recopient jamais la saisie.
enum FieldErrorText {
    /// Chaine vide sans erreur ; plusieurs erreurs d'un meme champ a la suite.
    static func spoken(_ messages: [String]) -> String {
        messages.isEmpty ? "" : String(localized: "invalide. \(messages.joined(separator: " "))")
    }

    /// Indice du champ : l'aide habituelle (facultative), puis l'erreur.
    static func hint(_ help: String = "", errors: [String]) -> String {
        [help, spoken(errors)].filter { !$0.isEmpty }.joined(separator: " ")
    }
}

/// Etat « invalide » (contour, indice) d'un champ dont la saisie ne doit pas etre retenue (cle, jeton) : retire des que la saisie
/// change, rendu au prochain envoi. Ne garde aucune valeur. Le message affiche sous le champ n'est pas concerne.
struct FieldErrorMark: Equatable {
    private(set) var isCleared = false
    /// Envois depuis l'ouverture : le resultat de chacun s'annonce, meme identique au precedent.
    private(set) var attempts = 0

    mutating func inputChanged() { isCleared = true }

    mutating func submitted() {
        isCleared = false
        attempts += 1
    }

    /// Parmi les erreurs signalees, celles qui mettent le champ en erreur.
    func marks(_ errors: [String]) -> [String] { isCleared ? [] : errors }
}

/// Choisit ce qu'il faut annoncer pour un champ en erreur : rien de ce qui a deja ete dit tant que l'erreur reste affichee.
struct FieldErrorAnnouncer: Equatable {
    enum Policy: Equatable {
        /// Chaque message qui n'a pas encore ete dit.
        case newMessages
        /// Seulement quand le champ passe en erreur : le message varie a la frappe (il contient la longueur du nom).
        case appearance
    }

    private var said: [String] = []

    /// - Parameters:
    ///   - marked: messages qui mettent le champ en erreur maintenant (contour, indice).
    ///   - shown: messages affiches sous le champ ; tant qu'il y en a, ce qui a ete dit reste retenu.
    /// - Returns: les messages a annoncer.
    mutating func announcements(marked: [String], shown: [String], policy: Policy = .newMessages) -> [String] {
        if marked.isEmpty, shown.isEmpty {
            said = []
        } else if policy == .newMessages {
            said.removeAll { !marked.contains($0) && !shown.contains($0) }
        }
        let fresh: [String] = switch policy {
        case .newMessages: marked.filter { !said.contains($0) }
        case .appearance: said.isEmpty ? marked : []
        }
        said += fresh
        return fresh
    }

    /// Un envoi vient d'etre tente : son resultat se redit.
    mutating func newAttempt() { said = [] }
}

private struct FieldErrorAnnouncement: ViewModifier {
    struct Input: Equatable {
        let marked: [String]
        let shown: [String]
        let attempt: Int
    }

    let input: Input
    let policy: FieldErrorAnnouncer.Policy
    @State private var announcer = FieldErrorAnnouncer()

    func body(content: Content) -> some View {
        content
            // Erreur deja la a l'ouverture : retenue sans annonce (le champ la porte dans son indice).
            .onAppear { _ = announcer.announcements(marked: input.marked, shown: input.shown, policy: policy) }
            .onChange(of: input) { old, new in
                if new.attempt != old.attempt { announcer.newAttempt() }
                let fresh = announcer.announcements(marked: new.marked, shown: new.shown, policy: policy)
                if !fresh.isEmpty { announce(FieldErrorText.spoken(fresh)) }
            }
    }
}

extension View {
    /// Annonce l'erreur d'un champ quand elle apparait ou qu'un message nouveau la rejoint, jamais quand elle disparait.
    ///
    /// - Parameters:
    ///   - marked: messages qui mettent le champ en erreur.
    ///   - shown: messages affiches sous le champ, s'ils different de `marked`.
    ///   - attempt: change a chaque envoi dont le resultat doit etre redit.
    ///   - policy: `.appearance` pour un message qui varie a la frappe.
    func announcesFieldError(_ marked: [String], shown: [String]? = nil, attempt: Int = 0,
                             policy: FieldErrorAnnouncer.Policy = .newMessages) -> some View {
        modifier(FieldErrorAnnouncement(
            input: .init(marked: marked, shown: shown ?? marked, attempt: attempt), policy: policy))
    }
}
