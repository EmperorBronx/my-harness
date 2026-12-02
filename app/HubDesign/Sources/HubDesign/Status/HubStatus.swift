import SwiftUI

/// Statut de la charte (SPEC-SwiftUI §3.3, PA-20). Le symbole, les couleurs et la forme du bandeau se deduisent du cas ;
/// le libelle est toujours fourni par l'appelant : jamais la couleur ni l'icone seules.
///
/// `exclamationmark.triangle` est reserve aux avertissements et `xmark.octagon` aux erreurs.
public enum HubStatus: Sendable, Hashable {
    case success
    case warning
    case error
    case info
    case running
    case stopped
    case interrupted
    /// Etat sans jugement (non configure, non teste, masque...) : le symbole est fourni par l'appelant.
    case neutral(symbol: String)

    /// Forme du bandeau ou de la ligne de resultat.
    public enum Container: Sendable, Hashable {
        /// Fond teinte seul.
        case soft
        /// Barre gauche de 4 pt, sans cadre (avertissement).
        case leadingBar
        /// Cadre complet de 1,5 pt (erreur).
        case frame
        /// Contour discret d'1 pt sur `separator` (information).
        case outline
        /// Etat sans bandeau dans la charte (en cours, arrete) : pastille seulement.
        case badgeOnly
    }

    /// SF Symbol du statut ; `nil` pour « en cours », dont la forme est le point ambre (`HubRunningDot`).
    public var symbol: String? {
        switch self {
        case .success: "checkmark.circle.fill"
        case .warning: "exclamationmark.triangle"
        case .error: "xmark.octagon"
        case .info: "info.circle"
        case .running: nil
        case .stopped: "stop.fill"
        case .interrupted: "pause.circle"
        case .neutral(let symbol): symbol
        }
    }

    public var container: Container {
        switch self {
        case .success, .neutral: .soft
        case .warning, .interrupted: .leadingBar
        case .error: .frame
        case .info: .outline
        case .running, .stopped: .badgeOnly
        }
    }

    /// Couleur du texte et de l'icone d'une pastille, et de l'icone d'un bandeau.
    public var foreground: Color {
        switch self {
        case .success: HubColor.ok
        case .warning, .interrupted: HubColor.warn
        case .error: HubColor.err
        case .info: HubColor.info
        case .running: HubColor.accentText
        case .stopped, .neutral: HubColor.ink2
        }
    }

    /// Fond de la pastille.
    public var badgeBackground: Color {
        switch self {
        case .success: HubColor.okBackground
        case .warning, .interrupted: HubColor.warnBackground
        case .error: HubColor.errBackground
        case .info: HubColor.infoBackground
        case .running: HubColor.selection
        case .stopped, .neutral: HubColor.hover
        }
    }

    /// Fond du bandeau ou de la ligne de resultat.
    public var bannerBackground: Color {
        switch self {
        case .success: HubColor.okBackground
        case .warning, .interrupted: HubColor.warnBackground
        case .error: HubColor.errBackground
        case .info: HubColor.infoBackground
        case .running: HubColor.selection
        case .stopped, .neutral: HubColor.fieldMuted
        }
    }
}
