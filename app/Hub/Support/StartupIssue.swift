import Foundation
import HubCore

/// Probleme rencontre a l'ouverture de la base locale, a presenter a l'utilisateur (au lieu d'un repli silencieux en base memoire).
/// Les causes viennent de `HubCoreServices.live()` / `StoreOpener` (sauvegarde avant migration, restauration automatique) ; l'app ne les
/// interprete pas : elle les met en mots. Jamais de chemin ni de texte systeme brut.
enum StartupIssue: Equatable, Identifiable {
    case backupFailed
    case migrationFailed(restored: Bool)
    case storeUnavailable

    init(_ error: HubCoreError) {
        switch error {
        case .backupFailed: self = .backupFailed
        case .migrationFailed(let restored): self = .migrationFailed(restored: restored)
        case .storeUnavailable: self = .storeUnavailable
        }
    }

    var id: String {
        switch self {
        case .backupFailed: "backupFailed"
        case .migrationFailed(let restored): "migrationFailed.\(restored)"
        case .storeUnavailable: "storeUnavailable"
        }
    }

    var title: String {
        switch self {
        case .backupFailed: String(localized: "Mise à jour des données impossible")
        case .migrationFailed: String(localized: "La mise à jour de vos données a échoué")
        case .storeUnavailable: String(localized: "Base locale inaccessible")
        }
    }

    var message: String {
        let tail = String(localized: "Vous pouvez quitter pour réessayer, ou continuer avec une base temporaire : ce que vous ferez dans cette session ne sera pas conservé.")
        switch self {
        case .backupFailed:
            return String(localized: "Luina Harness n’a pas pu sauvegarder votre base locale avant de la mettre à jour. La mise à jour n’a pas été tentée : vos conversations et vos projets sont intacts sur ce Mac.") + " " + tail
        case .migrationFailed(restored: true):
            return String(localized: "Vos données ont été restaurées à l’identique : rien n’est perdu.") + " " + tail
        case .migrationFailed(restored: false):
            return String(localized: "La restauration automatique a échoué aussi. Une sauvegarde de vos données est conservée dans le dossier « .backups » voisin de la base : n’en supprimez rien.") + " " + tail
        case .storeUnavailable:
            return String(localized: "Luina Harness n’a pas pu ouvrir sa base locale. Elle n’a pas été modifiée ni remplacée.") + " " + tail
        }
    }

    static let quitTitle = String(localized: "Quitter")
    static let continueTitle = String(localized: "Continuer avec une base temporaire")
}
