import Foundation

/// Brouillons de saisie, par conversation, conserves en local (UserDefaults). Les valeurs vides sont supprimees.
/// `suiteName` nil = domaine standard de l'app ; un nom de suite isole les tests.
public struct DraftStore: Sendable {
    private let suiteName: String?
    private let prefix = "hub.draft."

    public init(suiteName: String? = nil) { self.suiteName = suiteName }

    private var defaults: UserDefaults { suiteName.flatMap(UserDefaults.init(suiteName:)) ?? .standard }

    public func draft(for conversationID: UUID) -> String {
        defaults.string(forKey: prefix + conversationID.uuidString) ?? ""
    }

    public func setDraft(_ text: String, for conversationID: UUID) {
        let key = prefix + conversationID.uuidString
        if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            defaults.removeObject(forKey: key)
        } else {
            defaults.set(text, forKey: key)
        }
    }
}
