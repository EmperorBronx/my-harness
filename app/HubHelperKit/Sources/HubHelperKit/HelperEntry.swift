import Foundation
import XPC
import HubShared
import os

/// Transaction XPC ouverte pendant un clonage (le service n'est pas arrete comme « inactif »).
public struct XPCTransactionTracker: ActivityTracking {
    public init() {}
    public func begin() { xpc_transaction_begin() }
    public func end() { xpc_transaction_end() }
}

/// Point d'entree du service `HubHelper.xpc` : composition de production, Reaper au demarrage, listener du service.
public enum HubHelperEntry {
    /// Dossier prive du helper : `~/Library/Application Support/HubHelper` (journal, registre, configuration, execution).
    public static func supportDirectory() -> URL {
        let policy = PathPolicy.production()
        return URL(fileURLWithPath: policy.home).appending(path: "Library/Application Support/HubHelper", directoryHint: .isDirectory)
    }

    /// Politique de consentement du helper (version et hachage du texte en vigueur). Le texte reel et son hachage arrivent avec le lot 4b
    /// (`startAgent` refuse deja tout lancement valide) : en attendant, une valeur neutre qu'aucune preuve ne peut produire par hasard.
    static func consentPolicy() -> ConsentPolicy {
        guard let hash = ConsentTextHash(hex: String(repeating: "0", count: 64)) else { preconditionFailure("hachage constant invalide") }
        return ConsentPolicy(currentTextVersion: 1, currentTextHash: hash)
    }

    public static func run() -> Never {
        let log = Logger(subsystem: "com.bricecourault.luinaharness.helper", category: "main")
        // F-42 : identite du processus illisible = pas de service (aucun repli sur une identite nulle).
        guard let configuration = try? HelperServiceConfiguration(
            supportDirectory: supportDirectory(), policy: .production(), git: .production, tools: CommandLineToolsDetector(),
            consent: consentPolicy(), build: Int(Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "") ?? 1,
            prompter: NativeConfirmationPrompter(), activity: XPCTransactionTracker()) else {
            log.fault("service non demarre : identite du processus illisible")
            exit(EX_OSERR)
        }
        guard let service = try? HelperService(configuration: configuration) else {
            log.fault("service non demarre : dossier prive inaccessible")
            exit(EX_CANTCREAT)
        }
        // Reaper : au demarrage de CHAQUE instance, avant d'accepter la moindre connexion.
        let started = DispatchSemaphore(value: 0)
        Task {
            let report = await service.startUp()
            log.info("reaper : clonages=\(report.reapedClones.count) signaux=\(report.signaledProcesses.count) ignores=\(report.skippedMismatchedProcesses.count)")
            started.signal()
        }
        started.wait()

        let team = SigningRequirement.configuredTeam()
        let requirement = team.flatMap { SigningRequirement.requirement(identifier: HubXPC.appIdentifier, team: $0) }
        if requirement == nil { log.error("aucune exigence de signature possible (equipe absente ou discordante) : toute connexion sera refusee") }
        let delegate = HelperListenerDelegate(service: service, requirement: requirement)
        let listener = NSXPCListener.service()
        listener.delegate = delegate
        listener.resume()
        fatalError("NSXPCListener.resume() ne rend jamais la main pour un service")
    }
}

/// Confirmation native (fenetre systeme, hors de l'app) : l'utilisateur accepte ou refuse un affaiblissement.
public struct NativeConfirmationPrompter: ConfirmationPrompting {
    public init() {}

    public func confirm(change: HelperConfiguration, from current: HelperConfiguration) async -> Bool {
        await withCheckedContinuation { continuation in
            DispatchQueue.global().async {
                var error: Int32 = 0
                // Dialogue : l'ECART EXACT (ancien -> nouveau) est decrit par le helper lui-meme (F-32).
                let header = ConfirmationText.title()
                let message = ConfirmationText.message(change: change, from: current)
                let allow = String(localized: "Autoriser", bundle: .main)
                let cancel = String(localized: "Refuser", bundle: .main)
                let items: [CFString: Any] = [
                    kCFUserNotificationAlertHeaderKey: header, kCFUserNotificationAlertMessageKey: message,
                    kCFUserNotificationDefaultButtonTitleKey: cancel, kCFUserNotificationAlternateButtonTitleKey: allow
                ]
                guard let notification = CFUserNotificationCreate(nil, 60, 0, &error, items as CFDictionary) else {
                    continuation.resume(returning: false)
                    return
                }
                var response: CFOptionFlags = 0
                let status = CFUserNotificationReceiveResponse(notification, 60, &response)
                // Le bouton par defaut est « Refuser » : seul le bouton alternatif (« Autoriser ») accepte ; delai ou erreur = refus.
                let approved = status == 0 && (response & 0x3) == CFOptionFlags(kCFUserNotificationAlternateResponse)
                continuation.resume(returning: approved)
            }
        }
    }
}
