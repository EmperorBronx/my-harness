import SwiftUI
import AppKit
import HubCore
import HubDesign

/// Bandeau d'erreur ou d'avertissement dans le fil (SPEC 5). Couche de contenu : jamais de verre.
struct StatusBannerView: View {
    @Environment(AppState.self) private var app
    @Environment(\.openSettings) private var openSettings
    let failure: ChatModel.Failure
    let providerName: String
    let hasPartialText: Bool
    let partialText: String
    /// Modele de la conversation (message « modele introuvable » : identifiant, et action « Modifier ce modele » si manuel).
    var model: ManagedModel?
    var modelID: String = ""

    private var kind: ChatFailureKind { failure.kind }

    private var title: String {
        switch kind {
        case .network: String(localized: "Connexion interrompue")
        case .rateLimited, .quota: String(localized: "Limite d’utilisation atteinte")
        case .keyMissing: String(localized: "Clé d’API manquante")
        case .keyRejected: String(localized: "Clé d’API refusée")
        case .keyNotScopedToWorkspace: String(localized: "Clé sans espace de travail")
        case .keyUpdated: String(localized: "Nouvelle clé enregistrée")
        case .provider: String(localized: "Fournisseur indisponible")
        case .modelNotFound: String(localized: "Modèle introuvable chez \(providerName)")
        case .other: String(localized: "Une erreur est survenue")
        }
    }

    private var message: String {
        switch kind {
        case .network:
            String(localized: "La réponse s’est arrêtée avant la fin. Vérifiez votre connexion Internet, puis réessayez. Votre message est conservé.")
        case .rateLimited:
            String(localized: "\(providerName) a refusé la requête : votre limite de débit est atteinte. Patientez un moment avant de réessayer, ou continuez avec un autre modèle.")
        case .quota:
            String(localized: "Crédit ou quota épuisé sur votre compte \(providerName). Rechargez-le sur le site du fournisseur, puis réessayez.")
        case .keyMissing:
            String(localized: "Aucune clé n’est enregistrée pour \(providerName). Ajoutez-la dans Réglages > Comptes IA.")
        case .keyRejected:
            String(localized: "\(providerName) a refusé la clé d’API. Vérifiez-la dans Réglages > Comptes IA.")
        case .keyNotScopedToWorkspace:
            String(localized: "La clé d’API \(providerName) n’est pas limitée à un espace de travail. Créez une clé limitée à un espace de travail dans la Console Anthropic, puis remplacez-la dans Réglages > Comptes IA.")
        case .keyUpdated:
            String(localized: "Une nouvelle clé d’API \(providerName) est enregistrée. Réessayez pour obtenir la réponse. Votre message est conservé.")
        case .provider:
            String(localized: "\(providerName) est indisponible ou a refusé la requête. Réessayez, ou continuez avec un autre modèle.")
        case .modelNotFound:
            String(localized: "\(providerName) ne reconnaît pas l’identifiant « \(modelID) », ou votre clé n’y a pas accès. Vérifiez son orthographe dans la documentation de \(providerName), ou choisissez un autre modèle. Votre message est conservé.")
        case .other:
            String(localized: "La réponse n’a pas pu être obtenue. Réessayez.")
        }
    }

    private var detail: String? {
        if case .modelNotFound(let detail) = kind, !detail.isEmpty { return detail }
        return nil
    }

    /// Avertissement et erreur se distinguent par l'icone, la forme (barre ou cadre) et le titre, jamais par la couleur seule.
    /// Cle a nouveau enregistree : plus rien a corriger, simple information.
    private var status: HubStatus { kind == .keyUpdated ? .info : (kind.isWarning ? .warning : .error) }

    private var retryHint: Text? {
        guard case .rateLimited(let after?) = kind else { return nil }
        let when = failure.date.addingTimeInterval(after).formatted(date: .omitted, time: .shortened)
        return Text("Prochaine tentative possible vers \(when).")
    }

    var body: some View {
        let chat = app.chat
        HubBanner(status, title: Text(title), isTitleHeader: false, message: Text(message), footnote: retryHint, combinesText: true, detail: {
            if let detail {
                // Texte brut du fournisseur, deja nettoye (ni cle, ni en-tete) par HubCore.
                DisclosureGroup("Détail du fournisseur") {
                    Text(verbatim: detail)
                        .hubFont(HubFont.codeMeta)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .hubFont(HubFont.caption.proportional())
                .accessibilityIdentifier("banner-detail")
            }
        }, actions: {
            if case .modelNotFound = kind {
                Button("Choisir un autre modèle…") { chat.changeModelFromBanner() }
                    .hubPrimary()
                    .accessibilityIdentifier("banner-choose-model")
                if let model, model.isManual {
                    Button("Modifier ce modèle…") {
                        app.models.beginEdit(model)
                        app.settingsTab = .accounts
                        openSettings()
                    }
                    .hubSecondary()
                    .accessibilityIdentifier("banner-edit-model")
                }
            }
            if kind.canRetry {
                Button("Réessayer") { chat.retry() }
                    .hubProminence({ if case .modelNotFound = kind { false } else { true } }())
                    .accessibilityLabel("Réessayer la dernière réponse")
                    .accessibilityIdentifier("retry-button")
            }
            if kind.suggestsModelChange, !{ if case .modelNotFound = kind { true } else { false } }() {
                Button("Changer de modèle") { chat.changeModelFromBanner() }
                    .hubSecondary()
                    .accessibilityIdentifier("banner-change-model")
            }
            if kind.suggestsAccounts {
                Button("Ouvrir Comptes IA") { app.settingsTab = .accounts; openSettings() }
                    .hubProminence(!kind.canRetry)
                    .accessibilityIdentifier("banner-open-accounts")
            }
            if kind == .network, hasPartialText {
                Button("Copier la réponse partielle") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(partialText, forType: .string)
                }
                .hubSecondary()
            }
        })
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("banner")
        .onAppear { announce("\(title). \(message)") }
    }
}
