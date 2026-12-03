import SwiftUI
import Observation
import HubCore

/// Etat de presentation de Reglages > Comptes IA. La logique (test, delai de 10 s, enregistrement apres test reussi)
/// est dans `CredentialsService` ; ce type ne fait que suivre l'etat des cartes.
@MainActor
@Observable
final class AccountsModel {
    enum Status: Equatable {
        case notConfigured
        /// Cle enregistree mais pas encore testee dans cette session.
        case untested
        case testing
        case valid(limited: Bool)
        case invalid
        case unverified(Reason)
    }

    /// Pourquoi la cle enregistree n'a pas ete validee.
    enum Reason: Equatable {
        case offline, timeout, unavailable, keyNotScopedToWorkspace
        /// Texte du fournisseur, NON FIABLE, deja nettoye et borne par HubCore.
        case refused(message: String)

        /// Resultat de test correspondant : meme message que sous le champ.
        var outcome: ConnectionTestOutcome {
            switch self {
            case .offline: .unreachable
            case .timeout: .timedOut
            case .unavailable: .unavailable
            case .keyNotScopedToWorkspace: .keyNotScopedToWorkspace
            case .refused(let message): .refused(message: message)
            }
        }
    }

    struct Card: Identifiable, Equatable {
        let descriptor: ProviderDescriptor
        var last4: String?
        var status: Status
        var statusBeforeTest: Status = .notConfigured
        var testedAt: Date?
        var isEditing = false
        var editFailure: ConnectionTestOutcome?
        var id: ProviderID { descriptor.id }
    }

    private let services: HubCoreServices
    private(set) var cards: [Card] = []
    private var tasks: [ProviderID: Task<Void, Never>] = [:]
    /// Notifie le Chat qu'une cle a change (catalogue de modeles, etat « sans cle »).
    var onKeysChanged: (@MainActor (ProviderID) async -> Void)?

    init(services: HubCoreServices) { self.services = services }

    func load() async {
        var result: [Card] = []
        for descriptor in await services.providers.descriptors() {
            let summary = try? await services.credentials.summary(for: descriptor.id)
            let status: Status = summary == nil ? .notConfigured : .untested
            if let existing = cards.first(where: { $0.id == descriptor.id }), existing.status == .testing || existing.isEditing {
                result.append(existing)
            } else {
                var card = Card(descriptor: descriptor, last4: summary?.last4, status: status)
                if let old = cards.first(where: { $0.id == descriptor.id }), old.last4 == summary?.last4 {
                    card.status = old.status
                    card.testedAt = old.testedAt
                }
                result.append(card)
            }
        }
        cards = result
    }

    private func update(_ id: ProviderID, _ change: (inout Card) -> Void) {
        guard let index = cards.firstIndex(where: { $0.id == id }) else { return }
        change(&cards[index])
    }

    func beginEditing(_ id: ProviderID) {
        update(id) { $0.isEditing = true; $0.editFailure = nil }
    }

    func cancelEditing(_ id: ProviderID) {
        update(id) { $0.isEditing = false; $0.editFailure = nil }
    }

    /// Ajout ou remplacement : test d'abord, enregistrement seulement si le test reussit.
    func saveAndTest(_ id: ProviderID, rawKey: String) {
        guard tasks[id] == nil, let card = cards.first(where: { $0.id == id }) else { return }
        update(id) {
            $0.statusBeforeTest = $0.status
            $0.status = .testing
            $0.editFailure = nil
        }
        let credentials = services.credentials
        tasks[id] = Task { [weak self] in
            let result = await credentials.verifyAndSave(rawKey: rawKey, for: id)
            guard let self else { return }
            self.tasks[id] = nil
            if let summary = result.summary {
                self.update(id) {
                    $0.last4 = summary.last4
                    $0.status = .valid(limited: result.outcome == .validButLimited)
                    $0.testedAt = .now
                    $0.isEditing = false
                    $0.editFailure = nil
                }
                announce(String(localized: "\(card.descriptor.displayName) : connexion réussie"))
                await self.onKeysChanged?(id)
            } else {
                self.update(id) {
                    $0.status = $0.statusBeforeTest
                    if result.outcome != .cancelled { $0.editFailure = result.outcome }
                }
                // Une annonce par echec, jamais le texte du serveur. « Sans espace de travail » et « mal formee » sont des erreurs de
                // champ, annoncees par la vue.
                switch result.outcome {
                case .rejected: announce(String(localized: "\(card.descriptor.displayName) : clé refusée"))
                case .refused: announce(String(localized: "\(card.descriptor.displayName) : requête refusée par le fournisseur, clé non enregistrée"))
                default: break
                }
            }
        }
    }

    /// Teste la cle deja enregistree.
    func test(_ id: ProviderID) {
        guard tasks[id] == nil, let card = cards.first(where: { $0.id == id }), card.last4 != nil else { return }
        update(id) { $0.statusBeforeTest = $0.status; $0.status = .testing }
        let credentials = services.credentials
        tasks[id] = Task { [weak self] in
            let outcome = await credentials.verify(provider: id)
            guard let self else { return }
            self.tasks[id] = nil
            self.update(id) {
                switch outcome {
                case .valid, .validButLimited:
                    $0.status = .valid(limited: outcome == .validButLimited)
                    $0.testedAt = .now
                case .rejected: $0.status = .invalid
                case .unreachable: $0.status = .unverified(.offline)
                case .timedOut: $0.status = .unverified(.timeout)
                case .unavailable: $0.status = .unverified(.unavailable)
                case .keyNotScopedToWorkspace: $0.status = .unverified(.keyNotScopedToWorkspace)
                case .refused(let message): $0.status = .unverified(.refused(message: message))
                case .missingKey: $0.status = .notConfigured; $0.last4 = nil
                case .cancelled, .malformedKey, .storageFailed: $0.status = $0.statusBeforeTest
                }
            }
            switch outcome {
            case .valid, .validButLimited: announce(String(localized: "\(card.descriptor.displayName) : connexion réussie"))
            case .rejected: announce(String(localized: "\(card.descriptor.displayName) : clé refusée"))
            case .keyNotScopedToWorkspace: announce(String(localized: "\(card.descriptor.displayName) : clé sans espace de travail"))
            case .refused: announce(String(localized: "\(card.descriptor.displayName) : requête refusée par le fournisseur"))
            default: break
            }
        }
    }

    func cancelTest(_ id: ProviderID) { tasks[id]?.cancel() }

    func delete(_ id: ProviderID) {
        Task {
            do {
                try await services.credentials.delete(for: id)
                update(id) {
                    $0.last4 = nil; $0.status = .notConfigured; $0.testedAt = nil; $0.isEditing = false; $0.editFailure = nil
                }
                if let name = cards.first(where: { $0.id == id })?.descriptor.displayName {
                    announce(String(localized: "Clé \(name) supprimée"))
                }
                await onKeysChanged?(id)
            } catch {
                // Le Trousseau a refuse la suppression : l'etat reste inchange.
            }
        }
    }
}
