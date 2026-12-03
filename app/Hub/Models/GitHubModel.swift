import SwiftUI
import Observation
import HubCore

/// Etat de presentation de Reglages > GitHub. Aucune regle : le test, le delai de 10 s, l'enregistrement APRES un test reussi,
/// la conservation de l'ancien jeton en cas d'echec et la detection de droits d'ecriture sont dans `GitHubAccount` (HubCore).
///
/// SECRET : ce type ne recoit le jeton que comme argument de `saveAndTest` (converti en octets, transmis, jamais memorise, journalise
/// ni expose). Il ne connait que les 4 derniers caracteres (`GitHubTokenSummary.last4`). Aucun accesseur ne renvoie un jeton complet.
@MainActor
@Observable
final class GitHubModel {
    /// Les six etats de la carte, derives de `GitHubConnectionStatus` (HubCore).
    enum State: Equatable { case notConfigured, editing, testing, valid, invalid, unverified }

    private let services: HubCoreServices
    private(set) var status: GitHubConnectionStatus = .notConfigured
    private(set) var last4: String?
    private(set) var testedAt: Date?
    /// Resultat du dernier enregistrement refuse ou impossible (affiche sous le champ de saisie).
    private(set) var editFailure: GitHubTestOutcome?
    private var observer: Task<Void, Never>?
    private var work: Task<Void, Never>?
    /// Notifie le reste de l'app (cartes de clonage : « compte configure » / « aucun compte »).
    var onAccountChanged: (@MainActor () async -> Void)?
    /// Un jeton vient d'etre enregistre (le fait seul, jamais sa valeur) : les echecs de clonage anterieurs ne l'ont pas essaye.
    var onTokenSaved: (@MainActor () -> Void)?
    /// `true` depuis une redirection automatique et jusqu'a un geste explicite de l'utilisateur : la saisie peut etre ouverte, mais
    /// AUCUN champ de jeton n'est presente. Une frappe ou un collage destines ailleurs ne peuvent donc pas y tomber.
    private(set) var tokenEntryHeld = false

    init(services: HubCoreServices) { self.services = services }

    var state: State {
        switch status {
        case .notConfigured: .notConfigured
        case .editing: .editing
        case .testing: .testing
        case .valid: .valid
        case .invalid: .invalid
        case .unverified: .unverified
        }
    }

    /// Avertissement non bloquant : le jeton a des droits d'ecriture (une lecture seule suffit pour cloner).
    var showsWriteWarning: Bool {
        if case .valid(let permissions) = status { return permissions.showsWriteWarning }
        return false
    }

    var unverifiedReason: GitHubUnverifiedReason? {
        if case .unverified(let reason) = status { return reason }
        return nil
    }

    func load() async {
        if observer == nil {
            let stream = await services.githubAccount.statusUpdates()
            observer = Task { [weak self] in
                for await update in stream {
                    guard let self else { return }
                    self.apply(update)
                }
            }
        }
        if let summary = try? await services.githubAccount.refresh() { last4 = summary.last4 } else { last4 = nil }
    }

    private func apply(_ update: GitHubConnectionStatus) {
        status = update
        if case .notConfigured = update { last4 = nil; testedAt = nil }
    }

    func beginEditing() async {
        editFailure = nil
        await services.githubAccount.beginEditing()
    }

    func cancelEditing() async {
        editFailure = nil
        tokenEntryHeld = false
        await services.githubAccount.cancelEditing()
    }

    /// Une redirection automatique va montrer les Reglages : le champ du jeton n'est plus presente tant qu'il n'est pas demande.
    func holdTokenEntry() { tokenEntryHeld = true }

    /// Geste explicite de l'utilisateur (clic dans le champ, « Ajouter un jeton… ») : le champ est de nouveau presente.
    func releaseTokenEntry() { tokenEntryHeld = false }

    /// Redirection apres un echec d'acces sans jeton : ouvre la saisie, sans jamais demander le focus. Sans effet si un jeton est
    /// enregistre ou si un test est en cours ; une saisie deja ouverte (et son message d'erreur) est laissee telle quelle.
    func requestTokenEntry() async {
        guard last4 == nil, state != .testing, state != .editing else { return }
        await beginEditing()
    }

    /// Ajout ou remplacement : test d'abord, enregistrement seulement si le test reussit. `token` n'est PAS memorise.
    func saveAndTest(_ token: String) {
        guard work == nil, state != .testing else { return }
        editFailure = nil
        let bytes = Data(token.utf8)
        work = Task { [weak self] in
            guard let self else { return }
            let result = await services.githubAccount.verifyAndSave(token: bytes)
            work = nil
            if let summary = result.summary {
                last4 = summary.last4
                testedAt = .now
                tokenEntryHeld = false
                announce(String(localized: "GitHub : connexion réussie"))
                onTokenSaved?()
                await onAccountChanged?()
            } else if result.outcome != .cancelled {
                editFailure = result.outcome
                if result.outcome == .rejected { announce(String(localized: "GitHub : jeton refusé, non enregistré")) }
            }
        }
    }

    func test() {
        guard work == nil, last4 != nil else { return }
        work = Task { [weak self] in
            guard let self else { return }
            let outcome = await services.githubAccount.testStored()
            work = nil
            if case .valid = outcome {
                testedAt = .now
                announce(String(localized: "GitHub : connexion réussie"))
            } else if outcome == .rejected {
                announce(String(localized: "GitHub : jeton refusé"))
            }
        }
    }

    func cancelTest() { work?.cancel() }

    func delete() {
        Task {
            do {
                try await services.githubAccount.delete()
                last4 = nil
                testedAt = nil
                editFailure = nil
                announce(String(localized: "Jeton GitHub supprimé"))
                await onAccountChanged?()
            } catch { editFailure = .storageFailed }
        }
    }
}
