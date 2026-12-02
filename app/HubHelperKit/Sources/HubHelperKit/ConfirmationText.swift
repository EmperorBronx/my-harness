import Foundation
import HubShared

/// Un reglage dont la valeur change entre la configuration courante et celle proposee.
public struct ConfigurationDifference: Sendable, Hashable {
    public enum Setting: Sendable, Hashable { case nativeSandbox, repositoryConfigTrust, webAccess, maxConcurrentRuns, maxRunDuration }
    public let setting: Setting
    public let old: String
    public let new: String
    /// Ce changement REDUIT une protection.
    public let isWeakening: Bool
}

/// Texte du dialogue d'affaiblissement (F-32) : decrit l'ECART EXACT (ancienne valeur -> nouvelle valeur), jamais un message generique.
/// Les valeurs sont celles que l'utilisateur lit ; aucun texte n'est fourni par l'app.
public enum ConfirmationText {
    public static func differences(change: HelperConfiguration, from current: HelperConfiguration) -> [ConfigurationDifference] {
        var result: [ConfigurationDifference] = []
        if change.nativeSandbox != current.nativeSandbox {
            result.append(.init(setting: .nativeSandbox, old: onOff(current.nativeSandbox), new: onOff(change.nativeSandbox),
                                isWeakening: current.nativeSandbox && !change.nativeSandbox))
        }
        if change.repositoryConfigTrust != current.repositoryConfigTrust {
            result.append(.init(setting: .repositoryConfigTrust, old: trust(current.repositoryConfigTrust), new: trust(change.repositoryConfigTrust),
                                isWeakening: change.repositoryConfigTrust.looseness > current.repositoryConfigTrust.looseness))
        }
        if change.webAccess != current.webAccess {
            result.append(.init(setting: .webAccess, old: web(current.webAccess), new: web(change.webAccess),
                                isWeakening: current.webAccess == .disabled && change.webAccess == .enabled))
        }
        if change.maxConcurrentRuns != current.maxConcurrentRuns {
            result.append(.init(setting: .maxConcurrentRuns, old: String(current.maxConcurrentRuns), new: String(change.maxConcurrentRuns),
                                isWeakening: change.maxConcurrentRuns > current.maxConcurrentRuns))
        }
        if change.maxRunDurationSeconds != current.maxRunDurationSeconds {
            result.append(.init(setting: .maxRunDuration, old: minutes(current.maxRunDurationSeconds), new: minutes(change.maxRunDurationSeconds),
                                isWeakening: change.maxRunDurationSeconds > current.maxRunDurationSeconds))
        }
        return result
    }

    public static func title() -> String {
        String(localized: "Luina Harness : affaiblir une protection ?", bundle: .main)
    }

    /// Corps du dialogue : une ligne par ecart (`Reglage : ancien -> nouveau`) puis la mise en garde.
    public static func message(change: HelperConfiguration, from current: HelperConfiguration) -> String {
        var lines = differences(change: change, from: current).map { difference in
            "• \(label(difference.setting)) : \(difference.old) → \(difference.new)"
        }
        lines.append(String(localized: "Acceptez seulement si vous venez de le demander. Sans réponse, la demande est refusée.", bundle: .main))
        return lines.joined(separator: "\n")
    }

    private static func label(_ setting: ConfigurationDifference.Setting) -> String {
        switch setting {
        case .nativeSandbox: String(localized: "Bac à sable", bundle: .main)
        case .repositoryConfigTrust: String(localized: "Configuration du dépôt", bundle: .main)
        case .webAccess: String(localized: "Accès web", bundle: .main)
        case .maxConcurrentRuns: String(localized: "Exécutions simultanées (max.)", bundle: .main)
        case .maxRunDuration: String(localized: "Durée d’exécution (max.)", bundle: .main)
        }
    }

    private static func onOff(_ value: Bool) -> String {
        value ? String(localized: "activé", bundle: .main) : String(localized: "désactivé", bundle: .main)
    }

    private static func web(_ value: WebAccess) -> String {
        value == .enabled ? String(localized: "autorisé", bundle: .main) : String(localized: "interdit", bundle: .main)
    }

    private static func trust(_ value: RepositoryConfigTrust) -> String {
        switch value {
        case .isolated: String(localized: "isolée (rien n’est chargé)", bundle: .main)
        case .notLoaded: String(localized: "non chargée (réglages utilisateur seulement)", bundle: .main)
        }
    }

    private static func minutes(_ seconds: Int) -> String {
        String(localized: "\(seconds / 60) min", bundle: .main)
    }
}
